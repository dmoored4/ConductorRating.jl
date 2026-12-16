"""
    ConductorRatingGUI

A dashboard for ConductorRating, served from Julia (Bonito, CairoMakie): lines rated
under uncertain weather and surface, the rating as a distribution and its sensitivity to
each input, the sag and clearance of the span at an operating current, and the emergency
ratings through a contingency. A study
opens and saves as a Quarto report (`report`, `report_inputs`).

    using ConductorRatingGUI
    ConductorRatingGUI.run_gui()   # opens http://localhost:8080 in the browser

The rating is ConductorRating's IEEE 738. The structures and sag (`Sag`) are kept apart
from it, and the uncertainty and the emergency timeline are this GUI's own.
"""
module ConductorRatingGUI

using ConductorRating
using Unitful: Unitful, @u_str, ustrip, uconvert, dimension
using Random: Random
using Statistics: quantile, mean, var
using TOML: TOML
using OrdinaryDiffEq: OrdinaryDiffEq
using Bonito: Bonito, App, DOM, @js_str, onjs
using CairoMakie: CairoMakie   # draws the plots, as SVG in the page and in reports
using Makie: Observable, on

export read_study, run_study, report, report_inputs, report_template
export print_line, print_weather, print_scenario, print_results, print_method
export plot_inputs, plot_rating_and_sag, plot_ratings, plot_timeline, plot_sensitivity

include("sag/Sag.jl")
using .Sag: Sag

include("fields.jl")
include("conductors.jl")
include("uncertainty.jl")
include("dynamic.jl")
include("study.jl")
include("sensitivity.jl")
include("outputs.jl")
include("plots.jl")
include("report.jl")
include("examples.jl")
include("state.jl")
include("view.jl")

"""
    run_gui(; public_url = "", port = 8080, open_browser = isempty(public_url),
        stop_on_eof = false)

Serves the GUI (see [`serve`](@ref)) and waits until it stops, then says why. Served on
this computer only (no `public_url`), it opens the browser (unless `open_browser` is
false) and stops by itself when the last tab has closed; behind a tunnel (`share.sh`),
visitors come and go, so it does not. With `stop_on_eof`, it also stops when its
standard input closes: `gui/run.jl` runs it so, and closes it on Ctrl-C.
"""
function run_gui(; public_url = "", port = 8080, open_browser = isempty(public_url),
        stop_on_eof = false)
    local_only = isempty(public_url)
    server = serve(; public_url, port, open_browser, stop_when_closed = local_only)
    if stop_on_eof
        errormonitor(@async begin
            read(stdin)
            println("Stopped.")
            close(server)
        end)
    end
    wait(server)
    return nothing
end

"""
    serve(; host = "127.0.0.1", port = 8080, open_browser = true, public_url = "",
        docs = default_docs(), stop_when_closed = false) -> Bonito.Server

Serves the GUI at `http://host:port` and opens it in the browser. Each browser tab is a
session of its own. Bound to this computer only (`127.0.0.1`) unless `host` says
otherwise. Behind a tunnel or proxy, `public_url` is the address visitors use (see
`share.sh`). If `port` is taken, the GUI uses the next free one, or throws if there is a
`public_url`, which leads to `port`. Files are opened and saved by the visitor's
browser: the server reads and writes none.

With `stop_when_closed`, the server closes itself once its last tab has closed and no
other has opened for `GRACE` seconds (Bonito keeps a closed tab's session for half a
minute, in case it reconnects).

The documentation built in ConductorRating's `docs` folder
(`julia --project=docs docs/make.jl`) is served at `/docs/`, where the GUI's Docs link
points.
"""
function serve(; host = "127.0.0.1", port = 8080, open_browser = true, public_url = "",
        docs = default_docs(), stop_when_closed = false)
    # The first study and drawings compile for seconds: done here, not on the first visit.
    println("Preparing the first study…")
    state = new_state(report_inputs(report_template()))
    inputs_drawing(state)
    for plot in PLOTS
        outputs_drawing(merge(state, (; plot = Ref(plot))))
    end
    proxy = isempty(public_url) ? (;) : (; proxy_url = public_url)
    tabs = new_tabs()
    server = Ref{Any}(nothing)        # the server, for the tabs to stop it
    on_tab(change) = tab_changed!(tabs, change, server[], stop_when_closed)
    server[] = Bonito.Server(app(; on_tab), host, port; proxy...)
    # With `port` taken, Bonito serves on the next free one. The tunnel or proxy knows only
    # `port`: visitors would see whatever holds it, such as an older GUI.
    if server[].port != port && !isempty(public_url)
        close(server[])
        error("port $port is in use, perhaps by a GUI still running: stop that one first " *
            "(`lsof -nP -iTCP:$port -sTCP:LISTEN` shows its PID)")
    end
    serve_docs!(server[], docs)
    url = "http://localhost:$(server[].port)"
    println("ConductorRating GUI at $url", isempty(public_url) ? "" : " and $public_url",
        stop_when_closed ? ". It stops when its last tab closes, or with Ctrl-C." :
            ". Press Ctrl-C to stop.")
    open_browser && Bonito.HTTPServer.openurl(url)
    return server[]
end

# The browser tabs open on a server: how many, and a count of every opening and closing,
# so that a stop planned when the last tab closed is called off by any change since.
# Sessions open and close on more than one thread, hence the lock.
new_tabs() = (; lock = ReentrantLock(), open = Ref(0), changes = Ref(0))

# Seconds without a tab before the server stops, after Bonito's own half minute.
const GRACE = 5

function tab_changed!(tabs, change, server, stop)
    open, seen = @lock tabs.lock (tabs.open[] += change, tabs.changes[] += 1)
    stop && open == 0 || return nothing
    Timer(GRACE) do _
        @lock(tabs.lock, tabs.changes[] == seen) || return
        println("The last tab was closed: the GUI has stopped.")
        close(server)
    end
    return nothing
end

# The documentation built from this repository, next to the GUI.
default_docs() = joinpath(pkgdir(ConductorRating), "docs", "build")

# The page the GUI's Docs link opens.
const DOCS_PAGE = "/docs/gui.html"

function serve_docs!(server, docs)
    if isfile(joinpath(docs, "index.html"))
        Bonito.route!(server, r"/docs/.*" => Bonito.FolderServer(docs))
    else
        @warn "No documentation in $docs: the Docs link shows how to build it."
        Bonito.route!(server, r"/docs/.*" => _ -> Bonito.HTTP.Response(404,
            ["Content-Type" => "text/plain; charset=utf-8"],
            "The documentation is not built. In the ConductorRating repository, run\n\n" *
            "    julia --project=docs docs/make.jl\n\nthen start the GUI again."))
    end
    return server
end

end
