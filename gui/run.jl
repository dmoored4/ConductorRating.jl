# Opens the ConductorRating GUI in the browser:
#
#     julia gui/run.jl
#
# The first run installs this folder's environment (Bonito, CairoMakie, OrdinaryDiffEq),
# which takes a few minutes. It stops when its last browser tab has
# closed (after about half a minute), or with Ctrl-C. `share.sh` runs this with a
# public URL; it then runs until Ctrl-C.

import Pkg
Pkg.activate(@__DIR__)
Pkg.instantiate()

# The GUI runs in a Julia process of its own, in a process group of its own, so that
# Ctrl-C in this terminal reaches only this script, which then closes the GUI's input:
# the GUI stops and exits cleanly. Ctrl-C reaching the GUI's process itself would end
# it at once, printing a backtrace and an error from Makie's cleanup at exit.
code = "using ConductorRatingGUI; " *
    "ConductorRatingGUI.run_gui(; public_url = get(ARGS, 1, \"\"), stop_on_eof = true)"
gui = Cmd(`$(Base.julia_cmd()) --project=$(@__DIR__) -e $code $ARGS`; detach = true)
Base.exit_on_sigint(false)                 # Ctrl-C is an InterruptException, below
process = open(gui, "w", stdout)
try
    wait(process)
catch err
    err isa InterruptException || rethrow()
    close(process.in)
    wait(process)
end
