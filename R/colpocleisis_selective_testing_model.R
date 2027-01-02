# The LeFort model: should women planning LeFort colpocleisis have their
# endometrium tested first, and how? The main function comes first and reads as
# a list of steps; the helpers for each step follow in the same order.

#' Compare selective endometrial evaluation strategies before LeFort
#' colpocleisis with efficiency-frontier analysis
#'
#' @description
#' Runs a threshold-style expected-value decision analysis for selective
#' endometrial evaluation in women planning LeFort colpocleisis.
#'
#' Modeled strategies:
#' \itemize{
#'   \item no routine testing,
#'   \item selective TVUS,
#'   \item selective office Pipelle biopsy,
#'   \item selective concurrent D&C at surgery.
#' }
#'
#' The function computes:
#' \itemize{
#'   \item full strategy table,
#'   \item ICERs versus no testing,
#'   \item net monetary benefit,
#'   \item removal of duplicate and strongly dominated strategies,
#'   \item removal of extendedly dominated strategies,
#'   \item sequential ICERs on the efficiency frontier.
#' }
#'
#' @param surgery_count Numeric scalar. Total modeled cohort size.
#'   Default is 10000.
#' @param high_risk_fraction Numeric scalar between 0 and 1. Fraction
#'   classified as higher risk and therefore selectively tested.
#'   Default is 0.30.
#' @param high_risk_prevalence Numeric scalar between 0 and 1.
#'   Endometrial cancer prevalence in the higher-risk subgroup.
#'   Default is 0.0056.
#' @param low_risk_prevalence Numeric scalar between 0 and 1.
#'   Endometrial cancer prevalence in the lower-risk subgroup.
#'   Default is 0.0022.
#' @param baseline_capture Numeric scalar between 0 and 1. Baseline
#'   proportion of cancers detected without routine testing.
#'   Default is 0.10.
#' @param tvus_sensitivity Numeric scalar between 0 and 1. Default is
#'   0.941.
#' @param tvus_specificity Numeric scalar between 0 and 1. Default is
#'   0.668.
#' @param tvus_cost Numeric scalar. Per-patient TVUS cost. Default is
#'   125.23.
#' @param tvus_abnormal_workup_cost Numeric scalar. Cost of follow-up
#'   workup after an abnormal TVUS. Default is 172.55.
#' @param pipelle_conditional_sensitivity Numeric scalar between 0 and
#'   1. Sensitivity among adequate Pipelle samples. Default is 1.00.
#' @param pipelle_conditional_specificity Numeric scalar between 0 and
#'   1. Specificity among adequate Pipelle samples. Default is 0.98.
#' @param pipelle_inadequate_rate Numeric scalar between 0 and 1.
#'   Default is 0.291.
#' @param pipelle_cost Numeric scalar. Per-patient office Pipelle cost.
#'   Default is 172.55.
#' @param pipelle_false_positive_followup_cost Numeric scalar.
#'   Additional cost after a false-positive Pipelle. Default is 172.55.
#' @param pipelle_inadequate_followup_rate Numeric scalar between 0
#'   and 1. Fraction of inadequate Pipelles that proceed to further
#'   workup. Default is 0.50.
#' @param pipelle_inadequate_followup_cost Numeric scalar. Cost of
#'   follow-up workup after an inadequate Pipelle. Default is 2310.
#' @param pipelle_inadequate_followup_sensitivity Numeric scalar
#'   between 0 and 1. Sensitivity of follow-up workup after an
#'   inadequate Pipelle. Default is 0.88.
#' @param concurrent_dnc_sensitivity Numeric scalar between 0 and 1.
#'   Default is 0.88.
#' @param concurrent_dnc_specificity Numeric scalar between 0 and 1.
#'   Default is 0.984.
#' @param concurrent_dnc_incremental_cost Numeric scalar. Marginal
#'   cost of adding D&C to the LeFort case. Default is 800.
#' @param concurrent_dnc_effective_detection_credit Numeric scalar
#'   between 0 and 1. QALY credit for concurrent detection relative
#'   to true preoperative detection. Default is 0.50.
#' @param concurrent_dnc_false_positive_cost Numeric scalar.
#'   Additional cost of a false-positive concurrent D&C. Default is 0.
#' @param delayed_cancer_cost Numeric scalar. Cost of delayed cancer
#'   diagnosis. Default is 20000.
#' @param qaly_gain_early_detection Numeric scalar. QALY gain per
#'   fully early detection. Default is 0.10.
#' @param willingness_to_pay Numeric scalar. WTP threshold per QALY.
#'   Default is 100000.
#' @param output_dir Character scalar. Directory for optional CSV
#'   export. Default is `base::getwd()`.
#' @param save_csv Logical scalar. If `TRUE`, saves timestamped CSV
#'   files for both the full strategy table and the frontier table.
#'   Default is `FALSE`.
#'
#' @param verbose Logical scalar. If `TRUE`, the inputs, every step and the
#'   answer are printed to the console. Default is `TRUE`.
#'
#' @return
#' A named list with:
#' \describe{
#'   \item{strategy_table}{Full strategy comparison table.}
#'   \item{frontier_table}{Non-dominated frontier table with sequential
#'   ICERs.}
#'   \item{summary_sentence}{Dynamic summary sentence.}
#'   \item{strategy_csv_path}{Saved strategy CSV path, or
#'   `NA_character_`.}
#'   \item{frontier_csv_path}{Saved frontier CSV path, or
#'   `NA_character_`.}
#'   \item{assumptions}{Tibble of assumptions used.}
#' }
#' @examples
#' # Example 1: the published defaults, every argument written out
#' base_case <- run_colpocleisis_selective_testing_model(
#'   surgery_count = 10000,
#'   high_risk_fraction = 0.30,
#'   high_risk_prevalence = 0.0056,
#'   low_risk_prevalence = 0.0022,
#'   baseline_capture = 0.10,
#'   tvus_sensitivity = 0.941,
#'   tvus_specificity = 0.668,
#'   tvus_cost = 125.23,
#'   tvus_abnormal_workup_cost = 172.55,
#'   pipelle_conditional_sensitivity = 1.00,
#'   pipelle_conditional_specificity = 0.98,
#'   pipelle_inadequate_rate = 0.291,
#'   pipelle_cost = 172.55,
#'   pipelle_false_positive_followup_cost = 172.55,
#'   pipelle_inadequate_followup_rate = 0.50,
#'   pipelle_inadequate_followup_cost = 2310,
#'   pipelle_inadequate_followup_sensitivity = 0.88,
#'   concurrent_dnc_sensitivity = 0.88,
#'   concurrent_dnc_specificity = 0.984,
#'   concurrent_dnc_incremental_cost = 800,
#'   concurrent_dnc_effective_detection_credit = 0.50,
#'   concurrent_dnc_false_positive_cost = 0,
#'   delayed_cancer_cost = 20000,
#'   qaly_gain_early_detection = 0.10,
#'   willingness_to_pay = 100000,
#'   output_dir = base::tempdir(),
#'   save_csv = FALSE,
#'   verbose = FALSE
#' )
#' base_case$strategy_table[, c("strategy", "total_cost")]
#' #> # A tibble: 4 x 2
#' #>   strategy                 total_cost
#' #>   <chr>                         <dbl>
#' #> 1 no_testing                  579600
#' #> 2 selective_tvus              844357.
#' #> 3 selective_office_pipelle   1859743.
#' #> 4 selective_concurrent_dnc   2713488
#'
#' # Example 2: hidden cancer in 2% of higher-risk women, late cancers cost more
#' more_cancer <- run_colpocleisis_selective_testing_model(
#'   surgery_count = 10000,
#'   high_risk_fraction = 0.30,
#'   high_risk_prevalence = 0.02,
#'   low_risk_prevalence = 0.0022,
#'   baseline_capture = 0.10,
#'   tvus_sensitivity = 0.941,
#'   tvus_specificity = 0.668,
#'   tvus_cost = 125.23,
#'   tvus_abnormal_workup_cost = 172.55,
#'   pipelle_conditional_sensitivity = 1.00,
#'   pipelle_conditional_specificity = 0.98,
#'   pipelle_inadequate_rate = 0.291,
#'   pipelle_cost = 172.55,
#'   pipelle_false_positive_followup_cost = 172.55,
#'   pipelle_inadequate_followup_rate = 0.50,
#'   pipelle_inadequate_followup_cost = 2310,
#'   pipelle_inadequate_followup_sensitivity = 0.88,
#'   concurrent_dnc_sensitivity = 0.88,
#'   concurrent_dnc_specificity = 0.984,
#'   concurrent_dnc_incremental_cost = 800,
#'   concurrent_dnc_effective_detection_credit = 0.50,
#'   concurrent_dnc_false_positive_cost = 0,
#'   delayed_cancer_cost = 50000,
#'   qaly_gain_early_detection = 0.10,
#'   willingness_to_pay = 100000,
#'   output_dir = base::tempdir(),
#'   save_csv = FALSE,
#'   verbose = FALSE
#' )
#' base::cat(base::strwrap(more_cancer$summary_sentence, 70), sep = "\n")
#' #> In this modeled cohort of 10,000 women undergoing LeFort
#' #> colpocleisis, the strategy with the highest net monetary benefit at a
#' #> willingness-to-pay threshold of $100,000 per QALY was selective_tvus.
#' #> On formal efficiency-frontier analysis, the preferred non-dominated
#' #> strategy was selective_tvus. Compared with no testing, selective TVUS
#' #> yielded 50.81 additional effective early detections, selective office
#' #> Pipelle yielded 45.2, and selective concurrent D&C yielded 23.76.
#'
#' # Example 3: 500 women, a lower threshold, and both tables saved
#' small_clinic <- run_colpocleisis_selective_testing_model(
#'   surgery_count = 500,
#'   high_risk_fraction = 0.40,
#'   high_risk_prevalence = 0.0056,
#'   low_risk_prevalence = 0.0022,
#'   baseline_capture = 0.10,
#'   tvus_sensitivity = 0.941,
#'   tvus_specificity = 0.668,
#'   tvus_cost = 90,
#'   tvus_abnormal_workup_cost = 172.55,
#'   pipelle_conditional_sensitivity = 1.00,
#'   pipelle_conditional_specificity = 0.98,
#'   pipelle_inadequate_rate = 0.291,
#'   pipelle_cost = 172.55,
#'   pipelle_false_positive_followup_cost = 172.55,
#'   pipelle_inadequate_followup_rate = 0.50,
#'   pipelle_inadequate_followup_cost = 2310,
#'   pipelle_inadequate_followup_sensitivity = 0.88,
#'   concurrent_dnc_sensitivity = 0.88,
#'   concurrent_dnc_specificity = 0.984,
#'   concurrent_dnc_incremental_cost = 800,
#'   concurrent_dnc_effective_detection_credit = 0.50,
#'   concurrent_dnc_false_positive_cost = 0,
#'   delayed_cancer_cost = 20000,
#'   qaly_gain_early_detection = 0.10,
#'   willingness_to_pay = 50000,
#'   output_dir = base::file.path(base::tempdir(), "small_clinic"),
#'   save_csv = TRUE,
#'   verbose = TRUE
#' )
#' small_clinic$frontier_table[, c("strategy", "sequential_icer")]
#' #> # A tibble: 2 x 2
#' #>   strategy       sequential_icer
#' #>   <chr>                    <dbl>
#' #> 1 no_testing                 NA
#' #> 2 selective_tvus         111799.
#' base::file.exists(small_clinic$strategy_csv_path)
#' #> [1] TRUE
#'
#' @importFrom assertthat assert_that is.flag is.string
#' @importFrom dplyr arrange bind_rows case_when cumall desc
#' @importFrom dplyr filter group_by lag lead mutate pull select slice
#' @importFrom dplyr slice_max slice_min slice_tail ungroup
#' @importFrom purrr iwalk map_lgl walk
#' @importFrom readr write_csv
#' @importFrom rlang .data
#' @importFrom tibble enframe tibble
#' @export
run_colpocleisis_selective_testing_model <- function(
  surgery_count = 10000,
  high_risk_fraction = 0.30,
  high_risk_prevalence = 0.0056,
  low_risk_prevalence = 0.0022,
  baseline_capture = 0.10,
  tvus_sensitivity = 0.941,
  tvus_specificity = 0.668,
  tvus_cost = 125.23,
  tvus_abnormal_workup_cost = 172.55,
  pipelle_conditional_sensitivity = 1.00,
  pipelle_conditional_specificity = 0.98,
  pipelle_inadequate_rate = 0.291,
  pipelle_cost = 172.55,
  pipelle_false_positive_followup_cost = 172.55,
  pipelle_inadequate_followup_rate = 0.50,
  pipelle_inadequate_followup_cost = 2310,
  pipelle_inadequate_followup_sensitivity = 0.88,
  concurrent_dnc_sensitivity = 0.88,
  concurrent_dnc_specificity = 0.984,
  concurrent_dnc_incremental_cost = 800,
  concurrent_dnc_effective_detection_credit = 0.50,
  concurrent_dnc_false_positive_cost = 0,
  delayed_cancer_cost = 20000,
  qaly_gain_early_detection = 0.10,
  willingness_to_pay = 100000,
  output_dir = base::getwd(),
  save_csv = FALSE,
  verbose = TRUE
) {
  assertthat::assert_that(assertthat::is.flag(save_csv))
  assertthat::assert_that(assertthat::is.flag(verbose))
  lefort_inputs <- base::list(
    surgery_count = surgery_count,
    high_risk_fraction = high_risk_fraction,
    high_risk_prevalence = high_risk_prevalence,
    low_risk_prevalence = low_risk_prevalence,
    baseline_capture = baseline_capture,
    tvus_sensitivity = tvus_sensitivity,
    tvus_specificity = tvus_specificity,
    tvus_cost = tvus_cost,
    tvus_abnormal_workup_cost = tvus_abnormal_workup_cost,
    pipelle_conditional_sensitivity = pipelle_conditional_sensitivity,
    pipelle_conditional_specificity = pipelle_conditional_specificity,
    pipelle_inadequate_rate = pipelle_inadequate_rate,
    pipelle_cost = pipelle_cost,
    pipelle_false_positive_followup_cost = pipelle_false_positive_followup_cost,
    pipelle_inadequate_followup_rate = pipelle_inadequate_followup_rate,
    pipelle_inadequate_followup_cost = pipelle_inadequate_followup_cost,
    pipelle_inadequate_followup_sensitivity = pipelle_inadequate_followup_sensitivity,
    concurrent_dnc_sensitivity = concurrent_dnc_sensitivity,
    concurrent_dnc_specificity = concurrent_dnc_specificity,
    concurrent_dnc_incremental_cost = concurrent_dnc_incremental_cost,
    concurrent_dnc_effective_detection_credit = concurrent_dnc_effective_detection_credit,
    concurrent_dnc_false_positive_cost = concurrent_dnc_false_positive_cost,
    delayed_cancer_cost = delayed_cancer_cost,
    qaly_gain_early_detection = qaly_gain_early_detection,
    willingness_to_pay = willingness_to_pay
  )
  check_lefort_inputs(lefort_inputs)
  log_lefort(verbose, "Starting selective testing model with frontier analysis.")
  log_lefort(verbose, "Logging inputs.")
  purrr::iwalk(lefort_inputs, function(input_value, input_name) {
    log_lefort(verbose, "  ", input_name, " = ", format_number(input_value))
  })

  cohort <- count_lefort_cohort(lefort_inputs, verbose)
  strategy_rows <- dplyr::bind_rows(
    count_no_testing(lefort_inputs, cohort, verbose),
    count_selective_tvus(lefort_inputs, cohort, verbose),
    count_selective_pipelle(lefort_inputs, cohort, verbose),
    count_concurrent_dnc(lefort_inputs, cohort, verbose)
  )
  strategy_table <- compare_with_no_testing_arm(
    strategy_rows, willingness_to_pay, verbose
  )
  frontier_table <- build_efficiency_frontier(
    strategy_table, willingness_to_pay, verbose
  )
  summary_sentence <- write_lefort_sentence(
    strategy_table, frontier_table, surgery_count, willingness_to_pay
  )
  log_lefort(verbose, "Dynamic summary sentence:")
  log_lefort(verbose, "  ", summary_sentence)

  csv_paths <- save_lefort_tables(
    strategy_table, frontier_table, output_dir, save_csv, verbose
  )
  log_lefort(verbose, "Model complete.")
  log_lefort(verbose, "Full strategy rows: ", base::nrow(strategy_table))
  log_lefort(verbose, "Frontier rows: ", base::nrow(frontier_table))

  base::list(
    strategy_table = strategy_table,
    frontier_table = frontier_table,
    summary_sentence = summary_sentence,
    strategy_csv_path = csv_paths[["strategy"]],
    frontier_csv_path = csv_paths[["frontier"]],
    assumptions = tibble::enframe(
      base::unlist(lefort_inputs), name = "parameter", value = "value"
    )
  )
}

