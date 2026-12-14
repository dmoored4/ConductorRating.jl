using Documenter
using ConductorRating
using SolarPosition  # loads ConductorRating's SolarPosition extension for the examples

makedocs(
    sitename = "ConductorRating.jl",
    modules = [ConductorRating],
    checkdocs = :exports,
    format = Documenter.HTML(
        prettyurls = get(ENV, "CI", "false") == "true",
        edit_link = "main",
        # Needed for the og:image tags, which must be absolute URLs; the image is
        # assets/preview.png, drawn by docs/logo/make_logo.jl.
        canonical = "https://dmoored4.github.io/ConductorRating.jl/stable/",
        assets = ["assets/favicon.ico"],  # drawn by docs/logo/make_logo.jl
    ),
    pages = [
        "Home" => "index.md",
        "Examples" => "examples.md",
        "Elevation" => "elevation.md",
        "Conductor data" => "conductors.md",
        "Plotting" => "plotting.md",
        "GUI" => "gui.md",
        "Validation" => "validation.md",
        "Reference" => "reference.md",
    ],
)

# Publishes to the gh-pages branch when run in GitHub Actions; does nothing locally.
deploydocs(
    repo = "github.com/dmoored4/ConductorRating.jl.git",
    devbranch = "main",
)
