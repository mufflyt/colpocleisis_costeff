# Tests for R/flowchart_screening_model.R. Every number here is MADE UP.
# Run from the repository root: testthat::test_file("tests/test_flowchart_screening_model.R")
model_path <- if (base::file.exists("R/flowchart_screening_model.R")) {
  "R/flowchart_screening_model.R"
} else {
  "../R/flowchart_screening_model.R"
}
base::source(model_path)

run_quietly <- function(inputs, cohort_size = 10000) {
  base::do.call(
    run_flowchart_screening_model,
    base::c(inputs, base::list(cohort_size = cohort_size, verbose = FALSE))
  )
}
illustration <- make_flowchart_screening_inputs("illustration", FALSE)
pick <- function(comparison, plan_name, scenario = "main_case",
                 operation_name = "sch_scp",
                 group_name = "postmenopausal") {
  dplyr::filter(
    comparison, .data$plan == plan_name,
    .data$completion_scenario == scenario,
    .data$operation == operation_name, .data$menopause_group == group_name
  )
}

testthat::test_that("blank inputs are refused, never guessed", {
  blank <- make_flowchart_screening_inputs("blank", FALSE)
  testthat::expect_true(base::anyNA(blank$menopause_groups))
  testthat::expect_error(run_quietly(blank), "blank")
})

testthat::test_that("every flowchart branch has exactly one row", {
  comparison <- run_quietly(illustration)$comparison
  testthat::expect_equal(base::nrow(comparison), 6 * 2 * 4 * 3)
  testthat::expect_equal(
    base::nrow(dplyr::distinct(
      comparison, .data$operation, .data$menopause_group,
      .data$plan, .data$completion_scenario
    )), 6 * 2 * 4 * 3
  )
  testthat::expect_setequal(
    comparison$plan,
    c("no_testing", "ultrasound_first", "biopsy_all",
      "ultrasound_and_biopsy_all")
  )
})

testthat::test_that("no testing finds nothing before surgery and costs no test", {
  no_testing <- pick(run_quietly(illustration)$comparison, "no_testing")
  testthat::expect_equal(no_testing$diagnoses_before_surgery, 0)
  testthat::expect_equal(no_testing$testing_payments, 0)
  testthat::expect_equal(no_testing$extra_payments, 0)
})

testthat::test_that("hand calculation: biopsy for every woman", {
  # 10,000 women, 1% EIN, biopsy finds 80%, 25% inadequate, D&C finds 90%
  row <- pick(run_quietly(illustration)$comparison, "biopsy_all")
  testthat::expect_equal(row$inadequate_biopsies, 2500)
  testthat::expect_equal(row$hysteroscopies, 2500)
  testthat::expect_equal(row$ein_before_surgery, 100 * (.75 * .8 + .25 * .9))
  testthat::expect_equal(row$testing_payments, 10000 * 200 + 2500 * 2000)
})

testthat::test_that("hand calculation: ultrasound first", {
  # Ultrasound flags 70% of EIN, 80% of cancer, 30% of healthy women
  row <- pick(run_quietly(illustration)$comparison, "ultrasound_first")
  biopsied <- 100 * .7 + 50 * .8 + 9850 * .3
  testthat::expect_equal(row$office_biopsies, biopsied)
  testthat::expect_equal(row$hysteroscopies, biopsied * .25)
  testthat::expect_equal(
    row$ein_before_surgery, 100 * .7 * (.75 * .8 + .25 * .9)
  )
})

testthat::test_that("women are conserved: before + after + not found = cases", {
  comparison <- run_quietly(illustration)$comparison
  testthat::expect_equal(
    comparison$diagnoses_before_surgery + comparison$diagnoses_after_surgery +
      comparison$not_found,
    comparison$women_with_ein + comparison$women_with_cancer
  )
})

testthat::test_that("completion surgery scenarios: no one, main case, everyone", {
  comparison <- run_quietly(illustration)$comparison
  counts <- base::vapply(
    c("no_one", "main_case", "everyone"),
    function(s) pick(comparison, "no_testing", s)$completion_after_ein,
    base::numeric(1)
  )
  # All 100 EIN seen on pathology after supracervical hysterectomy; main 60%
  testthat::expect_equal(base::unname(counts), c(0, 60, 100))
})