# Helpers: console, numbers and checks ----------------------------------------

#' Print one line to the console when verbose is TRUE
#' @noRd
log_lefort <- function(verbose, ...) {
  if (verbose) {
    base::message(...)
  }
  base::invisible(NULL)
}

#' A number as people write it: 100,000 and never 1e+05
#'
#' format() falls back to scientific notation once a value is large enough, so
#' a $100,000 threshold was once printed as "$1e+05".
#' @noRd
format_number <- function(number_to_print) {
  base::format(
    number_to_print, big.mark = ",", scientific = FALSE, trim = TRUE
  )
}

#' Stop the run, naming the input, unless every input makes sense
#' @noRd
check_lefort_inputs <- function(lefort_inputs) {
  is_one_number <- function(input_value) {
    base::is.numeric(input_value) && base::length(input_value) == 1 &&
      !base::is.na(input_value)
  }
  stop_unless <- function(input_names, is_right, rule) {
    purrr::walk(input_names, function(input_name) {
      input_value <- lefort_inputs[[input_name]]
      if (!is_one_number(input_value) || !is_right(input_value)) {
        base::stop(input_name, " must be one ", rule, ".", call. = FALSE)
      }
    })
  }
  positive_inputs <- base::c("surgery_count", "willingness_to_pay")
  dollar_or_qaly_inputs <- base::c(
    "tvus_cost", "tvus_abnormal_workup_cost", "pipelle_cost",
    "pipelle_false_positive_followup_cost", "pipelle_inadequate_followup_cost",
    "concurrent_dnc_incremental_cost", "concurrent_dnc_false_positive_cost",
    "delayed_cancer_cost", "qaly_gain_early_detection"
  )
  # everything else is a share, so a new input is checked as one by default
  share_inputs <- base::setdiff(
    base::names(lefort_inputs),
    base::c(positive_inputs, dollar_or_qaly_inputs)
  )
  stop_unless(share_inputs, function(x) x >= 0 && x <= 1,
              "number between 0 and 1")
  stop_unless(positive_inputs, function(x) x > 0, "positive number")
  stop_unless(dollar_or_qaly_inputs, function(x) x >= 0, "non-negative number")
  if (lefort_inputs$high_risk_prevalence < lefort_inputs$low_risk_prevalence) {
    base::stop(
      "high_risk_prevalence (", lefort_inputs$high_risk_prevalence,
      ") must be >= low_risk_prevalence (", lefort_inputs$low_risk_prevalence,
      "). The high-risk subgroup should have equal or higher ",
      "cancer prevalence than the low-risk subgroup.",
      call. = FALSE
    )
  }
  base::invisible(lefort_inputs)
}

