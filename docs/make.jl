using Documenter
using IEEE738
using SolarPosition  # loads IEEE738's SolarPosition extension for the examples

makedocs(
    sitename = "IEEE738.jl",
    modules = [IEEE738],
    checkdocs = :exports,
    format = Documenter.HTML(
        prettyurls = get(ENV, "CI", "false") == "true",
        edit_link = "main",
    ),
    pages = [
        "Home" => "index.md",
        "Validation" => "validation.md",
        "Reference" => "reference.md",
    ],
)

# Publishes to the gh-pages branch when run in GitHub Actions; does nothing locally.
deploydocs(
    repo = "github.com/dmoored4/IEEE738.jl.git",
    devbranch = "main",
)
