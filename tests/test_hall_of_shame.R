# Every bug this repository has had, run again from the inputs that showed it.
# The inputs are in tests/hall_of_shame, in files named after the failure, and
# are MADE UP or the LeFort model's defaults; none is a finding.
# From the repository root:
#   Rscript -e 'testthat::test_file("tests/test_hall_of_shame.R")'
repository_root <- base::normalizePath(
  if (base::file.exists("run_example.R")) "." else ".."
)
base::source(base::file.path(
  repository_root, "R", "colpocleisis_selective_testing_model.R"))

#' Run the LeFort model on the inputs saved with one bug
#' @noRd
run_shameful_inputs <- function(bug_name) {
  saved_inputs <- utils::read.csv(base::file.path(
    repository_root, "tests", "hall_of_shame",
    base::paste0(bug_name, ".csv")))
  base::do.call(run_colpocleisis_selective_testing_model, base::c(
    base::as.list(stats::setNames(saved_inputs$value, saved_inputs$parameter)),
    base::list(verbose = FALSE)))
}

testthat::test_that("the Pipelle follow-up cost counts every woman", {
  rerun <- run_shameful_inputs("pipelle_followup_cost_left_out_known_cancers")
  pipelle <- dplyr::filter(
    rerun$strategy_table, .data$strategy == "selective_office_pipelle")
  # 3,000 women tested, every sample inadequate, each followed up for $1,000
  testthat::expect_equal(pipelle$cost_followup, 3000 * 1000)
})

testthat::test_that("the frontier's flag is true or false, not a list", {
  rerun <- run_shameful_inputs("frontier_flag_was_a_list_not_true_or_false")
  testthat::expect_type(
    rerun$frontier_table$frontier_path_cost_effective, "logical")
  testthat::expect_gt(base::nrow(rerun$frontier_table), 2)
})

testthat::test_that("the frontier table drops columns from before", {
  rerun <- run_shameful_inputs("frontier_table_kept_columns_from_before")
  testthat::expect_false(base::any(
    base::c("icer_vs_none", "net_monetary_benefit", "cost_effective_vs_none",
            "incremental_cost_vs_none", "incremental_qaly_vs_none") %in%
      base::names(rerun$frontier_table)))
})

testthat::test_that("a willingness to pay of zero is refused", {
  testthat::expect_error(
    run_shameful_inputs("zero_threshold_was_accepted"), "willingness_to_pay")
})

testthat::test_that("a higher-risk rate below the lower-risk rate is refused", {
  testthat::expect_error(
    run_shameful_inputs("higher_risk_rate_below_lower_risk_rate"),
    "must be >=")
})

testthat::test_that("$100,000 is printed in full", {
  rerun <- run_shameful_inputs("threshold_printed_as_1e05")
  testthat::expect_match(
    rerun$summary_sentence, "$100,000 per QALY", fixed = TRUE)
  testthat::expect_match(rerun$summary_sentence, "100,000 women")
  testthat::expect_no_match(rerun$summary_sentence, "e+0", fixed = TRUE)
})

testthat::test_that("every saved bug has a test and a line in its README", {
  saved_bugs <- base::sub("[.]csv$", "", base::list.files(base::file.path(
    repository_root, "tests", "hall_of_shame"), "[.]csv$"))
  this_file <- base::readLines(base::file.path(
    repository_root, "tests", "test_hall_of_shame.R"))
  bug_list <- base::readLines(base::file.path(
    repository_root, "tests", "hall_of_shame", "README.md"))
  testthat::expect_gte(base::length(saved_bugs), 6)
  purrr::walk(saved_bugs, function(bug_name) {
    testthat::expect_true(
      base::any(base::grepl(bug_name, this_file, fixed = TRUE)),
      info = bug_name)
    testthat::expect_true(
      base::any(base::grepl(bug_name, bug_list, fixed = TRUE)),
      info = bug_name)
  })
})
