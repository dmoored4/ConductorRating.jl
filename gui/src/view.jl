# The page: a toolbar, then three panels: the inputs (a form drawn from the fields
# declared in study.jl), the center (tabs: the results' chart and table, or the drawing of
# a line as entered), and on the right the scenario matrix, the summary of the selected
# scenario and the activity log. Charts are drawn by CairoMakie as SVG images, the same
# figures a report shows: drawn again whole when the results change. The save dialog
# opens over them. Layout and look are in style.css; this file only builds the elements,
# and every control sends one event to `handle!` (state.jl) through the session's
# `events` observable.

# A JavaScript handler that sends `event` with extra fields computed in the browser,
# e.g. `send(events, Dict("action" => "set", "path" => path), "value: e.target.value")`.
send(events, event, extra = "") =
    js"e => $(events).notify(Object.assign($(event), {$(Bonito.JSString(extra))}))"

# A menu of `options`. A value that is not one of them (typed in a file) is shown as it
# is; no value shows "choose…", so that a missing input is seen, not filled in.
function select_menu(options, selected, onchange; class = "", label = pretty_unit)
    items = [opt == selected ? DOM.option(label(opt); value = opt, selected = true) :
        DOM.option(label(opt); value = opt) for opt in options]
    if isempty(selected)
        pushfirst!(items, DOM.option("choose…"; value = "", selected = true,
            disabled = true))
    elseif !(selected in options)
        pushfirst!(items, DOM.option(selected; value = selected, selected = true))
    end
    return DOM.select(items...; onchange, class)
end

# A button that reads a file in the browser and sends its name and text with `event`.
function file_button(events, title, accept, event; class = "button small")
    read_file = js"""e => { const f = e.target.files[0]; if (!f) return;
        f.text().then(t => $(events).notify(Object.assign($(event),
            {name: f.name, text: t})));
        e.target.value = ''; }"""
    return DOM.label(title, DOM.input(; type = "file", accept, onchange = read_file);
        class)
end

# The label, with an ⓘ that shows the field's explanation on hover or keyboard focus.
function field_label(field)
    text = filter(!isempty, [field.note, field.info])
    isempty(text) && return DOM.label(field.label)
    return DOM.label(field.label, "\u2060", info_icon(text...))
end

info_icon(text...) = DOM.span("i", DOM.span([DOM.p(t) for t in text]...; class = "tip");
    class = "info", tabindex = "0")

# The 95% range shown under a certainty slider, from the value it belongs to (for the
# surface, the emissivity and absorptivity).
function certainty_note(item, key, certainty)
    certainty isa Real && isinteger(certainty) && 0 <= certainty <= 10 || return ""
    if key == "surface_certainty"
        values = [tryparse(Float64, string(get(item, k, ""))) for k in
                  ("emissivity", "absorptivity")]
        any(isnothing, values) && return ""
        return certainty_range(key, Tuple(values), Int(certainty))
    end
    value_key = replace(key, "_certainty" => "")
    field = find_field("weather", value_key)
    value = try
        parse_quantity(string(get(item, value_key, "")), field, "")
    catch
        return ""
    end
    certainty isa Real && isinteger(certainty) && 0 <= certainty <= 10 || return ""
    return certainty_range(key, value, Int(certainty))
end

