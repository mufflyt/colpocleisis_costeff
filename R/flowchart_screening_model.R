#' Cost of checking the uterine lining before prolapse surgery
#'
#' Follows the three study flowcharts (version 2, December 30, 2026). For each
#' type of prolapse operation, and for postmenopausal and perimenopausal women
#' apart, it compares four testing plans: no routine testing, ultrasound first,
#' office biopsy for every woman, and ultrasound plus biopsy for every woman.
#' An inadequate office biopsy goes on to hysteroscopy with D&C. Endometrial
#' intraepithelial neoplasia (EIN) found after surgery goes to gynecologic
#' oncology and then to completion surgery, tested three ways: no one, the main
#' case, and everyone. Quality-of-life effects are left out on purpose.
#'
#' The function refuses to run while any input is blank. It is a research tool
#' and not a care recommendation.
#'
#' @param operations Data frame, one row per operation. Columns:
#'   \code{operation} (name); \code{organ_left} ("cervix", "uterus" or
#'   "nothing"); \code{ein_found_after_share} and
#'   \code{cancer_found_after_share} (share of disease missed before surgery
#'   that is found afterward, 0 to 1); \code{completion_share_ein} (main case:
#'   share having completion surgery once EIN is found afterward);
#'   \code{second_operation_share_cancer}; and dollar costs per woman
#'   \code{evaluation_after_cost}, \code{oncology_visit_cost},
#'   \code{completion_after_ein_cost}, \code{cancer_after_cost},
#'   \code{changed_plan_ein_cost}, \code{changed_plan_cancer_cost}.
#' @param menopause_groups Data frame, one row per group. Columns:
#'   \code{menopause_group}, \code{prevalence_ein}, \code{prevalence_cancer}.
#' @param test_performance One-row data frame of shares from 0 to 1:
#'   sensitivity for EIN and cancer and specificity of ultrasound, of an
#'   adequate office biopsy, and of hysteroscopy with D&C;
#'   \code{biopsy_inadequate_rate}; \code{inadequate_hysteroscopy_share}
#'   (share of inadequate biopsies that go on to hysteroscopy); and
#'   \code{disagreement_hysteroscopy_share} (plan 4 only: share of women with
#'   an abnormal ultrasound but a benign biopsy who go on to hysteroscopy; the
#'   flowchart draws no such step, which is 0).
#' @param unit_costs One-row data frame of dollars: \code{ultrasound_cost},
#'   \code{office_biopsy_cost}, \code{hysteroscopy_dc_cost},
#'   \code{false_alarm_cost}.
#' @param cohort_size Number of women per operation and group. Default 10000.
#' @param verbose TRUE prints inputs, each step and a summary to the console.
#'
#' @return A list of two tibbles. \code{comparison} has one row per operation,
#'   group, plan and completion surgery scenario. \code{break_even} gives the
#'   completion surgery share, and price, at which testing pays for itself; NA
#'   means that no share from 0 to 1 (or no price of 0 or more) does.
#'
#' @importFrom assertthat assert_that
#' @importFrom dplyr across all_of case_when filter group_by if_else left_join
#'   mutate select summarise transmute ungroup
#' @importFrom tidyr crossing pivot_wider
#' @importFrom tibble tibble tribble
#' @importFrom rlang .data
#' @export
#'
#' @examples
#' # All numbers in "illustration" are MADE UP to show how the function runs.
#'
#' # Example 1: main case, supracervical hysterectomy, postmenopausal women
#' made_up <- make_flowchart_screening_inputs("illustration", verbose = FALSE)
#' main_run <- run_flowchart_screening_model(
#'   operations = made_up$operations,
#'   menopause_groups = made_up$menopause_groups,
#'   test_performance = made_up$test_performance,
#'   unit_costs = made_up$unit_costs,
#'   cohort_size = 10000,
#'   verbose = TRUE
#' )
#' main_run$comparison |>
#'   dplyr::filter(
#'     operation == "sch_scp", menopause_group == "postmenopausal",
#'     completion_scenario == "main_case"
#'   ) |>
#'   dplyr::select(plan, extra_diagnoses, second_operations_avoided)
#' # plan                      extra_diagnoses second_operations_avoided
#' # biopsy_all                          128.                      72.3
#' # no_testing                            0                        0
#' # ultrasound_and_biopsy_all           128.                      72.3
#' # ultrasound_first                     94.2                     52.9
#'
#' # Example 2: 1,000 women having hysteropexy, printed quietly
#' small_run <- run_flowchart_screening_model(
#'   operations = dplyr::filter(
#'     made_up$operations, organ_left == "uterus"
#'   ),
#'   menopause_groups = made_up$menopause_groups,
#'   test_performance = made_up$test_performance,
#'   unit_costs = made_up$unit_costs,
#'   cohort_size = 1000,
#'   verbose = FALSE
#' )
#' nrow(small_run$comparison)
#' # [1] 72
#'
#' # Example 3: plan 4 when disagreeing tests lead to hysteroscopy
#' disagreement <- dplyr::mutate(
#'   made_up$test_performance, disagreement_hysteroscopy_share = 1
#' )
#' disagreement_run <- run_flowchart_screening_model(
#'   operations = made_up$operations,
#'   menopause_groups = made_up$menopause_groups,
#'   test_performance = disagreement,
#'   unit_costs = made_up$unit_costs,
#'   cohort_size = 10000,
#'   verbose = FALSE
#' )
#' disagreement_run$comparison |>
#'   dplyr::filter(
#'     operation == "sch_scp", menopause_group == "postmenopausal",
#'     completion_scenario == "main_case", grepl("biopsy_all", plan)
#'   ) |>
#'   dplyr::select(plan, extra_diagnoses)
#' # plan                      extra_diagnoses
#' # biopsy_all                          128.
#' # ultrasound_and_biopsy_all           140.
run_flowchart_screening_model <- function(operations,
                                          menopause_groups,
                                          test_performance,
                                          unit_costs,
                                          cohort_size = 10000,
                                          verbose = TRUE) {
  assertthat::assert_that(base::is.logical(verbose), base::length(verbose) == 1)
  check_flowchart_inputs(
    operations, menopause_groups, test_performance, unit_costs, cohort_size
  )
  log_step(verbose, "Inputs checked: ", base::nrow(operations),
           " operations, ", base::nrow(menopause_groups),
           " menopause groups, ", cohort_size, " women in each.")
  log_table(verbose, "Input: operations", operations)
  log_table(verbose, "Input: menopause groups", menopause_groups)
  log_table(verbose, "Input: test performance", test_performance)
  log_table(verbose, "Input: unit costs", unit_costs)

  before_surgery <- count_before_surgery(
    menopause_groups, test_performance, unit_costs, cohort_size
  )
  log_step(verbose, "Figure 1 done: testing counted for ",
           base::nrow(before_surgery), " group and plan combinations.")

  after_surgery <- count_after_surgery(before_surgery, operations)
  log_step(verbose, "Figure 2 done: ", base::nrow(after_surgery),
           " rows after adding operations and completion surgery scenarios.")

  comparison <- compare_with_no_testing(after_surgery)
  break_even <- find_break_even(comparison, operations)
  log_step(verbose, "Figure 3 done: payments, diagnoses, second operations ",
           "and break-even points added up.")
  log_table(verbose, "Output: comparison (first rows)",
            utils::head(comparison, 6))
  log_table(verbose, "Output: break-even (first rows)",
            utils::head(break_even, 6))
  log_step(verbose, "No file was written.")
  base::list(comparison = comparison, break_even = break_even)
}