# Helpers: the cohort and the four arms ---------------------------------------

#' Women, cancers and cancers found without any testing
#' @noRd
count_lefort_cohort <- function(lefort_inputs, verbose) {
  log_lefort(verbose, "Calculating cohort structure.")
  high_risk_count <- lefort_inputs$surgery_count *
    lefort_inputs$high_risk_fraction
  low_risk_count <- lefort_inputs$surgery_count - high_risk_count
  cancers_high_risk <- high_risk_count * lefort_inputs$high_risk_prevalence
  cancers_low_risk <- low_risk_count * lefort_inputs$low_risk_prevalence
  cancers_total <- cancers_high_risk + cancers_low_risk
  log_lefort(verbose, "  high_risk_count = ",
             format_number(base::round(high_risk_count, 2)))
  log_lefort(verbose, "  low_risk_count = ",
             format_number(base::round(low_risk_count, 2)))
  log_lefort(verbose, "  cancers_total = ",
             format_number(base::round(cancers_total, 2)))
  base::list(
    high_risk_count = high_risk_count,
    cancers_total = cancers_total,
    cancers_high_risk = cancers_high_risk,
    healthy_high_risk = high_risk_count - cancers_high_risk,
    found_without_testing = cancers_high_risk *
      lefort_inputs$baseline_capture +
      cancers_low_risk * lefort_inputs$baseline_capture
  )
}