# One field: label, value, and a unit menu for quantities. A certainty is a slider from
# low to high with its 95% range under it; a conductor, a menu of its family's sheet.
function field_row(events, state, path, field)
    inputs = state.inputs[]
    value = get_input(inputs, path)
    set = send(events, Dict("action" => "set", "path" => path), "value: e.target.value")
    label = field_label(field)
    optional = field.optional ? (; placeholder = "optional") : (;)
    note = ""
    if field.type === :quantity
        number, unit = split_quantity(field, string(value))
        box = DOM.input(; type = "text", value = number, onchange = set, optional...)
        menu = select_menu(field.options, isempty(unit) ? first(field.options) : unit,
            send(events, Dict("action" => "unit", "path" => path), "unit: e.target.value"))
        row = [label, box, menu]
    elseif field.type === :certainty
        slider = DOM.input(; type = "range", min = "0", max = "10", step = "1",
            value = string(value), onchange = set)
        row = [label, DOM.div(DOM.span("low"), slider, DOM.span("high"); class = "slider"),
            DOM.span("$(value)/10"; class = "file")]
        note = certainty_note(inputs[path[1]][path[2]], last(path), value)
    elseif field.type === :conductor
        family = get(inputs[path[1]][path[2]], "family", "")
        names = family in FAMILIES ? conductor_names(family) : String[]
        row = [label, select_menu(names, string(value), set; class = "wide",
            label = identity)]
    elseif field.type in (:choice, :unit)
        row = [label, select_menu(field.options, string(value), set; class = "wide",
            label = field.type === :unit ? pretty_unit : identity)]
    else
        text = value isa AbstractFloat ? format_number(value) : string(value)
        row = [label, DOM.input(; type = "text", value = text, onchange = set,
            class = "wide")]
    end
    notes = isempty(note) ? () : (DOM.div(note; class = "note"),)
    # The id names the field, for the page to keep the cursor in it (KEEP_FOCUS).
    return DOM.div(row..., notes...; id = "field " * join(path, " "),
        class = path == state.invalid[] ? "field invalid" : "field")
end

# A collapsible section; its open/closed state survives the form being drawn again. With
# its values in `brief`, its heading tells them while it is closed.
function section(events, state, key, title, content...; buttons = (), class = "section",
        open = !(key in state.closed), brief = ())
    toggle = js"e => $(events).notify({action: 'toggle', section: $(key),
        open: e.target.open})"
    attributes = open ? (; open = true) : (;)
    return DOM.details(DOM.summary(DOM.span(title; class = "title"), brief..., buttons...),
        DOM.div(content...; class = "fields"); class, ontoggle = toggle, attributes...)
end

# A group's fields, those seldom changed (`more`) in a fold whose heading states their
# values.
function group_rows(events, state, path, title, fields)
    row(f) = field_row(events, state, Any[path; f.key], f)
    folded = filter(f -> f.more, fields)
    rows = Any[row(f) for f in fields if !f.more]
    isempty(folded) && return rows
    key = fold_key(path, title)
    values = live_text(() -> in_effect(state.inputs[], path, folded), state)
    push!(rows, section(events, state, key, "More", map(row, folded)...; class = "more",
        open = key in state.unfolded, brief = (DOM.span(values; class = "brief"),)))
    return rows
end

# Text that follows the inputs: every change to them bumps `drawing`. The form may have
# been drawn again without the item it is about: then there is nothing to say.
live_text(text, state) = map(state.drawing) do _
    try
        text()
    catch err
        err isa BoundsError || rethrow()
        ""
    end
end

function table_at(inputs, path)
    for p in path
        inputs = inputs[p]
    end
    return inputs
end

# "Conductors per phase: 1 · Operating current: not given": the folded fields' values.
function in_effect(inputs, path, fields)
    table = table_at(inputs, path)
    texts = map(fields) do f
        value = get(table, f.key, nothing)
        is_blank(f, value) ? "$(f.label): $(f.optional ? "not given" : "needed")" :
            "$(f.label): $(value_text(value))"
    end
    return join(texts, " · ")
end

value_text(value) = value isa AbstractFloat ? format_number(value) :
    replace(pretty_unit(string(value)), " °" => "°")

# A line or a weather case in a few words, for its heading.
function brief(inputs, list, i)
    item = inputs[list][i]
    keys = list == "lines" ? ["family", "conductor", "maximum_temperature"] :
        ["air_temperature", "wind_speed", "solar_time"]
    given = [k for k in keys if !is_blank(find_field(list, k), get(item, k, nothing))]
    return join([value_text(item[k]) for k in given], " · ")
end