#' Input tables for the flowchart screening model
#'
#' "blank" leaves every clinical number and cost as NA, so that the model
#' cannot run on a guess. "illustration" fills them with made-up numbers for
#' tests and examples; never report results from it.
#'
#' @param fill "blank" (default) or "illustration".
#' @param verbose TRUE prints what was made to the console.
#' @return A list of four data frames, named as the arguments of
#'   \code{run_flowchart_screening_model()}.
#' @importFrom assertthat assert_that
#' @importFrom dplyr across mutate
#' @importFrom tibble tibble tribble
#' @export
#' @examples
#' # Example 1: blank tables to fill in
#' blank <- make_flowchart_screening_inputs(fill = "blank", verbose = FALSE)
#' blank$menopause_groups
#' # menopause_group prevalence_ein prevalence_cancer
#' # postmenopausal              NA                NA
#' # perimenopausal              NA                NA
#'
#' # Example 2: made-up numbers
#' made_up <- make_flowchart_screening_inputs(
#'   fill = "illustration", verbose = FALSE
#' )
#' made_up$unit_costs$office_biopsy_cost
#' # [1] 200
#'
#' # Example 3: the six operations, with a console message
#' made_up <- make_flowchart_screening_inputs(
#'   fill = "illustration", verbose = TRUE
#' )
#' # [flowchart model] Made illustration inputs (MADE-UP numbers).
#' made_up$operations$operation
#' # [1] "sch_scp" "sacral_hysteropexy" "usls_hysteropexy"
#' # [4] "ssls_hysteropexy" "tlh_scp" "tvh_usls"
make_flowchart_screening_inputs <- function(fill = "blank", verbose = TRUE) {
  assertthat::assert_that(
    base::is.character(fill), base::length(fill) == 1,
    fill %in% base::c("blank", "illustration"),
    msg = "fill must be \"blank\" or \"illustration\"."
  )
  operations <- tibble::tribble(
    ~operation, ~organ_left, ~ein_found_after_share, ~completion_share_ein,
    "sch_scp", "cervix", 1, 0.6,
    "sacral_hysteropexy", "uterus", 0.1, 0.8,
    "usls_hysteropexy", "uterus", 0.1, 0.8,
    "ssls_hysteropexy", "uterus", 0.1, 0.8,
    "tlh_scp", "nothing", 1, 0,
    "tvh_usls", "nothing", 1, 0
  ) |>
    dplyr::mutate(
      cancer_found_after_share = .data$ein_found_after_share,
      second_operation_share_cancer = 0.5,
      evaluation_after_cost = dplyr::if_else(
        .data$organ_left == "uterus", 400, 0
      ),
      oncology_visit_cost = 300, completion_after_ein_cost = 9000,
      cancer_after_cost = 15000, changed_plan_ein_cost = 1000,
      changed_plan_cancer_cost = 5000
    )
  menopause_groups <- tibble::tibble(
    menopause_group = base::c("postmenopausal", "perimenopausal"),
    prevalence_ein = base::c(0.01, 0.002),
    prevalence_cancer = base::c(0.005, 0.0005)
  )
  test_performance <- tibble::tibble(
    ultrasound_sensitivity_ein = 0.7, ultrasound_sensitivity_cancer = 0.8,
    ultrasound_specificity = 0.7, biopsy_sensitivity_ein = 0.8,
    biopsy_sensitivity_cancer = 0.9, biopsy_specificity = 0.98,
    hysteroscopy_sensitivity_ein = 0.9, hysteroscopy_sensitivity_cancer = 0.95,
    hysteroscopy_specificity = 0.99, biopsy_inadequate_rate = 0.25,
    inadequate_hysteroscopy_share = 1, disagreement_hysteroscopy_share = 0
  )
  unit_costs <- tibble::tibble(
    ultrasound_cost = 150, office_biopsy_cost = 200,
    hysteroscopy_dc_cost = 2000, false_alarm_cost = 500
  )
  input_tables <- base::list(
    operations = operations, menopause_groups = menopause_groups,
    test_performance = test_performance, unit_costs = unit_costs
  )
  if (fill == "blank") {
    input_tables <- base::lapply(input_tables, function(input_table) {
      dplyr::mutate(input_table, dplyr::across(
        dplyr::where(base::is.numeric), ~ NA_real_
      ))
    })
  }
  log_step(verbose, "Made ", fill, " inputs",
           if (fill == "illustration") " (MADE-UP numbers)." else ".")
  input_tables
}

