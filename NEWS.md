# 0.2.0 (January 2027)

No model input, equation or result changed.

- The repository can now be installed and loaded as an R package, with one list
  of the packages it needs (`DESCRIPTION`) and their exact versions
  (`renv.lock`).
- The LeFort model moved to `R/` and is split into one short function per step.
  The old file name still loads it.
- The LeFort and shared models take `verbose = FALSE` to run without printing.
- The LeFort and shared models have worked examples in their help pages.
- One command runs every test, and GitHub runs it on every pull request with
  the recorded and the newest package versions.
- Every past bug has a test, in `tests/hall_of_shame`.

# 0.1.0 (December 2026)

- The flowchart model, and tests that run the repository from end to end.
- The shared model for six operations (November 2026).
- The LeFort model, its figures and the abstract (April 2026).
