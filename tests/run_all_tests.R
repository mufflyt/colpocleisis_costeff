# Runs every test file, each in its own new R session, and says in one line
# each what passed. Stops with an error if any failed. From the repository root:
#   Rscript tests/run_all_tests.R            every test, about a minute
#   Rscript tests/run_all_tests.R smoke      the smoke test alone, seconds
#
# The smoke test runs first and alone; if it fails, nothing slower starts. The
# rest run side by side. A new file called tests/test_<something>.R is found by
# itself, whether it uses testthat or is a plain script that stops on an error.
if (!base::file.exists("DESCRIPTION") || !base::dir.exists("tests")) {
  base::stop("Run this from the repository root.")
}
smoke_file <- "tests/test_smoke.R"
only_smoke <- "smoke" %in% base::commandArgs(trailingOnly = TRUE)

#' Run one test file in a new R session
#' @noRd
run_one_file <- function(test_file) {
  uses_testthat <- base::any(base::grepl(
    "testthat::test_that", base::readLines(test_file, warn = FALSE),
    fixed = TRUE))
  run_line <- base::sprintf(
    if (uses_testthat) {
      "testthat::test_file('%s', reporter = 'check', stop_on_failure = TRUE)"
    } else {
      "base::source('%s')"
    }, test_file)
  started_at <- base::Sys.time()
  console_lines <- base::suppressWarnings(base::system2(
    base::file.path(base::R.home("bin"), "Rscript"),
    base::c("-e", base::shQuote(run_line)), stdout = TRUE, stderr = TRUE))
  passed <- base::is.null(base::attr(console_lines, "status"))
  seconds <- base::as.numeric(
    base::difftime(base::Sys.time(), started_at, units = "secs"))
  counts <- utils::tail(
    base::grep("FAIL [0-9]+", console_lines, value = TRUE), 1)
  base::message(base::sprintf(
    "%s  %s (%.0f seconds)%s", if (passed) "PASSED" else "FAILED",
    test_file, seconds,
    if (base::length(counts) == 1) base::paste0("  ", counts) else ""))
  if (!passed) {
    base::message(base::paste0("    ", console_lines, collapse = "\n"))
  }
  passed
}

if (!run_one_file(smoke_file)) {
  base::stop("The smoke test failed, so the other tests were not started.")
}
if (!only_smoke) {
  test_files <- base::setdiff(
    base::list.files("tests", "^test_.*[.]R$", full.names = TRUE), smoke_file)
  cores <- if (.Platform$OS.type == "windows") {
    1L
  } else {
    base::max(1L, base::min(4L, parallel::detectCores(), na.rm = TRUE))
  }
  passed <- base::unlist(parallel::mclapply(
    test_files, run_one_file, mc.cores = cores, mc.preschedule = FALSE))
  if (base::length(passed) != base::length(test_files) ||
        !base::all(passed)) {
    base::stop("Some tests failed: see FAILED above.")
  }
  base::message("All ", base::length(test_files) + 1, " test files passed.")
}