#' @noRd
log_step <- function(verbose, ...) {
  if (base::isTRUE(verbose)) base::message("[flowchart model] ", ...)
  base::invisible(NULL)
}

#' @noRd
log_table <- function(verbose, heading, table_to_show) {
  if (base::isTRUE(verbose)) {
    base::message("[flowchart model] ", heading)
    base::message(base::paste(
      utils::capture.output(base::print(base::as.data.frame(table_to_show))),
      collapse = "\n"
    ))
  }
  base::invisible(NULL)
}

#' @noRd
flowchart_columns <- function() {
  base::list(
    operation_shares = base::c(
      "ein_found_after_share", "cancer_found_after_share",
      "completion_share_ein", "second_operation_share_cancer"
    ),
    operation_costs = base::c(
      "evaluation_after_cost", "oncology_visit_cost",
      "completion_after_ein_cost", "cancer_after_cost",
      "changed_plan_ein_cost", "changed_plan_cancer_cost"
    ),
    group_shares = base::c("prevalence_ein", "prevalence_cancer"),
    test_shares = base::c(
      "ultrasound_sensitivity_ein", "ultrasound_sensitivity_cancer",
      "ultrasound_specificity", "biopsy_sensitivity_ein",
      "biopsy_sensitivity_cancer", "biopsy_specificity",
      "hysteroscopy_sensitivity_ein", "hysteroscopy_sensitivity_cancer",
      "hysteroscopy_specificity", "biopsy_inadequate_rate",
      "inadequate_hysteroscopy_share", "disagreement_hysteroscopy_share"
    ),
    unit_costs = base::c(
      "ultrasound_cost", "office_biopsy_cost", "hysteroscopy_dc_cost",
      "false_alarm_cost"
    )
  )
}

