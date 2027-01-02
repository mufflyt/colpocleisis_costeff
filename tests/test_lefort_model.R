# Unit tests for R/colpocleisis_selective_testing_model.R, one step at a time.
# Inputs are the model's published defaults or MADE UP; none is a finding.
# From the repository root:
#   Rscript -e 'testthat::test_file("tests/test_lefort_model.R")'
repository_root <- base::normalizePath(
  if (base::file.exists("run_example.R")) "." else ".."
)
base::source(base::file.path(
  repository_root, "R", "colpocleisis_selective_testing_model.R"))
run_quietly <- function(...) {
  run_colpocleisis_selective_testing_model(..., verbose = FALSE)
}

#' Strategies with MADE-UP costs and healthy years, in the order given
#' @noRd
made_up_strategies <- function(total_cost, qaly_gained) {
  tibble::tibble(
    strategy = base::letters[base::seq_along(total_cost)],
    total_cost = total_cost, qaly_gained = qaly_gained)
}

testthat::test_that("published defaults: the four totals have not moved", {
  strategies <- run_quietly()$strategy_table
  testthat::expect_equal(strategies$strategy, base::c(
    "no_testing", "selective_tvus", "selective_office_pipelle",
    "selective_concurrent_dnc"))
  testthat::expect_equal(strategies$total_cost, base::c(
    579600, 844356.6, 1859743.2, 2713488), tolerance = 1e-7)
})

testthat::test_that("verbose = FALSE is silent, and changes no answer", {
  testthat::expect_silent(quiet_run <- run_quietly())
  testthat::expect_message(
    loud_run <- run_colpocleisis_selective_testing_model(),
    "tvus_sensitivity = 0.941")
  testthat::expect_identical(quiet_run, loud_run)
})

testthat::test_that("the assumptions table lists every input in use", {
  used <- run_quietly(tvus_cost = 90)$assumptions
  every_input <- base::setdiff(
    base::names(base::formals(run_colpocleisis_selective_testing_model)),
    base::c("output_dir", "save_csv", "verbose"))
  testthat::expect_equal(used$parameter, every_input)
  testthat::expect_equal(used$value[used$parameter == "tvus_cost"], 90)
})

testthat::test_that("every input is checked, by its own name", {
  numeric_inputs <- run_quietly()$assumptions$parameter
  purrr::walk(numeric_inputs, function(input_name) {
    purrr::walk(
      base::list(-1, NA_real_, "0.5", base::c(0.1, 0.2)),
      function(wrong_value) testthat::expect_error(
        base::do.call(run_quietly, stats::setNames(
          base::list(wrong_value), input_name)),
        base::paste0("^", input_name, " must be one"))
    )
  })
  testthat::expect_error(run_quietly(save_csv = "yes"), "save_csv")
  testthat::expect_error(
    run_colpocleisis_selective_testing_model(verbose = NA), "verbose|missing")
})

testthat::test_that("rules that hold for any inputs (60 MADE-UP sets)", {
  withr::local_seed(20270102)
  purrr::walk(base::seq_len(60), function(set_number) {
    rates <- base::sort(stats::runif(2))
    strategies <- run_quietly(
      surgery_count = stats::runif(1, 1, 50000),
      high_risk_fraction = stats::runif(1),
      low_risk_prevalence = rates[1], high_risk_prevalence = rates[2],
      baseline_capture = stats::runif(1), tvus_sensitivity = stats::runif(1),
      pipelle_inadequate_rate = stats::runif(1),
      concurrent_dnc_effective_detection_credit = stats::runif(1),
      delayed_cancer_cost = stats::runif(1, 0, 1e5)
    )
    frontier <- strategies$frontier_table
    strategies <- strategies$strategy_table
    # nobody is lost, and testing never finds fewer cancers than no testing
    testthat::expect_equal(
      strategies$cancers_true_detected + strategies$cancers_true_missed,
      strategies$cancers_total)
    unaided <- strategies$cancers_true_detected[
      strategies$strategy == "no_testing"]
    testthat::expect_true(
      base::all(strategies$cancers_true_detected >= unaided - 1e-9))
    testthat::expect_equal(
      strategies$cost_testing + strategies$cost_followup +
        strategies$cost_delayed_cancer, strategies$total_cost)
    # along the frontier both cost and healthy years rise, at a rising price
    testthat::expect_false(base::any(base::duplicated(frontier$strategy)))
    testthat::expect_true(base::all(base::diff(frontier$total_cost) > 0))
    testthat::expect_true(base::all(base::diff(frontier$qaly_gained) > 0))
    testthat::expect_true(
      base::all(base::diff(frontier$sequential_icer[-1]) >= 0))
  })
})

testthat::test_that("twice the women, twice the cost", {
  testthat::expect_equal(
    run_quietly(surgery_count = 20000)$strategy_table$total_cost,
    2 * run_quietly(surgery_count = 10000)$strategy_table$total_cost)
})

testthat::test_that("ties: one row is kept, the better one", {
  tied <- keep_one_row_per_tie(made_up_strategies(
    base::c(10, 10, 20, 15), base::c(1, 2, 3, 3)))
  testthat::expect_equal(tied$strategy, base::c("b", "d"))
})

testthat::test_that("strong dominance: dearer and no better is dropped", {
  left <- remove_strongly_dominated_strategies(made_up_strategies(
    base::c(10, 20, 30), base::c(2, 1, 3)))
  testthat::expect_equal(left$strategy, base::c("a", "c"))
})

testthat::test_that("extended dominance: a poor step is dropped", {
  # b costs 50 per unit and c only 10 more per unit after it, so b goes
  left <- remove_extended_dominance(made_up_strategies(
    base::c(0, 50, 60), base::c(0, 1, 2)))
  testthat::expect_equal(left$strategy, base::c("a", "c"))
  testthat::expect_equal(left$sequential_icer, base::c(NA, 30))
})

testthat::test_that("a missing or repeated strategy stops the run", {
  rows <- made_up_strategies(base::c(1, 2), base::c(1, 2))
  testthat::expect_error(pick_strategy(rows, "z"), "exactly one row")
  testthat::expect_error(
    pick_strategy(dplyr::bind_rows(rows, rows), "a"), "exactly one row")
})

testthat::test_that("saving makes the folder and says where the files are", {
  save_folder <- base::file.path(withr::local_tempdir(), "new", "folder")
  testthat::expect_message(
    saved_run <- run_colpocleisis_selective_testing_model(
      save_csv = TRUE, output_dir = save_folder),
    "Saving strategy table to: .*new/folder")
  testthat::expect_true(base::file.exists(saved_run$strategy_csv_path))
  testthat::expect_true(base::file.exists(saved_run$frontier_csv_path))
  testthat::expect_true(base::is.na(run_quietly()$strategy_csv_path))
})

testthat::test_that("the old file in the main folder loads the same model", {
  loaded_here <- base::new.env()
  base::sys.source(
    base::file.path(repository_root, "colpocleisis_selective_testing_model.R"),
    loaded_here)
  testthat::expect_equal(
    loaded_here$run_colpocleisis_selective_testing_model(verbose = FALSE),
    run_quietly())
  # from another working folder, as generate_figures.R may be run
  withr::with_dir(withr::local_tempdir(), {
    elsewhere <- base::new.env()
    base::sys.source(base::file.path(
      repository_root, "colpocleisis_selective_testing_model.R"), elsewhere)
    testthat::expect_true(base::exists(
      "run_colpocleisis_selective_testing_model", elsewhere,
      inherits = FALSE))
  })
})