#' One row of the strategy table
#'
#' found_in_time differs from cancers_found only for concurrent D&C, whose
#' result comes back after the operation.
#' @noRd
make_strategy_row <- function(strategy, lefort_inputs, cohort, tested_count,
                              cancers_found, found_in_time, false_positives,
                              cost_testing, cost_followup) {
  cancers_missed <- cohort$cancers_total - cancers_found
  cost_delayed_cancer <- cancers_missed * lefort_inputs$delayed_cancer_cost
  tibble::tibble(
    strategy = strategy,
    tested_count = tested_count,
    cancers_total = cohort$cancers_total,
    cancers_true_detected = cancers_found,
    cancers_effectively_early_detected = found_in_time,
    cancers_true_missed = cancers_missed,
    false_positive_tests = false_positives,
    cost_testing = cost_testing,
    cost_followup = cost_followup,
    cost_delayed_cancer = cost_delayed_cancer,
    total_cost = cost_testing + cost_followup + cost_delayed_cancer,
    qaly_gained = found_in_time * lefort_inputs$qaly_gain_early_detection
  )
}

#' Arm 1: surgery with no testing
#' @noRd
count_no_testing <- function(lefort_inputs, cohort, verbose) {
  log_lefort(verbose, "Calculating no testing arm.")
  make_strategy_row(
    "no_testing", lefort_inputs, cohort,
    tested_count = 0,
    cancers_found = cohort$found_without_testing,
    found_in_time = cohort$found_without_testing,
    false_positives = 0, cost_testing = 0, cost_followup = 0
  )
}

