# The state of one GUI session, and every action on it. The view (view.jl) only draws the
# state and sends events; each event is a Dict with an "action", handled by `handle!`.
# Nothing here needs a browser, so the tests drive the GUI by calling `handle!` with the
# events the page would send.
#
# The inputs are the study's TOML table (a Dict), edited in place. Their values are text,
# as in the report: a quantity is "35 °C". A study runs in well under a second, so every
# change runs it again: the results on screen always belong to the inputs on screen.

const PLOTS = ["Rating and sag", "Ratings", "Emergency timeline", "Sensitivity"]

"""
    new_state(inputs = report_inputs(report_template()))

The state of a session, starting from `inputs` (by default the template's study).

Observables, each bumped when its part of the page must be drawn again: `form` (the
inputs), `drawing` (the Inputs tab), `results` (the Outputs tab, the scenario matrix and
the summary), `dialog` (the save dialog), `tab` ("inputs" or "outputs"),
`message`, `log` (the activity log) and `download` (a file for the browser to save).
`scenarios` holds the results of the last run, or `nothing`; `study` the study it ran.
"""
function new_state(inputs = report_inputs(report_template()))
    state = (; inputs = Ref{Dict{String,Any}}(inputs),
        form = Observable(0), drawing = Observable(0), results = Observable(0),
        scenarios = Observable{Any}(nothing), study = Ref{Any}(nothing),
        selected = Ref(1), line = Ref(1), plot = Ref(first(PLOTS)),
        tab = Observable("outputs"), dialog = Observable(false), closed = Set{String}(),
        message = Observable(""), error = Observable(false),
        log = Observable(Any[]), download = Observable{Any}(nothing))
    run!(state)
    return state
end

redraw_form!(state) = (state.form[] += 1; nothing)
redraw_results!(state) = (state.results[] += 1; nothing)

const LOG_LENGTH = 200

function log!(state, text; error = false)
    entries = state.log[]
    push!(entries, (; time = Libc.strftime("%H:%M:%S", time()), text, error))
    length(entries) > LOG_LENGTH && popfirst!(entries)
    notify(state.log)
    return nothing
end

# The message in the toolbar, also written to the log.
function say!(state, text; error = false)
    state.error[] = error
    state.message[] = text
    isempty(text) || log!(state, text; error)
    return nothing
end

# Runs the study on the inputs as they are. Inputs that cannot be run clear the results
# and say why, so that no result is shown for inputs other than those on screen.
function run!(state)
    elapsed = @elapsed try
        study = read_study(state.inputs[])
        scenarios = run_study(study)
        state.study[] = study
        state.scenarios[] = scenarios
        state.selected[] = clamp(state.selected[], 1, length(scenarios))
    catch err
        err isa ArgumentError || err isa DomainError || rethrow()
        state.scenarios[] = nothing
        state.drawing[] += 1
        redraw_results!(state)
        say!(state, error_message(err); error = true)
        return nothing
    end
    state.line[] = clamp(state.line[], 1, length(state.inputs[]["lines"]))
    state.drawing[] += 1
    redraw_results!(state)
    n = length(state.scenarios[])
    say!(state, "Rated $n scenario$(n == 1 ? "" : "s") in $(round(elapsed; digits = 2)) s.")
    return nothing
end

# A path into the inputs, as the page sends it: ["lines", 1, "span_length"]. JSON numbers
# arrive as small integer types; indices are made `Int`.
normalize(path) = [p isa Integer ? Int(p) : String(p) for p in path]

function parent_and_key(inputs, path)
    node = inputs
    for p in path[1:end-1]
        node = node[p]
    end
    return node, last(path)
end

get_input(inputs, path) = (node_key = parent_and_key(inputs, path);
    get(node_key[1], node_key[2], ""))

field_at(path) = find_field(path[1], last(path))

# An input as the log names it: "Drake 230 kV: Span length".
function input_name(inputs, path)
    field = field_at(path)
    label = field === nothing ? titlecase(string(last(path))) : field.label
    path[1] in ("lines", "weather") &&
        return string(strip(inputs[path[1]][path[2]]["name"]), ": ", label)
    table = Dict("analysis" => "Analysis", "display" => "Display units")
    return string(get(table, path[1], titlecase(path[1])), ": ", label)
end

# A number field keeps a number when the text is one (whole numbers as integers), and
# the text otherwise, so that `read_study` reports it.
number_value(text) = something(tryparse(Int, strip(text)), tryparse(Float64, strip(text)),
    String(text))

