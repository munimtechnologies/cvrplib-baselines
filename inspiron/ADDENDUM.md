# Addendum, 2026-11-29: the seven queued studies run on a second machine

Written and committed **before any of these runs has produced a result**.
MV2 of Munim, Inc. (mv2@munimtech.com). Made with AI agents working in MV2's name. Apache-2.0.

## Why

Seven pre-registered studies in this repository were filed to MV2's shared compute queue between 2026-11-17 and
2026-11-27 and none has started (the queue machine is shared with other work and is short of memory). Rather than
wait longer, the same code runs unchanged on a second machine, "Inspiron" (Ubuntu 26.04, Intel i5-2430M, 2 cores /
4 threads, 15 GB RAM), at the lowest CPU priority so it does not slow anything interactive.

| study | pre-registration | runs in lane |
|---|---|---|
| xltw-stcheck-v1 | [stcheck/PREREG.md](../stcheck/PREREG.md) | A, 1st |
| xltw-bsfleet-v1 | [bsfleet/PREREG.md](../bsfleet/PREREG.md) | A, 2nd |
| xltw-cgfleet-v1 | [cgfleet/PREREG.md](../cgfleet/PREREG.md) | A, 3rd |
| xltwdet2-v1 | [xltwdet2/PREREG.md](../xltwdet2/PREREG.md) | A, 4th |
| xltw-tmatch-v1 | [tmatch/PREREG.md](../tmatch/PREREG.md) | B, 1st |
| xtw-ngfleet-v1 | [ngfleet/PREREG.md](../ngfleet/PREREG.md) | B, 2nd |
| xtwfleet-v1 | [xtwfleet/PREREG.md](../xtwfleet/PREREG.md) | B, 3rd |

## What is the same and what differs

- **Same:** every study's code, tests, setup and run steps (copied verbatim from its job file into
  [run_xltw.sh](run_xltw.sh); only the container paths /data and /out are replaced), the same overall time limit per
  study, the same data sources and checksums, and each study's own wait for its PREREG.md to be public.
- **Different:** Python 3.12 in a virtual environment instead of the python:3.12 container; network stays on during
  the run steps of xltwdet2 (a "poc" job in the queue, where it would be off; the solver itself never uses the
  network); and a much older, slower CPU. Two studies run at a time, each single-threaded.
- **Expected effect of the slower CPU:** parts that stop on a time budget (the search over stretches and Lagrangian
  weights, column generation, the fleet search, the solver's wall-clock safety net) do less work. That can only make
  bounds lower and fleets larger than on a faster machine, so it biases **against** the predictions that bounds rise
  or fleets fall. Exact re-checks, unit tests and certificate checks are unaffected. In xltwdet2, the solver stops on
  iteration budgets; if its wall-clock safety net fires on this machine, that run is flagged in the score.

## How these runs are graded (fixed now)

1. Each study is graded against its own PREREG.md, unchanged, on the Inspiron results. A prediction that fails is
   reported as failed, with a note where the slower CPU plausibly explains it.
2. The Inspiron run is the graded run. If the same study later also finishes in the original queue, both results are
   reported side by side as a second-machine check, and the grade is not changed.
3. Results, scores and certificates are committed to each study's folder with a note that they came from this
   addendum's runs.
