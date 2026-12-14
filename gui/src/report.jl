# Reports: a Quarto document whose first code cell holds the study's inputs as TOML,
# with a section for each line, weather case and scenario. Rendering it reruns the
# study, so the report holds its inputs, its method and its results in one file.

const INPUTS_CELL = r"(inputs = raw\"\"\"\n)(.*?)(\n\"\"\")"s
const TITLE_LINE = r"^title: .*$"m

"""
    report_template()

The text of the report template, `templates/report.qmd`. Its inputs are the GUI's
starting study.
"""
report_template() = read(joinpath(pkgdir(ConductorRatingGUI), "templates", "report.qmd"),
    String)

"""
    report_inputs(text)

The inputs (a Dict) held by a report's text.
"""
function report_inputs(text)
    m = match(INPUTS_CELL, text)
    m === nothing && throw(ArgumentError("no inputs cell " *
        "(inputs = raw\"\"\" … \"\"\") in this file: it is not a report saved by the GUI"))
    return TOML.parse(m[2])
end

# The order keys are written in: the tables, then the fields in the form's order.
const KEY_ORDER = [["title", "analysis", "lines", "weather", "display", "report", "name"];
    [f.key for f in ANALYSIS_FIELDS]; [f.key for f in line_fields()];
    [f.key for f in weather_fields()]; [f.key for f in DISPLAY_FIELDS];
    ["scenarios", "outputs"]]
key_rank(k) = something(findfirst(==(k), KEY_ORDER), length(KEY_ORDER) + 1)

function inputs_toml(inputs)
    io = IOBuffer()
    TOML.print(io, inputs; sorted = true, by = key_rank)
    return String(take!(io))
end

"""
    REPORT_OUTPUTS

What a report can show, chosen when it is saved.
"""
const REPORT_OUTPUTS = ["Inputs", "Results table", "Scenario summaries", "Rating and sag",
    "Ratings", "Emergency timeline", "Sensitivity"]

function cell(code...; asis = false, caption = nothing)
    options = String[]
    asis && push!(options, "#| output: asis")
    caption === nothing || push!(options, "#| fig-cap: \"$(escape_string(caption))\"")
    return string("```{julia}\n", join([options; collect(code)], "\n"), "\n```\n")
end

named(table, name) = string(table, "[", repr(name), "]")

# The sections the template's markers are replaced with: for each line, weather case
# and scenario shown, a heading and the cells of the outputs chosen.
function report_sections(inputs)
    report = get(inputs, "report", Dict())
    outputs = get(report, "outputs", REPORT_OUTPUTS)
    chosen(x) = x in outputs
    labels = [string(l["name"], " / ", w["name"]) for l in inputs["lines"]
              for w in inputs["weather"]]
    shown = get(report, "scenarios", labels)
    io = IOBuffer()
    for l in inputs["lines"]
        line = named("lines", l["name"])
        println(io, "### ", l["name"], "\n")
        println(io, cell("print_line(stdout, $line, units)"; asis = true))
        chosen("Inputs") && println(io, cell("plot_inputs($line; units)";
            caption = "$(l["name"]): cross-section and span"))
    end
    lines_text = String(take!(io))
    for w in inputs["weather"]
        println(io, "### ", w["name"], "\n")
        println(io, cell("print_weather(stdout, $(named("weather", w["name"])))";
            asis = true))
    end
    weather_text = String(take!(io))
    list = "[" * join((named("scenarios", s) for s in shown), ", ") * "]"
    chosen("Results table") && println(io, cell("print_results(stdout, $list, units)";
        asis = true))
    chosen("Ratings") && println(io, cell("plot_ratings($list; units)";
        caption = "Ratings over the uncertain inputs"))
    for name in shown
        scenario = named("scenarios", name)
        println(io, "### ", name, "\n")
        chosen("Scenario summaries") &&
            println(io, cell("print_scenario(stdout, $scenario, units)"; asis = true))
        chosen("Rating and sag") && println(io, cell(
            "plot_rating_and_sag($scenario; units)"; caption = "$name: rating and sag"))
        chosen("Emergency timeline") && println(io,
            cell("plot_timeline($scenario; units)"; caption = "$name: emergency timeline"))
        chosen("Sensitivity") && println(io,
            cell("plot_sensitivity($scenario; units)"; caption = "$name: sensitivity"))
    end
    return (; lines = lines_text, weather = weather_text, scenarios = String(take!(io)))
end

"""
    report(inputs; template = report_template()) -> String

The report of a study: `template` with the inputs written into its inputs cell, its
title, and a section for each line, weather case and scenario where it has the markers
`<!-- lines -->`, `<!-- weather cases -->` and `<!-- scenarios -->`. The inputs'
`[report]` table chooses the scenarios and outputs shown.
"""
function report(inputs; template = report_template())
    read_study(inputs)                     # refuse inputs that would not render
    sections = report_sections(inputs)
    title = strip(string(get(inputs, "title", "")))
    text = replace(template, INPUTS_CELL => SubstitutionString(
        "\\1" * escape_substitution(rstrip(inputs_toml(inputs))) * "\\3"))
    isempty(title) || (text = replace(text, TITLE_LINE => "title: " * repr(title)))
    return replace(text, "<!-- lines -->" => rstrip(sections.lines),
        "<!-- weather cases -->" => rstrip(sections.weather),
        "<!-- scenarios -->" => rstrip(sections.scenarios))
end

escape_substitution(text) = replace(text, "\\" => "\\\\")