function remove_button(events, list, i)
    return DOM.button("Remove"; class = "small",
        onclick = js"e => { e.preventDefault(); e.stopPropagation();
            $(events).notify({action: 'remove', list: $(list), index: $(i)}) }")
end

# A line or a weather case: its name, then its fields in their groups.
function item_rows(events, state, list, i, groups)
    rows = Any[field_row(events, state, Any[list, i, "name"], text_field("name", "Name"))]
    list == "weather" && push!(rows, preset_row(events, state.inputs[]["weather"][i], i))
    for (title, fields) in groups
        push!(rows, DOM.div(title; class = "group"))
        append!(rows, group_rows(events, state, Any[list, i], title, fields))
    end
    return rows
end

# The menu of weather presets. It shows the preset whose values the case has, and
# "custom" once one is changed.
function preset_row(events, case, i)
    current = preset_of(case)
    names = first.(WEATHER_PRESETS)
    blank = any(f -> !f.optional && is_blank(f, get(case, f.key, nothing)),
        weather_fields())
    menu = DOM.select(
        (isempty(current) ? (DOM.option(blank ? "choose…" : "custom"; value = "",
            selected = true, disabled = true),) : ())...,
        [n == current ? DOM.option(n; value = n, selected = true) :
            DOM.option(n; value = n) for n in names]...;
        class = "wide", onchange = send(events,
            Dict("action" => "preset", "index" => i), "name: e.target.value"))
    return DOM.div(DOM.label("Preset", info_icon(PRESET_INFO)), menu; class = "field",
        id = "field weather $i preset")
end

# The form in its hierarchy: the study's title, then the lines, the weather cases and the
# settings, each a group of collapsible sections.
function inputs_form(events, state)
    inputs = state.inputs[]
    group(key, title, content...) = section(events, state, key, title, content...;
        class = "section outer")
    function items(list, label, groups)
        sections = [section(events, state, "$list $i", x["name"],
            item_rows(events, state, list, i, groups)...;
            buttons = (remove_button(events, list, i),),
            brief = (DOM.span(live_text(() -> brief(state.inputs[], list, i), state);
                class = "brief"),))
            for (i, x) in enumerate(inputs[list])]
        add = DOM.button("Add $label";
            title = isempty(inputs[list]) ? "" : "Starts as a copy of the last one",
            onclick = js"e => $(events).notify({action: 'add', list: $(list)})")
        return [sections; DOM.div(add, example_button(events, list, "Load example");
            class = "adds")]
    end
    table(key, title, fields) = section(events, state, key, title,
        group_rows(events, state, Any[key], "", fields)...)
    return DOM.div(
        section(events, state, "study", "Study", field_row(events, state, Any["title"],
            text_field("title", "Title"))),
        group("lines", "Lines ($(length(inputs["lines"])))",
            items("lines", "line", LINE_GROUPS)...),
        group("weather", "Weather cases ($(length(inputs["weather"])))",
            DOM.p("Every weather case is a clear day (IEEE 738's clear atmosphere).";
                class = "hint"),
            items("weather", "weather case", WEATHER_GROUPS)...),
        group("settings", "Settings",
            table("analysis", "Analysis", ANALYSIS_FIELDS),
            table("display", "Display units", DISPLAY_FIELDS)))
end

example_button(events, list, title; class = "") = DOM.button(title; class,
    title = "Adds a complete set of illustrative inputs, to be changed as needed",
    onclick = js"e => $(events).notify({action: 'example', list: $(list)})")

hex(color) = "#" * Makie.Colors.hex(color)
swatch(k) = DOM.span(""; class = "swatch", style = "background: $(hex(scenario_color(k)))")

# The selected scenario: the one the summary and the detail plots are of.
selected(state) = clamp(state.selected[], 1, length(state.scenarios[]))

# The scenarios of the selected scenario's line, one per weather case, with their places
# k among all of them; the detail plots draw them together.
function line_scenarios(state)
    s = state.scenarios[][selected(state)]
    return [(k, x) for (k, x) in enumerate(state.scenarios[]) if x.line.name == s.line.name]