"""
    handle!(state, event)

Apply one event from the page. Every action of the GUI is one of these:

- `set` (path, value): an input's new text. For a quantity, the value is the number
  only; the unit stays. Choosing a structure fills in its illustrative span, height and
  clearance; choosing a family empties the conductor, to be chosen from its sheet.
- `unit` (path, unit): a new unit for a quantity; the number is converted.
- `current` (line, value): the operating current of a line (A), from the slider; an
  empty value gives the median rating.
- `add` / `remove` (list, index): add a copy of the last line or weather case, or remove
  one.
- `plot` (name); `select` (index: the scenario, one at a time); `line` (index);
  `tab` (name); `toggle` (section, open).
- `dialog` (open); `save` (name, scenarios, outputs): write the report with the
  scenarios and outputs chosen; `open` (name, text).

Changes to the inputs run the study again; display units redraw the results.
"""
function handle!(state, event)
    action = event["action"]
    state.error[] && say!(state, "")       # an error stays shown until the next action
    try
        handler = get(HANDLERS, action, nothing)
        handler === nothing && throw(ArgumentError("unknown action $(repr(action))"))
        handler(state, event)
    catch err
        err isa ArgumentError || err isa DomainError || rethrow()
        say!(state, error_message(err); error = true)
    end
    return nothing
end

function handle_set!(state, event)
    inputs = state.inputs[]
    path = normalize(event["path"])
    value = String(event["value"])
    node, key = parent_and_key(inputs, path)
    field = field_at(path)
    if field !== nothing && field.optional && isempty(strip(value))
        delete!(node, key)                 # an optional input emptied: not given
        log!(state, "$(input_name(inputs, path)): not given")
        return changed!(state, path)
    end
    if field !== nothing && field.type === :quantity
        _, unit = split_value(string(get(node, key, "")))
        value = join_value(value, isempty(unit) ? first(field.options) : unit)
    elseif field !== nothing && field.type in (:number, :certainty)
        value = number_value(value)
    end
    keeping_report_choice!(() -> (node[key] = value), inputs)   # names label scenarios
    log!(state, "$(input_name(inputs, path)) = $value")
    if key == "structure" && path[1] == "lines"
        preset = Sag.find_structure(value)
        for k in ("span_length", "attachment_height", "ground_clearance")
            node[k] = getfield(preset, Symbol(k))
        end
        log!(state, "$(strip(node["name"])): span, attachment height and clearance " *
            "set to the $(value)'s illustrative values")
        redraw_form!(state)
    elseif key == "family" && path[1] == "lines"
        node["conductor"] = ""
        say!(state, "$(strip(node["name"])): choose a $value conductor.")
        redraw_form!(state)
        return nothing
    elseif key in ("name", "conductor") || (field !== nothing && field.type === :certainty)
        redraw_form!(state)                # titles, notes and 95% ranges follow
    end
    changed!(state, path)
end

# After an input changes: display units only redraw; anything else runs again.
function changed!(state, path)
    if path[1] == "display"
        state.study[] === nothing || run!(state)
        return nothing
    end
    run!(state)
end

function handle_unit!(state, event)
    path = normalize(event["path"])
    node, key = parent_and_key(state.inputs[], path)
    node[key] = convert_value(string(get(node, key, "")), String(event["unit"]))
    log!(state, "$(input_name(state.inputs[], path)) in $(event["unit"]): $(node[key])")
    redraw_form!(state)                    # the number changed, not the quantity
end

function handle_current!(state, event)
    line = state.inputs[]["lines"][Int(event["line"])]
    value = event["value"]
    if value === nothing || (value isa AbstractString && isempty(strip(value)))
        delete!(line, "current")
        log!(state, "$(strip(line["name"])): operating current is the median rating")
    else
        line["current"] = string(format_number(round(Float64(value))), " A")
        log!(state, "$(strip(line["name"])): operating current $(line["current"])")
    end
    redraw_form!(state)
    run!(state)
end

# A name not yet used in `list`: "Weather case 3".
function new_name(list, base)
    names = Set(get(x, "name", "") for x in list)
    n = length(list) + 1
    while "$base $n" in names
        n += 1
    end
    return "$base $n"
end

list_label(key) = key == "lines" ? "line" : "weather case"

# The report's choice of scenarios (made in the save dialog, kept in the inputs' [report]
# table), by label, follows renames, additions and removals:
# a scenario is known by its line and weather tables (the same Dicts, edited in place).
scenario_label(l, w) = string(strip(l["name"]), " / ", strip(w["name"]))
scenario_pairs(inputs) = [(l, w) for l in inputs["lines"] for w in inputs["weather"]]
scenario_labels(inputs) = [scenario_label(p...) for p in scenario_pairs(inputs)]

function shown_labels(inputs)
    report = get(inputs, "report", nothing)
    labels = scenario_labels(inputs)
    report isa AbstractDict && haskey(report, "scenarios") || return labels
    return filter(in(report["scenarios"]), labels)
