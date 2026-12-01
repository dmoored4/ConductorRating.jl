# Span elevation from terrain data. Not part of IEEE 738, which takes the elevation as an
# input; opt in by passing a terrain map as a span's `elevation`.

"""
    GMTED2010(; statistic)

Ground elevation from the Global Multi-resolution Terrain Elevation Data 2010
(GMTED2010; Danielson and Gesch, U.S. Geological Survey Open-File Report 2011-1073),
aggregated to a 2-arc-minute grid. Not part of IEEE 738.

Pass it as the `elevation` of a [`Span`](@ref) or of [`spans_from_points`](@ref); a span
given by endpoints gets the highest cell value along it, as IEEE 738 asks for the highest
elevation at the line's location (§4.4.3.6, §4.4.5.6). It can also be called on a point:

```julia
terrain = GMTED2010(statistic = :median)
terrain(latitude = 40.5u"°", longitude = -74.4u"°")  # ground elevation in m
```

# Keywords
- `statistic`: the value each 2′ cell holds, from GMTED2010's four 30″ products
  (minimum, mean, median and maximum): `:min` (lowest value in any of the four),
  `:mean` (mean of the 30″ means), `:median` (median of the 30″ medians) or `:max`
  (highest value in any of the four). `:min` and `:max` bound the ground elevation;
  comparing ratings with them bounds the effect of elevation.

# Grid
- A cell spans 2′ of latitude (3.7 km) and 2′ of longitude (3.7 km × cos(latitude), e.g.
  2.8 km at 40°).
- Coverage is 56° S to 84° N; a point outside it throws. The sea is at 0 m, so a cell
  on a coast holds a mix of land and sea.
- GMTED2010's median and maximum products leave out Greenland, so `:min`, `:median` and
  `:max` throw there; `:mean` covers it.
- The four products were processed separately and disagree in places, mostly on coasts
  where the minimum product has land and the others sea. Taking `:min` and `:max` from
  all four keeps them below and above `:mean` and `:median` everywhere. Compared with
  the minimum and maximum products alone, this raises `:max` in 14,459 cells (by more
  than 50 m in 1,953, at most 628 m) and lowers `:min` in 8,151 (by more than 50 m in
  419, at most 374 m), out of 13.4 million land cells.
- Each statistic is a separate download of about 19 MB (91 MB unpacked), made the
  first time it is used and kept in the Julia depot. It covers the whole world, so
  downloading it reveals nothing about where your lines are.

The grids are built from the USGS data by `data/elevation/build.jl` in the repository.
"""
struct GMTED2010{S,G,L}
    statistic::S
    grid::G    # Int16 metres, [column west to east, row north to south]
    layout::L  # (; west, north, cell) in degrees, and the `nodata` value
end

const GMTED2010_STATISTICS = (:min, :mean, :median, :max)

# Layout of the files written by data/elevation/build.jl. The 30″ source grid's edges sit
# half a second west and south of whole degrees, and the 2′ cells keep its alignment.
const GMTED2010_LAYOUT = (west = -180 - 1 / 7200, north = 84 - 1 / 7200, cell = 1 / 30,
                          nodata = typemin(Int16))
const GMTED2010_SIZE = (10800, 4200)

function GMTED2010(; statistic)
    statistic in GMTED2010_STATISTICS || throw(ArgumentError(
        "`statistic` must be one of $(join(repr.(GMTED2010_STATISTICS), ", ")); " *
        "got $(repr(statistic))"))
    # Downloads the grid the first time this statistic is used.
    directory = @artifact_str("gmted2010_2arcmin_$statistic")
    file = joinpath(directory, "gmted2010_2arcmin_$statistic.bin")
    filesize(file) == 2 * prod(GMTED2010_SIZE) || error(
        "$file has $(filesize(file)) bytes, expected $(2 * prod(GMTED2010_SIZE))")
    grid = open(io -> Mmap.mmap(io, Matrix{Int16}, GMTED2010_SIZE), file)
    return GMTED2010(statistic, grid, GMTED2010_LAYOUT)
end

Base.show(io::IO, terrain::GMTED2010) =
    print(io, "GMTED2010(statistic = ", repr(terrain.statistic), ")")
Base.broadcastable(terrain::GMTED2010) = Ref(terrain)

function (terrain::GMTED2010)(; latitude, longitude)
    φ, λ = latitude_degrees(latitude), longitude_degrees(longitude)
    (; west, north, cell) = terrain.layout
    column, row = floor(Int, (λ - west) / cell), floor(Int, (north - φ) / cell)
    return float(cell_value(terrain, column, row)) * u"m"
end

"""
    highest_elevation(terrain, start, stop)

Highest value of `terrain` in the cells that the span from `start` to `stop` passes
through, with endpoints `(latitude = …, longitude = …)` in degrees. Throws if any of
those cells has no data.

The span is taken as a straight line on the latitude–longitude grid. Over a span's
length this is within metres of the great circle, far less than a cell.
"""
function highest_elevation(terrain::GMTED2010, start, stop)
    φ1, λ1 = endpoint_degrees("start", start)
    φ2, λ2 = endpoint_degrees("stop", stop)
    λ2 = λ1 + mod(λ2 - λ1 + 180, 360) - 180  # the short way across the antimeridian
    (; west, north, cell) = terrain.layout
    x1, x2 = (λ1 - west) / cell, (λ2 - west) / cell  # grid coordinates, in cells
    y1, y2 = (north - φ1) / cell, (north - φ2) / cell
    xmin, xmax = minmax(x1, x2)
    y(x) = y1 + (y2 - y1) * (x - x1) / (x2 - x1)

    highest = typemin(eltype(terrain.grid))
    for column in floor(Int, xmin):floor(Int, xmax)
        # Where the span enters and leaves this column; a north-south span is one column.
        ya, yb = x1 == x2 ? (y1, y2) :
                 (y(clamp(column, xmin, xmax)), y(clamp(column + 1, xmin, xmax)))
        for row in floor(Int, min(ya, yb)):floor(Int, max(ya, yb))
            highest = max(highest, cell_value(terrain, column, row))
        end
    end
    return float(highest) * u"m"
end

# Value of the cell at zero-based `column` and `row`. Columns wrap around the globe; rows
# beyond the grid are outside the coverage.
function cell_value(terrain::GMTED2010, column, row)
    columns, rows = size(terrain.grid)
    (; west, north, cell, nodata) = terrain.layout
    if !(0 <= row < rows)
        south = round(north - rows * cell; digits = 2)
        throw(ArgumentError("$terrain covers latitudes $(south)° to " *
                            "$(round(north; digits = 2))°; give `elevation` outside them"))
    end
    value = ltoh(terrain.grid[mod(column, columns) + 1, row + 1])
    if value == nodata
        φ = round(north - (row + 0.5) * cell; digits = 3)
        λ = round(mod(west + (column + 0.5) * cell + 180, 360) - 180; digits = 3)
        throw(ArgumentError("$terrain has no data in the cell at latitude $(φ)°, " *
                            "longitude $(λ)°. GMTED2010's median and maximum products " *
                            "leave out Greenland; use `statistic = :mean` there, or give " *
                            "`elevation`."))
    end
    return value
end

function span_elevation(terrain::GMTED2010, start, stop, latitude, longitude)
    start === nothing || return highest_elevation(terrain, start, stop)
    longitude === nothing && throw(ArgumentError(
        "looking up the elevation in $terrain needs the span's `longitude`"))
    return terrain(; latitude, longitude)
end
