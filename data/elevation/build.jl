# Builds the elevation grids that ConductorRating.jl's `GMTED2010` downloads as lazy
# artifacts: each 30″ GMTED2010 statistic, aggregated to 2′ cells.
#
# Run from the repository root:
#
#     julia --project=data/elevation data/elevation/build.jl [work directory]
#
# Downloads about 1 GB from the USGS into the work directory (default
# data/elevation/work), writes one tarball per statistic to <work>/release, and binds
# them in Artifacts.toml with URLs on the GitHub release RELEASE_TAG. Upload the
# tarballs to that release before pushing, or CI cannot download them.

using ArchGDAL: ArchGDAL
using Downloads: download
using Pkg.Artifacts: archive_artifact, bind_artifact!, create_artifact
using Statistics: mean, median

const SOURCE = "https://edcintl.cr.usgs.gov/downloads/sciweb1/shared/topo/downloads/" *
               "GMTED/Grid_ZipFiles"
const RELEASE_TAG = "elevation-data-v1"
const RELEASE_URL =
    "https://github.com/dmoored4/ConductorRating.jl/releases/download/$RELEASE_TAG"
const ARTIFACTS_TOML = joinpath(@__DIR__, "..", "..", "Artifacts.toml")

const BLOCK = 4  # 30″ cells per 2′ cell along each side
const NODATA = typemin(Int16)  # the source has none; the sea is 0 m

# The layout src/terrain.jl assumes (GMTED2010_LAYOUT, GMTED2010_SIZE); checked below.
const WEST, NORTH, CELL = -180 - 1 / 7200, 84 - 1 / 7200, 1 / 120
const SOURCE_SIZE = (43200, 16800)

const PRODUCTS = (min = "mi30", mean = "mn30", median = "md30", max = "mx30")

# statistic => how the 16 30″ cells in a 2′ cell (`block`) make its value, a description,
# and whether the statistic leaves out Greenland. The four products were processed
# separately and disagree in places, mostly on coasts, where the minimum product often
# has land and the others sea (0 m). So that :min and :max bound the ground elevation,
# they take the lowest and highest value of all four products; :mean and :median are the
# products as published.
lowest(source, block) = minimum(minimum(view(product, block...)) for product in source)
highest(source, block) = maximum(maximum(view(product, block...)) for product in source)
const ALL_FOUR = "in the four 30″ products (minimum, mean, median and maximum)"
const STATISTICS = (
    min = (lowest, "lowest value $ALL_FOUR", true),
    mean = ((source, block) -> round(Int16, mean(view(source.mean, block...))),
            "mean of the 30″ means, rounded to 1 m", false),
    median = ((source, block) -> round(Int16, median(view(source.median, block...))),
              "median of the 30″ medians, rounded to 1 m", true),
    max = (highest, "highest value $ALL_FOUR", true),
)

function read_source(work, product)
    zip = joinpath(work, "$(product)_grd.zip")
    isfile(zip) || download("$SOURCE/$(product)_grd.zip", zip)
    # GDAL reads the ESRI grid straight from the zip.
    ArchGDAL.read("/vsizip/$zip/$(product)_grd") do dataset
        band = ArchGDAL.getband(dataset, 1)
        geotransform = ArchGDAL.getgeotransform(dataset)
        nodata = ArchGDAL.getnodatavalue(band)
        values = ArchGDAL.read(band)  # [column west to east, row north to south]
        # mn30 also covers Antarctica, to 90° S, and its header gives the cell size to 10
        # digits, which moves its stated north edge by 7e-7° (under 0.1 m). All four
        # products share the same cells from 84° N to 56° S, and those are kept.
        expected = [WEST, CELL, 0, NORTH, 0, -CELL]
        if !(isapprox(geotransform, expected; atol = 1e-5) && nodata == NODATA &&
             size(values, 1) == SOURCE_SIZE[1] && size(values, 2) >= SOURCE_SIZE[2] &&
             eltype(values) == Int16)
            error("$product: unexpected layout $geotransform, nodata $nodata, " *
                  "size $(size(values)), type $(eltype(values))")
        end
        values = values[:, 1:SOURCE_SIZE[2]]
        NODATA in values && error("$product has cells marked as having no data")
        return values
    end
end