#' Arm 2: ultrasound for higher-risk women, office biopsy if abnormal
#' @noRd
count_selective_tvus <- function(lefort_inputs, cohort, verbose) {
  log_lefort(verbose, "Calculating selective TVUS arm.")
  cancers_found <- cohort$found_without_testing +
    cohort$cancers_high_risk * (1 - lefort_inputs$baseline_capture) *
    lefort_inputs$tvus_sensitivity
  false_positives <- cohort$healthy_high_risk *
    (1 - lefort_inputs$tvus_specificity)
  abnormal_count <- cohort$cancers_high_risk * lefort_inputs$tvus_sensitivity +
    false_positives
  log_lefort(verbose, "  tvus_abnormal_count = ",
             format_number(base::round(abnormal_count, 2)))
  make_strategy_row(
    "selective_tvus", lefort_inputs, cohort,
    tested_count = cohort$high_risk_count,
    cancers_found = cancers_found,
    found_in_time = cancers_found,
    false_positives = false_positives,
    cost_testing = cohort$high_risk_count * lefort_inputs$tvus_cost,
    cost_followup = abnormal_count * lefort_inputs$tvus_abnormal_workup_cost
  )
}

#' Arm 3: office Pipelle for higher-risk women, some inadequate samples redone
#' @noRd
count_selective_pipelle <- function(lefort_inputs, cohort, verbose) {
  log_lefort(verbose, "Calculating selective office Pipelle arm.")
  adequate_rate <- 1 - lefort_inputs$pipelle_inadequate_rate
  cancers_open_to_gain <- cohort$cancers_high_risk *
    (1 - lefort_inputs$baseline_capture)
  found_by_sample <- cancers_open_to_gain * adequate_rate *
    lefort_inputs$pipelle_conditional_sensitivity
  found_by_followup <- cancers_open_to_gain *
    lefort_inputs$pipelle_inadequate_rate *
    lefort_inputs$pipelle_inadequate_followup_rate *
    lefort_inputs$pipelle_inadequate_followup_sensitivity
  cancers_found <- cohort$found_without_testing + found_by_sample +
    found_by_followup
  false_positives <- cohort$healthy_high_risk * adequate_rate *
    (1 - lefort_inputs$pipelle_conditional_specificity)
  # with or without cancer, an inadequate sample costs the same to follow up
  followup_count <- cohort$high_risk_count *
    lefort_inputs$pipelle_inadequate_rate *
    lefort_inputs$pipelle_inadequate_followup_rate
  log_lefort(verbose, "  pipelle_inadequate_followup_count = ",
             format_number(base::round(followup_count, 2)))
  make_strategy_row(
    "selective_office_pipelle", lefort_inputs, cohort,
    tested_count = cohort$high_risk_count,
    cancers_found = cancers_found,
    found_in_time = cancers_found,
    false_positives = false_positives,
    cost_testing = cohort$high_risk_count * lefort_inputs$pipelle_cost,
    cost_followup = false_positives *
      lefort_inputs$pipelle_false_positive_followup_cost +
      followup_count * lefort_inputs$pipelle_inadequate_followup_cost
  )
}