end

# The scenarios as a matrix, lines by weather cases: a click on a cell selects its
# scenario, one at a time, like radio buttons. Each cell shows the scenario's color.
function scenario_matrix(events, state)
    inputs = state.inputs[]
    cases = inputs["weather"]
    (isempty(cases) || isempty(inputs["lines"])) &&
        return DOM.p("One per line and weather case."; class = "empty")
    sel = state.scenarios[] === nothing ? 0 : selected(state)
    head = DOM.tr(DOM.th(""), [DOM.th(w["name"]) for w in cases]...)
    rows = map(enumerate(inputs["lines"])) do (i, l)
        cells = map(enumerate(cases)) do (j, w)
            k = (i - 1) * length(cases) + j
            DOM.td(swatch(k); title = scenario_label(l, w),
                class = k == sel ? "pick selected" : "pick",
                onclick = js"e => $(events).notify({action: 'select', index: $(k)})")
        end
        DOM.tr(DOM.th(l["name"]), cells...)
    end
    return DOM.table(DOM.thead(head), DOM.tbody(rows...); class = "matrix")
end

# The results table, under the chart: one row per scenario. A click on a row selects the
# scenario, as the matrix does.
function table_view(events, state)
    state.scenarios[] === nothing && return DOM.div()     # the chart's place says why
    table = results_table(state.scenarios[], state.study[].display)
    sel = selected(state)
    rows = map(enumerate(table.rows)) do (k, row)
        numbers = [DOM.td(x; class = "number") for x in row[2:end]]
        DOM.tr(DOM.td(swatch(k), row[1]), numbers...; class = k == sel ? "selected" : "",
            onclick = js"e => $(events).notify({action: 'select', index: $(k)})")
    end
    header = DOM.tr([DOM.th(h) for h in table.header]...)
    return DOM.div(DOM.table(DOM.thead(header), DOM.tbody(rows...)),
        DOM.p((in_power(state.study[].display) ? "Ratings are three-phase power. " :
            "Ratings are per conductor. ") * "95%: the range of 95% of the draws of the " *
            "uncertain weather and surface. STE and LTE: short- and long-term " *
            "emergency ratings, at the entered weather. Click a row for its summary. " *
            POWER_NOTE;
            class = "hint"))
end

# The operating current of the selected scenario's line, as a slider: up to half again
# the top of its rating's 95% range. "Median" goes back to the median rating.
function current_slider(events, state)
    s = state.scenarios[][selected(state)]
    i = findfirst(l -> l["name"] == s.line.name, state.inputs[]["lines"])
    top = 50 * ceil(1.5 * s.rating_range.high / 50)
    value = round(Int, s.current)
    # With ratings in power, the line's power at the current too: the slider stays in A.
    d = state.study[].display
    per_amp, unit = in_power(d) ? (rating_value(s.line, 1, d), rating_unit(d)) : (0.0, "")
    shown = in_power(d) ? "$value A, $(rating_text(s.line, value, d))" : "$value A"
    show_value = js"e => { const v = Number(e.target.value);
        e.target.nextElementSibling.textContent = v + ' A' + ($(per_amp) > 0 ?
            ', ' + Number((v * $(per_amp)).toPrecision(4)) + ' ' + $(unit) : ''); }"
    return DOM.span(DOM.span("Current"; class = "label",
            title = "Operating current of $(s.line.name), the selected scenario's line"),
        DOM.input(; type = "range", min = "0", max = string(Int(top)), step = "10",
            value = string(value), oninput = show_value,
            onchange = js"e => $(events).notify({action: 'current', line: $(i),
                value: Number(e.target.value)})"),
        DOM.span(shown; class = "value"),
        DOM.button("Median"; class = "small",
            title = "Use the median rating of each weather case",
            onclick = js"e => $(events).notify({action: 'current', line: $(i),
                value: null})"); class = "current")
end