# The median and maximum products leave out Greenland: they hold 0 there, as at sea, while
# the mean product has the island. A 30″ cell is missing from them when both are 0 and the
# mean is above sea level. In the 2010 data this marks 9,443,412 cells, all in Greenland;
# the minimum product has data in only 362 of them, at the coast. Elsewhere, where median
# and maximum are 0 and the mean is not, the mean is below sea level (e.g. −1 m on low
# coasts), and the products disagree rather than leave out data.
function missing_from_median_max(source)
    missing = (source.median .== 0) .& (source.max .== 0) .& (source.mean .> 0)
    for k in findall(missing)  # Greenland's bounding box
        φ, λ = NORTH - (k[2] - 0.5) * CELL, WEST + (k[1] - 0.5) * CELL
        59 <= φ <= 84 && -74 <= λ <= -10 ||
            error("a cell outside Greenland is missing: latitude $(φ)°, longitude $(λ)°")
    end
    return missing
end

# Each 2′ cell combines the 4 × 4 30″ cells in it, or has no data if any of them is
# missing. The four rows differ in area by under 0.03%, so the mean is not area-weighted.
function aggregate(source, combine, missing)
    columns, rows = SOURCE_SIZE .÷ BLOCK
    grid = Matrix{Int16}(undef, columns, rows)
    for row in 1:rows, column in 1:columns
        block = (BLOCK*(column-1)+1:BLOCK*column, BLOCK*(row-1)+1:BLOCK*row)
        grid[column, row] =
            any(view(missing, block...)) ? NODATA : combine(source, block)
    end
    return grid
end

function readme(statistic, how, leaves_out_greenland, grid)
    columns, rows = size(grid)
    products = statistic in (:min, :max) ? "products " * join(values(PRODUCTS), ", ") :
               "$(PRODUCTS[statistic]) product"
    envelope = statistic in (:min, :max) ? """
    The four products were processed separately and disagree in places, mostly on
    coasts, where the minimum product often has land and the others sea (0 m). Taking
    all four makes the min and max grids bound the mean and median grids.
    """ : ""
    gap = leaves_out_greenland ? """
    GMTED2010's median and maximum products leave out Greenland (they hold 0 there), so
    2′ cells in Greenland, $(count(==(NODATA), grid)) of them, have no data ($NODATA).
    """ : ""
    return """
    GMTED2010 2-arc-minute $statistic elevation, built for ConductorRating.jl

    Source: Global Multi-resolution Terrain Elevation Data 2010, 30-arc-second
    $products, U.S. Geological Survey (public domain). Danielson, J.J., and Gesch, D.B.,
    2011, Global multi-resolution terrain elevation data 2010 (GMTED2010): U.S.
    Geological Survey Open-File Report 2011-1073. Downloaded from
    $SOURCE/<product>_grd.zip

    Each 2′ cell holds the $how, taken over the 16 30″ cells in it.
    $envelope$gap
    gmted2010_2arcmin_$statistic.bin: Int16, little-endian, metres; $columns columns
    (west to east) by $rows rows (north to south), columns varying fastest. The grid's
    northwest corner is at longitude $(WEST)°, latitude $(NORTH)°; cells are 1/30°.
    The sea is 0 m.

    Built by data/elevation/build.jl in https://github.com/dmoored4/ConductorRating.jl
    """
end

function build(work)
    release = mkpath(joinpath(work, "release"))
    source = map(product -> read_source(work, product), PRODUCTS)
    missing = missing_from_median_max(source)
    @info "$(count(missing)) 30″ cells missing from the median and maximum products"
    for (statistic, (combine, how, leaves_out_greenland)) in pairs(STATISTICS)
        @info "Building $statistic"
        grid = aggregate(source, combine,
                         leaves_out_greenland ? missing : falses(SOURCE_SIZE))
        name = "gmted2010_2arcmin_$statistic"
        hash = create_artifact() do directory
            write(joinpath(directory, "$name.bin"), htol.(grid))
            write(joinpath(directory, "README.md"),
                  readme(statistic, how, leaves_out_greenland, grid))
        end
        tarball = joinpath(release, "$name.tar.gz")
        sha256 = archive_artifact(hash, tarball)
        bind_artifact!(ARTIFACTS_TOML, name, hash; lazy = true, force = true,
                       download_info = [("$RELEASE_URL/$name.tar.gz", sha256)])
        @info "Wrote $tarball ($(round(filesize(tarball) / 1e6; digits = 1)) MB)"
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    build(mkpath(isempty(ARGS) ? joinpath(@__DIR__, "work") : ARGS[1]))
end