#' Arm 4: D&C during the operation, whose result comes back afterwards
#' @noRd
count_concurrent_dnc <- function(lefort_inputs, cohort, verbose) {
  log_lefort(verbose, "Calculating selective concurrent D&C arm.")
  found_by_dnc <- cohort$cancers_high_risk *
    (1 - lefort_inputs$baseline_capture) *
    lefort_inputs$concurrent_dnc_sensitivity
  found_in_time <- cohort$found_without_testing +
    found_by_dnc * lefort_inputs$concurrent_dnc_effective_detection_credit
  false_positives <- cohort$healthy_high_risk *
    (1 - lefort_inputs$concurrent_dnc_specificity)
  log_lefort(verbose, "  dnc_effective_detected_total = ",
             format_number(base::round(found_in_time, 2)))
  make_strategy_row(
    "selective_concurrent_dnc", lefort_inputs, cohort,
    tested_count = cohort$high_risk_count,
    cancers_found = cohort$found_without_testing + found_by_dnc,
    found_in_time = found_in_time,
    false_positives = false_positives,
    cost_testing = cohort$high_risk_count *
      lefort_inputs$concurrent_dnc_incremental_cost,
    cost_followup = false_positives *
      lefort_inputs$concurrent_dnc_false_positive_cost
  )
}

# Helpers: comparing the arms -------------------------------------------------