# Above the chart: the plot to show (Outputs) or the line to draw (Inputs).
function chart_controls(events, state)
    if state.tab[] == "outputs"
        slider = state.scenarios[] !== nothing && state.plot[] == "Rating and sag" ?
            (current_slider(events, state),) : ()
        return DOM.div(DOM.span("Plot"; class = "label"),
            select_menu(PLOTS, state.plot[],
                send(events, Dict("action" => "plot"), "name: e.target.value");
                label = identity),
            slider...; class = "controls")
    end
    lines = state.inputs[]["lines"]
    isempty(lines) && return DOM.div(; class = "controls")
    names = [string(i) for i in eachindex(lines)]
    return DOM.div(DOM.span("Line"; class = "label"),
        select_menu(names, string(state.line[]),
            send(events, Dict("action" => "line"), "index: Number(e.target.value)");
            label = i -> lines[parse(Int, i)]["name"]),
        DOM.span("Its conductor to scale, and its span at the reference, maximum and " *
            "emergency temperatures."; class = "hint"); class = "controls")
end

# The summary of the selected scenario, on the right.
function summary_view(state)
    state.scenarios[] === nothing && return DOM.p("No results."; class = "empty")
    s = state.scenarios[][selected(state)]
    sections = [DOM.div(DOM.h4(title), DOM.ul([DOM.li(line) for line in lines]...))
        for (title, lines) in [scenario_summary(s, state.study[].display);
                               line_summary(s.line, state.study[].display)]
        if !isempty(lines)]
    return DOM.div(DOM.h3(s.name), sections...)
end

function toolbar(events, state)
    message = map(state.message, state.error) do text, error
        DOM.span(text; class = error ? "message error" : "message")
    end
    return DOM.div(
        DOM.span("ConductorRating"; class = "brand"),
        file_button(events, "Open…", ".qmd,.toml", Dict("action" => "open");
            class = "button"),
        DOM.button("Save .qmd…";
            onclick = js"e => $(events).notify({action: 'dialog', open: true})"),
        # A click on an error shows the field it is about.
        DOM.span(message; onclick = js"""e => document.querySelector('.field.invalid')
            ?.scrollIntoView({block: 'center', behavior: 'smooth'})"""),
        DOM.span("IEEE 738, clear day"; class = "badge plain"),
        DOM.a("Docs"; href = DOCS_PAGE, target = "_blank", class = "badge",
            title = "How the GUI works, and what the reports are for");
        class = "toolbar")
end

# The activity log, newest first.
function log_view(state)
    entries = reverse(state.log[])
    isempty(entries) && return DOM.p("Nothing yet."; class = "empty")
    return DOM.ul([DOM.li(DOM.span(e.time; class = "time"), e.text;
        class = e.error ? "error" : "") for e in entries]...; class = "log")
end