#' @noRd
check_one_table <- function(input_table, table_name, text_columns,
                            share_columns, cost_columns) {
  needed <- base::c(text_columns, share_columns, cost_columns)
  assertthat::assert_that(
    base::is.data.frame(input_table), base::nrow(input_table) > 0,
    msg = base::paste0(table_name, " must be a data frame with rows.")
  )
  absent <- base::setdiff(needed, base::names(input_table))
  assertthat::assert_that(
    base::length(absent) == 0,
    msg = base::paste0(table_name, " lacks: ",
                       base::paste(absent, collapse = ", "))
  )
  assertthat::assert_that(
    !base::anyNA(input_table[needed]),
    msg = base::paste0(table_name, " still has blank values. Fill every one ",
                       "from a source before running.")
  )
  share_values <- base::unlist(input_table[share_columns])
  assertthat::assert_that(
    base::length(share_columns) == 0 ||
      (base::is.numeric(share_values) &&
         base::all(share_values >= 0 & share_values <= 1)),
    msg = base::paste0(table_name, ": shares must be between 0 and 1.")
  )
  cost_values <- base::unlist(input_table[cost_columns])
  assertthat::assert_that(
    base::length(cost_columns) == 0 ||
      (base::is.numeric(cost_values) &&
         base::all(base::is.finite(cost_values) & cost_values >= 0)),
    msg = base::paste0(table_name, ": costs must be 0 or more.")
  )
}

#' @noRd
check_flowchart_inputs <- function(operations, menopause_groups,
                                   test_performance, unit_costs, cohort_size) {
  columns <- flowchart_columns()
  check_one_table(operations, "operations", base::c("operation", "organ_left"),
                  columns$operation_shares, columns$operation_costs)
  check_one_table(menopause_groups, "menopause_groups", "menopause_group",
                  columns$group_shares, base::character(0))
  check_one_table(test_performance, "test_performance", base::character(0),
                  columns$test_shares, base::character(0))
  check_one_table(unit_costs, "unit_costs", base::character(0),
                  base::character(0), columns$unit_costs)
  assertthat::assert_that(
    !base::anyDuplicated(operations$operation),
    !base::anyDuplicated(menopause_groups$menopause_group),
    base::nrow(test_performance) == 1, base::nrow(unit_costs) == 1,
    msg = "Each operation, menopause group and test table may appear once."
  )
  assertthat::assert_that(
    base::all(operations$organ_left %in%
                base::c("cervix", "uterus", "nothing")),
    msg = "organ_left must be \"cervix\", \"uterus\" or \"nothing\"."
  )
  assertthat::assert_that(
    base::all(menopause_groups$prevalence_ein +
                menopause_groups$prevalence_cancer <= 1),
    msg = "EIN and cancer prevalence add up to more than 1."
  )
  assertthat::assert_that(
    base::is.numeric(cohort_size), base::length(cohort_size) == 1,
    base::is.finite(cohort_size), cohort_size > 0,
    msg = "cohort_size must be one number above 0."
  )
}