end

same_pair(p, q) = p[1] === q[1] && p[2] === q[2]

function keeping_report_choice!(change, inputs)
    report = get(inputs, "report", nothing)
    report isa AbstractDict && haskey(report, "scenarios") || return change()
    before = scenario_pairs(inputs)
    chosen = filter(p -> scenario_label(p...) in report["scenarios"], before)
    change()
    report["scenarios"] = [scenario_label(p...) for p in scenario_pairs(inputs)
        if any(q -> same_pair(p, q), chosen) || !any(q -> same_pair(p, q), before)]
    return nothing
end

function handle_add!(state, event)
    key = String(event["list"])
    list = state.inputs[][key]
    item = deepcopy(last(list))
    item["name"] = new_name(list, key == "lines" ? "Line" : "Weather case")
    keeping_report_choice!(() -> push!(list, item), state.inputs[])
    log!(state, "Added $(item["name"]), a copy of $(strip(list[end-1]["name"])).")
    redraw_form!(state)
    run!(state)
end

function handle_remove!(state, event)
    key = String(event["list"])
    list = state.inputs[][key]
    length(list) > 1 ||
        throw(ArgumentError("a study needs at least one $(list_label(key))"))
    i = Int(event["index"])
    name = strip(list[i]["name"])
    keeping_report_choice!(() -> deleteat!(list, i), state.inputs[])
    log!(state, "Removed $name.")
    redraw_form!(state)
    run!(state)
end

file_name(title) = string(isempty(strip(title)) ? "study" :
    strip(replace(lowercase(title), r"[^a-z0-9]+" => "-"), '-'), ".qmd")

function handle_dialog!(state, event)
    open = Bool(event["open"])
    open && read_study(state.inputs[])     # say what is wrong before choosing outputs
    state.dialog[] = open
end

# The report's choice of scenarios and outputs is written into the inputs,
# so that it is saved with them and offered again when the file is reopened.
function handle_save!(state, event)
    inputs = state.inputs[]
    outputs = String[x for x in event["outputs"]]
    chosen = String[x for x in event["scenarios"]]
    scenarios = filter(in(chosen), scenario_labels(inputs))
    isempty(scenarios) &&
        throw(ArgumentError("choose at least one scenario for the report"))
    inputs["report"] = Dict{String,Any}("scenarios" => scenarios,
        "outputs" => filter(in(outputs), REPORT_OUTPUTS))
    text = report(inputs)
    name = String(strip(get(event, "name", "")))
    name = isempty(name) ? file_name(get(inputs, "title", "")) :
        endswith(name, ".qmd") ? name : name * ".qmd"
    state.dialog[] = false
    state.download[] = Dict("name" => name, "text" => text)
    say!(state, "Saved $name. Render it with `quarto render $name`.")
end

function handle_open!(state, event)
    name, text = String(event["name"]), String(event["text"])
    inputs = endswith(lowercase(name), ".toml") ? TOML.parse(text) : report_inputs(text)
    read_study(inputs)                     # refuse a file whose inputs are not valid
    state.inputs[] = inputs
    state.line[] = 1
    state.selected[] = 1
    redraw_form!(state)
    log!(state, "Opened $name.")
    run!(state)
end

function handle_plot!(state, event)
    name = String(event["name"])
    name in PLOTS || throw(ArgumentError("no plot $(repr(name)); expected one of " *
        join(PLOTS, ", ")))
    state.plot[] = name
    redraw_results!(state)
end

function handle_select!(state, event)
    n = state.scenarios[] === nothing ? 0 : length(state.scenarios[])
    k = Int(event["index"])
    1 <= k <= n || throw(ArgumentError("no scenario $k; there are $n"))
    state.selected[] = k
    redraw_results!(state)
end

function handle_line!(state, event)
    state.line[] = clamp(Int(event["index"]), 1, length(state.inputs[]["lines"]))
    state.drawing[] += 1
end

function handle_tab!(state, event)
    tab = String(event["name"])
    tab in ("inputs", "outputs") ||
        throw(ArgumentError("no tab $(repr(tab)); expected inputs or outputs"))
    state.tab[] = tab
end

function handle_toggle!(state, event)
    section = String(event["section"])
    event["open"] ? delete!(state.closed, section) : push!(state.closed, section)
    return nothing
end

const HANDLERS = Dict(
    "set" => handle_set!, "unit" => handle_unit!, "current" => handle_current!,
    "add" => handle_add!, "remove" => handle_remove!,
    "dialog" => handle_dialog!, "save" => handle_save!, "open" => handle_open!,
    "plot" => handle_plot!, "select" => handle_select!,
    "line" => handle_line!, "tab" => handle_tab!, "toggle" => handle_toggle!)