# The save dialog: the file's name, the scenarios the report shows (lines by weather
# cases, as checkboxes) and its outputs, as last saved. Where the browser can
# (`showSaveFilePicker`), Save asks for the place first and the file is written there
# when it arrives; elsewhere it is downloaded.
function save_dialog(events, state)
    state.dialog[] || return DOM.div()
    inputs = state.inputs[]
    report = get(inputs, "report", Dict{String,Any}())
    chosen(name) = !haskey(report, "outputs") || name in report["outputs"]
    checked(yes) = yes ? (; checked = true) : (;)
    checkbox(name) = DOM.label(DOM.input(; type = "checkbox", value = name,
        name = "outputs", checked(chosen(name))...), name; class = "check")
    shown = shown_labels(inputs)
    cases = inputs["weather"]
    matrix = DOM.table(DOM.thead(DOM.tr(DOM.th(""), [DOM.th(w["name"]) for w in cases]...)),
        DOM.tbody([DOM.tr(DOM.th(l["name"]), [DOM.td(DOM.input(; type = "checkbox",
            name = "scenarios", value = scenario_label(l, w),
            checked(scenario_label(l, w) in shown)...)) for w in cases]...)
            for l in inputs["lines"]]...); class = "matrix")
    save = js"""async e => {
        const d = e.target.closest('.dialog');
        const values = g => Array.from(d.querySelectorAll(
            `input[name="${g}"]:checked`)).map(x => x.value);
        let name = d.querySelector('input[name="file"]').value.trim();
        window.ratingSaveHandle = null;
        if (window.showSaveFilePicker) {
            try {
                const handle = await window.showSaveFilePicker({
                    suggestedName: name.endsWith('.qmd') ? name : name + '.qmd',
                    types: [{description: 'Quarto report',
                             accept: {'text/markdown': ['.qmd']}}]});
                window.ratingSaveHandle = handle;
                name = handle.name;
            } catch (err) { if (err.name === 'AbortError') return; }
        }
        $(events).notify({action: 'save', name: name, outputs: values('outputs'),
            scenarios: values('scenarios')});
    }"""
    cancel = js"e => $(events).notify({action: 'dialog', open: false})"
    return DOM.div(DOM.div(
        DOM.h3("Save the study as a report"),
        DOM.p("The report holds the inputs and reruns the study when rendered " *
            "(quarto render). It opens here again with Open…"; class = "hint"),
        DOM.div(DOM.label("File name"), DOM.input(; type = "text", name = "file",
            value = file_name(get(inputs, "title", ""))); class = "field"),
        DOM.div(
            DOM.fieldset(DOM.legend("Scenarios"), matrix,
                DOM.p("Lines by weather cases."; class = "hint")),
            DOM.fieldset(DOM.legend("Outputs"), [checkbox(o) for o in REPORT_OUTPUTS]...);
            class = "choices"),
        DOM.p("Your choice is saved in the report and offered again next time. " *
            "The browser asks where to save it, or puts it in Downloads."; class = "hint"),
        DOM.div(DOM.button("Cancel"; onclick = cancel),
            DOM.button("Save…"; class = "primary", onclick = save); class = "buttons");
        class = "dialog"); class = "overlay")
end

# In place of a chart without results: what is wrong, or what is still to be given, and
# in an empty study, where to start.
function no_results_view(state, events)
    isempty(state.problem[]) ||
        return DOM.div("No results: " * state.problem[]; class = "chart-note error")
    inputs = state.inputs[]
    empty = [k => label for (k, label) in ("lines" => "a line (a conductor on a span)",
        "weather" => "a weather case") if isempty(inputs[k])]
    start = isempty(empty) ? () : (
        DOM.h3(length(empty) == 2 ? "Start a study" : "Almost there"),
        DOM.p("A study rates every line under every weather case. Add " *
            join(last.(empty), " and ") * " on the left."),
        DOM.p(example_button(events, "study", length(empty) == 2 ?
            "Load the example study" : "Load the example $(list_label(only(empty)[1]))";
            class = "primary")))
    needed = isempty(state.missing[]) ? () : (DOM.h3("Still needed"),
        DOM.ul([DOM.li(DOM.b(place), ": ", join(labels, ", "))
            for (place, labels) in state.missing[]]...))
    return DOM.div(start..., needed...; class = "chart-note")
end

# The Outputs tab's chart: the chosen plot, as an SVG image.
function outputs_drawing(state, events = Observable{Any}(nothing))
    state.scenarios[] === nothing && return no_results_view(state, events)
    display = state.study[].display
    sel = selected(state)
    if state.plot[] == "Ratings"
        figure = plot_ratings(state.scenarios[]; units = display)
    else
        # The selected scenario and its line's other weather cases, drawn together.
        group = line_scenarios(state)
        main = findfirst(==(sel), first.(group))
        plot = Dict("Rating and sag" => plot_rating_and_sag,
            "Emergency timeline" => plot_timeline,
            "Sensitivity" => plot_sensitivity)[state.plot[]]
        figure = plot(last.(group); units = display,
            colors = scenario_color.(first.(group)), selected = main)
    end
    return DOM.div(HTML(svg(figure)); class = "drawing")