#' Figure 1: follow women through each testing plan
#' @noRd
count_before_surgery <- function(menopause_groups, test_performance,
                                 unit_costs, cohort_size) {
  tests <- base::as.list(test_performance)
  chance_of_abnormal <- tibble::tribble(
    ~disease, ~ultrasound_abnormal, ~biopsy_abnormal, ~hysteroscopy_abnormal,
    "ein", tests$ultrasound_sensitivity_ein, tests$biopsy_sensitivity_ein,
    tests$hysteroscopy_sensitivity_ein,
    "cancer", tests$ultrasound_sensitivity_cancer,
    tests$biopsy_sensitivity_cancer, tests$hysteroscopy_sensitivity_cancer,
    "none", 1 - tests$ultrasound_specificity, 1 - tests$biopsy_specificity,
    1 - tests$hysteroscopy_specificity
  )
  plan_rules <- tibble::tribble(
    ~plan, ~ultrasound_share, ~biopsy_everyone, ~biopsy_if_abnormal,
    "no_testing", 0, 0, 0,
    "ultrasound_first", 1, 0, 1,
    "biopsy_all", 0, 1, 0,
    "ultrasound_and_biopsy_all", 1, 1, 0
  )
  tidyr::crossing(menopause_groups, chance_of_abnormal, plan_rules) |>
    dplyr::mutate(
      women = cohort_size * dplyr::case_when(
        .data$disease == "ein" ~ .data$prevalence_ein,
        .data$disease == "cancer" ~ .data$prevalence_cancer,
        TRUE ~ 1 - .data$prevalence_ein - .data$prevalence_cancer
      ),
      ultrasounds = .data$women * .data$ultrasound_share,
      office_biopsies = .data$women *
        (.data$biopsy_everyone +
           .data$biopsy_if_abnormal * .data$ultrasound_abnormal),
      inadequate_biopsies = .data$office_biopsies *
        tests$biopsy_inadequate_rate,
      adequate_biopsies = .data$office_biopsies - .data$inadequate_biopsies,
      # Plan 4 only: abnormal ultrasound but benign biopsy
      disagreements_followed = dplyr::if_else(
        .data$plan == "ultrasound_and_biopsy_all",
        .data$adequate_biopsies * (1 - .data$biopsy_abnormal) *
          .data$ultrasound_abnormal * tests$disagreement_hysteroscopy_share, 0
      ),
      hysteroscopies = .data$inadequate_biopsies *
        tests$inadequate_hysteroscopy_share + .data$disagreements_followed,
      positive_before = .data$adequate_biopsies * .data$biopsy_abnormal +
        .data$hysteroscopies * .data$hysteroscopy_abnormal
    ) |>
    dplyr::group_by(.data$menopause_group, .data$plan) |>
    dplyr::summarise(
      women_with_ein = base::sum(.data$women[.data$disease == "ein"]),
      women_with_cancer = base::sum(.data$women[.data$disease == "cancer"]),
      dplyr::across(
        dplyr::all_of(base::c("ultrasounds", "office_biopsies",
                              "inadequate_biopsies", "hysteroscopies")),
        base::sum
      ),
      ein_before_surgery =
        base::sum(.data$positive_before[.data$disease == "ein"]),
      cancer_before_surgery =
        base::sum(.data$positive_before[.data$disease == "cancer"]),
      false_alarms =
        base::sum(.data$positive_before[.data$disease == "none"]),
      .groups = "drop"
    ) |>
    dplyr::mutate(
      testing_payments = .data$ultrasounds * unit_costs$ultrasound_cost +
        .data$office_biopsies * unit_costs$office_biopsy_cost +
        .data$hysteroscopies * unit_costs$hysteroscopy_dc_cost,
      false_alarm_payments = .data$false_alarms * unit_costs$false_alarm_cost
    )
}