#' Extra cost, extra healthy years and net benefit against no testing
#' @noRd
compare_with_no_testing_arm <- function(strategy_rows, willingness_to_pay,
                                        verbose) {
  log_lefort(verbose, "Comparing every strategy with no testing.")
  no_testing_row <- pick_strategy(strategy_rows, "no_testing")
  strategy_rows |>
    dplyr::mutate(
      incremental_cost_vs_none = .data$total_cost - no_testing_row$total_cost,
      incremental_qaly_vs_none = .data$qaly_gained -
        no_testing_row$qaly_gained,
      icer_vs_none = dplyr::case_when(
        .data$strategy == "no_testing" ~ NA_real_,
        .data$incremental_qaly_vs_none <= 0 ~ Inf,
        TRUE ~ .data$incremental_cost_vs_none / .data$incremental_qaly_vs_none
      ),
      net_monetary_benefit = .data$qaly_gained * willingness_to_pay -
        .data$total_cost,
      cost_effective_vs_none = dplyr::case_when(
        .data$strategy == "no_testing" ~ TRUE,
        !base::is.finite(.data$icer_vs_none) ~ FALSE,
        TRUE ~ .data$icer_vs_none <= willingness_to_pay
      )
    ) |>
    dplyr::arrange(dplyr::desc(.data$net_monetary_benefit), .data$total_cost)
}

#' The one row of a strategy; stops if there is none or more than one
#' @noRd
pick_strategy <- function(strategy_rows, strategy_name) {
  strategy_row <- dplyr::filter(
    strategy_rows, .data$strategy == strategy_name
  )
  if (base::nrow(strategy_row) != 1) {
    base::stop("Expected exactly one row for strategy '", strategy_name, "'.",
               call. = FALSE)
  }
  strategy_row
}

#' The strategies worth considering, each with its cost per extra healthy year
#' @noRd
build_efficiency_frontier <- function(strategy_table, willingness_to_pay,
                                      verbose) {
  log_lefort(verbose, "Building efficiency frontier.")
  not_dominated <- strategy_table |>
    dplyr::select(
      -"incremental_cost_vs_none", -"incremental_qaly_vs_none",
      -"icer_vs_none", -"net_monetary_benefit", -"cost_effective_vs_none"
    ) |>
    keep_one_row_per_tie() |>
    remove_strongly_dominated_strategies()
  log_lefort(verbose, "  Left after strong dominance: ",
             base::paste(not_dominated$strategy, collapse = ", "))
  frontier_rows <- remove_extended_dominance(not_dominated)
  log_lefort(verbose, "  Left after extended dominance: ",
             base::paste(frontier_rows$strategy, collapse = ", "))
  frontier_rows |>
    dplyr::mutate(
      frontier_net_monetary_benefit = .data$qaly_gained * willingness_to_pay -
        .data$total_cost,
      frontier_transition_cost_effective = dplyr::case_when(
        base::is.na(.data$sequential_icer) ~ TRUE,
        !base::is.finite(.data$sequential_icer) ~ FALSE,
        TRUE ~ .data$sequential_icer <= willingness_to_pay
      ),
      frontier_path_cost_effective = dplyr::cumall(
        .data$frontier_transition_cost_effective
      )
    )
}

#' Of strategies with the same cost, or the same healthy years, keep the best
#' @noRd
keep_one_row_per_tie <- function(strategy_rows) {
  strategy_rows |>
    dplyr::arrange(.data$total_cost, dplyr::desc(.data$qaly_gained)) |>
    dplyr::group_by(.data$total_cost) |>
    dplyr::slice_max(.data$qaly_gained, n = 1, with_ties = FALSE) |>
    dplyr::ungroup() |>
    dplyr::arrange(.data$qaly_gained, .data$total_cost) |>
    dplyr::group_by(.data$qaly_gained) |>
    dplyr::slice_min(.data$total_cost, n = 1, with_ties = FALSE) |>
    dplyr::ungroup() |>
    dplyr::arrange(.data$total_cost, .data$qaly_gained)
}

#' Drop a strategy when another costs no more and gains no less
#' @noRd
remove_strongly_dominated_strategies <- function(strategy_rows) {
  is_dominated <- purrr::map_lgl(
    base::seq_len(base::nrow(strategy_rows)),
    function(row_index) {
      this_cost <- strategy_rows$total_cost[[row_index]]
      this_qaly <- strategy_rows$qaly_gained[[row_index]]
      base::any(
        strategy_rows$total_cost <= this_cost &
          strategy_rows$qaly_gained >= this_qaly &
          (strategy_rows$total_cost < this_cost |
             strategy_rows$qaly_gained > this_qaly)
      )
    }
  )
  dplyr::filter(strategy_rows, !is_dominated)
}