testthat::test_that("no completion surgery after EIN if nothing was left behind", {
  comparison <- run_quietly(illustration)$comparison
  removed <- dplyr::filter(comparison, .data$operation == "tlh_scp")
  testthat::expect_true(base::all(removed$completion_after_ein == 0))
})

testthat::test_that("plan 4 as drawn finds no more than plan 3 and costs more", {
  comparison <- run_quietly(illustration)$comparison
  both <- pick(comparison, "ultrasound_and_biopsy_all")
  biopsy <- pick(comparison, "biopsy_all")
  testthat::expect_equal(
    both$diagnoses_before_surgery, biopsy$diagnoses_before_surgery
  )
  testthat::expect_equal(
    both$total_payments - biopsy$total_payments, 10000 * 150
  )
})

testthat::test_that("a rule for disagreeing tests lets plan 4 find more", {
  changed <- illustration
  changed$test_performance$disagreement_hysteroscopy_share <- 1
  comparison <- run_quietly(changed)$comparison
  testthat::expect_gt(
    pick(comparison, "ultrasound_and_biopsy_all")$diagnoses_before_surgery,
    pick(comparison, "biopsy_all")$diagnoses_before_surgery
  )
})

testthat::test_that("menopause groups are reported apart and do not mix", {
  changed <- illustration
  changed$menopause_groups$prevalence_ein[
    changed$menopause_groups$menopause_group == "perimenopausal"
  ] <- 0.02
  before <- pick(run_quietly(illustration)$comparison, "biopsy_all")
  after <- pick(run_quietly(changed)$comparison, "biopsy_all")
  testthat::expect_equal(before, after)
})

testthat::test_that("break-even share really makes extra payments zero", {
  # Cheap tests, so that a break-even share between 0 and 1 exists
  cheap <- illustration
  cheap$unit_costs <- dplyr::mutate(
    cheap$unit_costs, dplyr::across(dplyr::everything(), ~ .x / 8)
  )
  bundle <- run_quietly(cheap)
  target <- dplyr::filter(
    bundle$break_even, !base::is.na(.data$break_even_completion_share)
  )
  testthat::expect_gt(base::nrow(target), 0)
  for (i in base::seq_len(base::min(base::nrow(target), 6))) {
    changed <- cheap
    changed$operations$completion_share_ein[
      changed$operations$operation == target$operation[i]
    ] <- target$break_even_completion_share[i]
    row <- pick(
      run_quietly(changed)$comparison, target$plan[i], "main_case",
      target$operation[i], target$menopause_group[i]
    )
    testthat::expect_equal(row$extra_payments, 0, tolerance = 1e-6)
  }
})

testthat::test_that("break-even price really makes extra payments zero", {
  target <- dplyr::filter(
    run_quietly(illustration)$break_even,
    .data$operation == "sch_scp", .data$plan == "biopsy_all",
    .data$menopause_group == "postmenopausal"
  )
  changed <- illustration
  changed$operations$completion_after_ein_cost[
    changed$operations$operation == "sch_scp"
  ] <- target$break_even_completion_price
  row <- pick(run_quietly(changed)$comparison, "biopsy_all")
  testthat::expect_equal(row$extra_payments, 0, tolerance = 1e-6)
})

testthat::test_that("bad inputs fail loudly", {
  too_high <- illustration
  too_high$test_performance$biopsy_inadequate_rate <- 1.2
  testthat::expect_error(run_quietly(too_high), "between 0 and 1")
  negative <- illustration
  negative$unit_costs$ultrasound_cost <- -1
  testthat::expect_error(run_quietly(negative), "0 or more")
  twice <- illustration
  twice$operations <- dplyr::bind_rows(twice$operations, twice$operations[1, ])
  testthat::expect_error(run_quietly(twice), "once")
  missing_column <- illustration
  missing_column$unit_costs$ultrasound_cost <- NULL
  testthat::expect_error(run_quietly(missing_column), "ultrasound_cost")
})