#' Figure 2: what is found after surgery, and completion surgery
#' @noRd
count_after_surgery <- function(before_surgery, operations) {
  completion_scenarios <- tibble::tibble(
    completion_scenario = base::c("no_one", "main_case", "everyone")
  )
  tidyr::crossing(operations, before_surgery, completion_scenarios) |>
    dplyr::mutate(
      ein_after_surgery = (.data$women_with_ein - .data$ein_before_surgery) *
        .data$ein_found_after_share,
      cancer_after_surgery =
        (.data$women_with_cancer - .data$cancer_before_surgery) *
        .data$cancer_found_after_share,
      completion_share_used = dplyr::case_when(
        .data$organ_left == "nothing" ~ 0,
        .data$completion_scenario == "no_one" ~ 0,
        .data$completion_scenario == "everyone" ~ 1,
        TRUE ~ .data$completion_share_ein
      ),
      completion_after_ein = .data$ein_after_surgery *
        .data$completion_share_used,
      second_operations = .data$completion_after_ein +
        .data$cancer_after_surgery * .data$second_operation_share_cancer,
      diagnoses_before_surgery = .data$ein_before_surgery +
        .data$cancer_before_surgery,
      diagnoses_after_surgery = .data$ein_after_surgery +
        .data$cancer_after_surgery,
      not_found = .data$women_with_ein + .data$women_with_cancer -
        .data$diagnoses_before_surgery - .data$diagnoses_after_surgery,
      changed_plan_payments =
        .data$ein_before_surgery * .data$changed_plan_ein_cost +
        .data$cancer_before_surgery * .data$changed_plan_cancer_cost,
      completion_payments = .data$completion_after_ein *
        .data$completion_after_ein_cost,
      after_surgery_payments = .data$completion_payments +
        .data$diagnoses_after_surgery *
        (.data$evaluation_after_cost + .data$oncology_visit_cost) +
        .data$cancer_after_surgery * .data$cancer_after_cost,
      total_payments = .data$testing_payments + .data$false_alarm_payments +
        .data$changed_plan_payments + .data$after_surgery_payments
    )
}

#' Figure 3: each plan against no routine testing
#' @noRd
compare_with_no_testing <- function(after_surgery) {
  after_surgery |>
    dplyr::group_by(.data$operation, .data$menopause_group,
                    .data$completion_scenario) |>
    dplyr::mutate(
      extra_payments = .data$total_payments -
        .data$total_payments[.data$plan == "no_testing"],
      extra_diagnoses = .data$diagnoses_before_surgery -
        .data$diagnoses_before_surgery[.data$plan == "no_testing"],
      second_operations_avoided =
        .data$second_operations[.data$plan == "no_testing"] -
        .data$second_operations,
      completions_avoided =
        .data$completion_after_ein[.data$plan == "no_testing"] -
        .data$completion_after_ein
    ) |>
    dplyr::ungroup() |>
    dplyr::select(dplyr::all_of(base::c(
      "operation", "organ_left", "menopause_group", "plan",
      "completion_scenario", "women_with_ein", "women_with_cancer",
      "ultrasounds", "office_biopsies", "inadequate_biopsies",
      "hysteroscopies", "false_alarms", "ein_before_surgery",
      "cancer_before_surgery", "diagnoses_before_surgery",
      "diagnoses_after_surgery", "not_found", "completion_after_ein",
      "second_operations", "testing_payments", "false_alarm_payments",
      "changed_plan_payments", "after_surgery_payments", "total_payments",
      "extra_payments", "extra_diagnoses", "second_operations_avoided",
      "completions_avoided"
    )))
}

#' Figure 3: share and price at which testing pays for itself
#' @noRd
find_break_even <- function(comparison, operations) {
  comparison |>
    dplyr::filter(.data$plan != "no_testing") |>
    dplyr::select(dplyr::all_of(base::c(
      "operation", "organ_left", "menopause_group", "plan",
      "completion_scenario", "extra_payments", "completions_avoided"
    ))) |>
    tidyr::pivot_wider(
      names_from = "completion_scenario",
      values_from = dplyr::all_of(
        base::c("extra_payments", "completions_avoided")
      )
    ) |>
    dplyr::left_join(
      dplyr::select(operations, dplyr::all_of(
        base::c("operation", "completion_after_ein_cost")
      )),
      by = "operation"
    ) |>
    dplyr::mutate(
      saved_if_everyone = .data$extra_payments_no_one -
        .data$extra_payments_everyone,
      share = .data$extra_payments_no_one / .data$saved_if_everyone,
      price = (.data$extra_payments_main_case +
        .data$completions_avoided_main_case *
          .data$completion_after_ein_cost) /
        .data$completions_avoided_main_case,
      break_even_completion_share = dplyr::if_else(
        .data$organ_left != "nothing" & .data$saved_if_everyone > 0 &
          .data$share >= 0 & .data$share <= 1, .data$share, NA_real_
      ),
      break_even_completion_price = dplyr::if_else(
        .data$completions_avoided_main_case > 0 & .data$price >= 0,
        .data$price, NA_real_
      )
    ) |>
    dplyr::select(dplyr::all_of(base::c(
      "operation", "menopause_group", "plan", "break_even_completion_share",
      "break_even_completion_price"
    )))
}