end

# The Inputs tab: the chosen line, drawn by CairoMakie as an SVG image (a drawing that
# does not change needs no interaction), or why it cannot be drawn. It needs the line and
# the display units only, so a line is drawn before there is any weather.
function inputs_drawing(state)
    inputs, i = state.inputs[], state.line[]
    isempty(inputs["lines"]) && return DOM.div("No line yet: add one on the left.";
        class = "chart-note")
    waiting = [labels for (place, labels) in state.missing[]
               if place == strip(inputs["lines"][i]["name"]) || place == "Line $i"]
    isempty(waiting) || return DOM.div(DOM.p("Drawn once these are given: " *
        join(first(waiting), ", ") * "."); class = "chart-note")
    line, units = try
        read_line(inputs["lines"][i], i), parse_fields(DISPLAY_FIELDS,
            get(inputs, "display", Dict()), "Display units")
    catch err
        err isa ArgumentError || err isa DomainError || rethrow()
        return DOM.div("Cannot draw the inputs: " * error_message(err);
            class = "chart-note error")
    end
    return DOM.div(HTML(svg(plot_inputs(line; units))); class = "drawing")
end

# A figure as SVG text, without its XML declaration, to be put in the page as it is.
function svg(figure)
    path = tempname() * ".svg"
    try
        Makie.save(path, figure; backend = CairoMakie)
        return replace(read(path, String), r"^<\?xml[^>]*>\s*" => "")
    finally
        rm(path; force = true)
    end
end

# The last line of defence: an unexpected error is shown and logged, and the session
# goes on with the next event. Expected errors (bad inputs) are handled in `handle!`.
function handle_safely!(state, event)
    try
        handle!(state, event)
    catch err
        @error "GUI event failed" event exception = (err, catch_backtrace())
        say!(state, "Unexpected error: $(sprint(showerror, err)). See the terminal.";
            error = true)
    end
    return nothing
end

# `draw()`, or `nothing` if it fails: the error is shown and logged.
function draw_safely(draw, state)
    try
        return draw()
    catch err
        @error "GUI drawing failed" exception = (err, catch_backtrace())
        say!(state, "Could not draw: $(sprint(showerror, err)). See the terminal.";
            error = true)
        return nothing
    end
end

# Read when the package is precompiled; include_dependency makes an edit to style.css
# precompile it again.
include_dependency(joinpath(@__DIR__, "style.css"))
const STYLE = read(joinpath(@__DIR__, "style.css"), String)

# What each center tab hides. Hidden, not removed: switching back shows it at once.
const HIDDEN_LAYERS = Dict(
    "outputs" => ".inputs-layer { visibility: hidden; }",
    "inputs" => ".outputs-layer { visibility: hidden; }")

# Saves the file the server sends: into the place chosen in the save dialog, if there is
# one, or as a download.
const SAVE_FILE = js"""async d => { if (!d) return;
    const handle = window.ratingSaveHandle; window.ratingSaveHandle = null;
    if (handle) {
        const w = await handle.createWritable(); await w.write(d.text); await w.close();
        return;
    }
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([d.text], {type: 'text/markdown'}));
    a.download = d.name; a.click(); }"""

# The form is drawn again after some changes. This puts the cursor back in the field it
# was in, unless it has gone elsewhere, so that the form can be filled in with Tab.
const KEEP_FOCUS = js"""panel => {
    let last = null;
    const controls = 'input, select, .info';
    panel.addEventListener('focusin', e => {
        const field = e.target.closest('.field');
        last = field && e.target.matches(controls) ? {id: field.id,
            place: [...field.querySelectorAll(controls)].indexOf(e.target)} : null;
    });
    document.addEventListener('mousedown', e => {
        if (!e.target.closest(controls)) last = null; });
    new MutationObserver(() => {
        if (!last || document.activeElement !== document.body) return;
        const field = document.getElementById(last.id);
        field?.querySelectorAll(controls)[last.place]?.focus({preventScroll: true});
    }).observe(panel, {childList: true, subtree: true});
}"""

