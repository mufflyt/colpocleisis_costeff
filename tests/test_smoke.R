# Smoke test: 100 women through each model, in a few seconds. It runs first, and
# if it fails nothing slower is started. Every number is MADE UP or a default.
# From the repository root:
#   Rscript -e 'testthat::test_file("tests/test_smoke.R")'
repository_root <- base::normalizePath(
  if (base::file.exists("run_example.R")) "." else ".."
)
purrr::walk(
  base::c("colpocleisis_selective_testing_model.R",
          "shared_preop_screening_model.R", "flowchart_screening_model.R"),
  function(model_file) base::source(
    base::file.path(repository_root, "R", model_file))
)

testthat::test_that("LeFort model: 100 women, one row per strategy", {
  strategies <- run_colpocleisis_selective_testing_model(
    surgery_count = 100, verbose = FALSE)$strategy_table
  testthat::expect_equal(base::nrow(strategies), 4)
  testthat::expect_false(base::any(base::duplicated(strategies$strategy)))
  testthat::expect_false(base::anyNA(strategies$total_cost))
  testthat::expect_equal(
    strategies$cancers_true_detected + strategies$cancers_true_missed,
    strategies$cancers_total)
})

testthat::test_that("shared model: 100 women, one row per operation and plan", {
  made_up <- make_shared_preop_screening_inputs(verbose = FALSE)
  made_up$prevalence <- base::c(ein = 0.02, cancer = 0.01)
  made_up$procedures[base::is.na(made_up$procedures)] <- 0.5
  made_up$screening[base::is.na(made_up$screening)] <- 0.5
  compared <- run_shared_preop_screening_model(
    made_up$procedures, made_up$screening, made_up$prevalence,
    surgery_count = 100, verbose = FALSE)
  testthat::expect_equal(base::nrow(compared), 18)
  testthat::expect_false(base::any(base::duplicated(
    compared[base::c("procedure", "strategy")])))
  testthat::expect_equal(
    compared$expected_pre_detections + compared$expected_post_detections +
      compared$expected_undetected, base::rep(3, 18))
})

testthat::test_that("flowchart model: 100 women, one row per branch", {
  compared <- base::do.call(run_flowchart_screening_model, base::c(
    make_flowchart_screening_inputs("illustration", FALSE),
    base::list(cohort_size = 100, verbose = FALSE)))$comparison
  testthat::expect_equal(base::nrow(compared), 144)
  testthat::expect_false(base::any(base::duplicated(compared[base::c(
    "operation", "menopause_group", "plan", "completion_scenario")])))
  testthat::expect_false(base::anyNA(compared$total_payments))
})