#' Drop a strategy when the next one costs less for each extra healthy year
#' @noRd
remove_extended_dominance <- function(strategy_rows) {
  repeat {
    strategy_rows <- add_sequential_icers(strategy_rows)
    next_icer <- dplyr::lead(strategy_rows$sequential_icer)
    dominated_rows <- base::which(
      base::is.finite(strategy_rows$sequential_icer) &
        base::is.finite(next_icer) &
        next_icer < strategy_rows$sequential_icer
    )
    if (base::length(dominated_rows) == 0) {
      return(strategy_rows)
    }
    strategy_rows <- dplyr::slice(strategy_rows, -dominated_rows[[1]])
  }
}

#' Cost of each extra healthy year, against the next cheaper strategy
#' @noRd
add_sequential_icers <- function(strategy_rows) {
  strategy_rows |>
    dplyr::arrange(.data$total_cost, .data$qaly_gained) |>
    dplyr::mutate(
      incremental_cost_frontier = .data$total_cost -
        dplyr::lag(.data$total_cost),
      incremental_qaly_frontier = .data$qaly_gained -
        dplyr::lag(.data$qaly_gained),
      sequential_icer = dplyr::case_when(
        base::is.na(.data$incremental_qaly_frontier) ~ NA_real_,
        .data$incremental_qaly_frontier <= 0 ~ Inf,
        TRUE ~ .data$incremental_cost_frontier /
          .data$incremental_qaly_frontier
      )
    )
}

# Helpers: the sentence and the files -----------------------------------------

#' The answer in words, for the console and the manuscript
#' @noRd
write_lefort_sentence <- function(strategy_table, frontier_table,
                                  surgery_count, willingness_to_pay) {
  best_by_benefit <- strategy_table |>
    dplyr::arrange(
      dplyr::desc(.data$net_monetary_benefit), .data$total_cost
    ) |>
    dplyr::slice(1) |>
    dplyr::pull("strategy")
  # the cheapest frontier row always passes, so there is always one left
  best_on_frontier <- frontier_table |>
    dplyr::filter(.data$frontier_path_cost_effective) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull("strategy")
  found_without_testing <- pick_strategy(
    strategy_table, "no_testing"
  )$cancers_effectively_early_detected
  extra_found <- function(strategy_name) {
    found_in_time <- pick_strategy(
      strategy_table, strategy_name
    )$cancers_effectively_early_detected
    format_number(base::round(found_in_time - found_without_testing, 2))
  }
  base::paste0(
    "In this modeled cohort of ", format_number(surgery_count),
    " women undergoing LeFort colpocleisis, the strategy with the ",
    "highest net monetary benefit at a willingness-to-pay threshold of $",
    format_number(willingness_to_pay), " per QALY was ", best_by_benefit,
    ". On formal efficiency-frontier analysis, the preferred ",
    "non-dominated strategy was ", best_on_frontier,
    ". Compared with no testing, selective TVUS yielded ",
    extra_found("selective_tvus"),
    " additional effective early detections, selective office Pipelle ",
    "yielded ", extra_found("selective_office_pipelle"),
    ", and selective concurrent D&C yielded ",
    extra_found("selective_concurrent_dnc"), "."
  )
}

#' Save both tables with the time in their names, and say where
#' @noRd
save_lefort_tables <- function(strategy_table, frontier_table, output_dir,
                               save_csv, verbose) {
  if (!save_csv) {
    return(base::c(strategy = NA_character_, frontier = NA_character_))
  }
  assertthat::assert_that(assertthat::is.string(output_dir))
  if (!base::dir.exists(output_dir)) {
    log_lefort(verbose, "Creating output directory: ", output_dir)
    base::dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }
  saved_at <- base::format(base::Sys.time(), "%Y%m%d_%H%M%S")
  csv_paths <- base::file.path(output_dir, base::paste0(
    "colpocleisis_selective_testing_", base::c("strategy", "frontier"),
    "_table_", saved_at, ".csv"
  ))
  base::names(csv_paths) <- base::c("strategy", "frontier")
  log_lefort(verbose, "Saving strategy table to: ", csv_paths[["strategy"]])
  readr::write_csv(strategy_table, csv_paths[["strategy"]])
  log_lefort(verbose, "Saving frontier table to: ", csv_paths[["frontier"]])
  readr::write_csv(frontier_table, csv_paths[["frontier"]])
  csv_paths
}