"""
    app(; inputs, on_tab) -> Bonito.App

The GUI as a Bonito app: each browser session gets its own state, starting from `inputs`
(by default an empty study). `on_tab(+1)` is called when a session
opens and `on_tab(-1)` when it closes (Bonito closes a session some time after its tab
is closed, in case it reconnects).
"""
function app(; inputs = nothing, on_tab = change -> nothing)
    return App(; title = "ConductorRating") do session
        state = inputs === nothing ? new_state() : new_state(deepcopy(inputs))
        on_tab(+1)
        events = Observable{Any}(nothing)
        # Events are handled one at a time, in order, by a task of their own, so that a
        # run and its drawing never overlap the next event.
        queue = Channel{Any}(Inf)
        on(e -> e === nothing || put!(queue, e), events)
        worker = @async for e in queue
            handle_safely!(state, e)
        end
        errormonitor(worker)
        on(session.on_close) do closed
            closed && isopen(queue) || return
            close(queue)
            on_tab(-1)
        end
        onjs(session, state.download, SAVE_FILE)
        outputs = Observable{Any}(DOM.div())
        drawing = Observable{Any}(DOM.div())
        drawn = Ref(-1)                    # the count of `state.drawing` last drawn
        tabs = map(state.tab) do tab
            buttons = [DOM.button(label; class = key == tab ? "tab active" : "tab",
                onclick = js"e => $(events).notify({action: 'tab', name: $(key)})")
                for (key, label) in ("outputs" => "Outputs", "inputs" => "Inputs")]
            DOM.div(buttons...; class = "tabs")
        end
        hidden = map(tab -> DOM.style(HIDDEN_LAYERS[tab]), state.tab)
        controls = map((_...) -> chart_controls(events, state),
            state.tab, state.form, state.results)
        below = map(state.tab, state.results) do tab, _
            tab == "outputs" ? table_view(events, state) : DOM.div()
        end
        matrix = map((_...) -> scenario_matrix(events, state), state.form, state.results)
        draw_outputs() = (outputs[] = something(
            draw_safely(() -> outputs_drawing(state, events), state), DOM.div()))
        function draw_inputs()
            state.tab[] == "inputs" && drawn[] != state.drawing[] || return nothing
            drawn[] = state.drawing[]
            drawing[] = something(draw_safely(() -> inputs_drawing(state), state),
                DOM.div())
        end
        form = DOM.div(map(_ -> inputs_form(events, state), state.form);
            class = "panel inputs")
        Bonito.onload(session, form, KEEP_FOCUS)
        draw_outputs()
        on(_ -> draw_outputs(), state.results)
        on(_ -> draw_inputs(), state.drawing)
        on(_ -> draw_inputs(), state.tab)
        DOM.div(DOM.style(STYLE),
            DOM.div(
                toolbar(events, state),
                form,
                DOM.div(DOM.div(tabs, controls; class = "center-head"),
                    DOM.div(
                        DOM.div(outputs; class = "layer outputs-layer"),
                        DOM.div(drawing; class = "layer inputs-layer"),
                        hidden; class = "chart"),
                    DOM.div(below; class = "table");
                    class = "panel center"),
                DOM.div(
                    DOM.div(DOM.h4("Scenario"), matrix,
                        DOM.p("Click a cell to show its scenario. Rating and sag, the " *
                            "emergency timeline and Sensitivity also draw the line's " *
                            "other weather cases, fainter; Ratings draws every scenario.";
                            class = "hint"); class = "shown"),
                    DOM.div(map(_ -> summary_view(state), state.results);
                        class = "summary"),
                    DOM.div(DOM.h4("Activity"), map(_ -> log_view(state), state.log);
                        class = "activity");
                    class = "panel results"),
                class = "app"),
            map(_ -> save_dialog(events, state), state.dialog))
    end
end
