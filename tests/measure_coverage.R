# How much of the code in R/ do the quick tests run? Stops if less than 80%.
# The end-to-end tests run in sessions of their own, so they are not counted.
# From the repository root: Rscript tests/measure_coverage.R
lowest_allowed <- 80
quick_tests <- base::setdiff(
  base::list.files("tests", "^test_.*[.]R$", full.names = TRUE),
  "tests/test_end_to_end.R")
coverage <- covr::file_coverage(
  base::list.files("R", "[.]R$", full.names = TRUE), quick_tests)
base::print(coverage)
covered <- covr::percent_coverage(coverage)
if (covered < lowest_allowed) {
  base::print(covr::zero_coverage(coverage))
  base::stop("Only ", base::round(covered, 1), "% of the code is tested; ",
             lowest_allowed, "% is the least allowed.")
}
