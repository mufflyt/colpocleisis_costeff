#' Shared screening decision model with procedure-specific consequences
#'
#' This is a transparent expected-value research scaffold, not a
#' clinically calibrated cost-effectiveness model.
#'
#' @param procedures One row per procedure and pathology state, with
#'   procedure, pathology, post_detection_prob, cost_pre,
#'   cost_post, cost_missed, qaly_pre, qaly_post, qaly_missed.
#' @param screening One row per strategy, with strategy,
#'   sensitivity_ein, sensitivity_cancer, specificity,
#'   testing_cost, positive_followup_cost, false_positive_cost,
#'   testing_qaly_loss, false_positive_qaly_loss.
#'   Sensitivities are for the full prespecified screening pathway.
#' @param prevalence Named numeric vector: ein, cancer.
#' @param surgery_count Hypothetical number undergoing each procedure.
#' @param willingness_to_pay Dollars per incremental QALY.
#' @param verbose `TRUE` prints each step to the console.
#' @return Tibble of expected outcomes by procedure and strategy.
#'
#' @examples
#' # Every number below is MADE UP to show how the function works.
#' made_up <- make_shared_preop_screening_inputs(verbose = FALSE)
#' made_up$prevalence <- base::c(ein = 0.02, cancer = 0.01)
#' made_up$procedures <- dplyr::mutate(
#'   made_up$procedures, post_detection_prob = 0.6, cost_pre = 4000,
#'   cost_post = 9000, cost_missed = 14000, qaly_pre = -0.01,
#'   qaly_post = -0.04, qaly_missed = -0.09
#' )
#' tested <- made_up$screening$strategy != "no_screen"
#' made_up$screening$sensitivity_ein[tested] <- 0.7
#' made_up$screening$sensitivity_cancer[tested] <- 0.8
#' made_up$screening$specificity[tested] <- 0.9
#' made_up$screening$testing_cost[tested] <- base::c(100, 200)
#' made_up$screening$positive_followup_cost[tested] <- 300
#' made_up$screening$false_positive_cost[tested] <- 250
#' made_up$screening$testing_qaly_loss[tested] <- 0.0001
#' made_up$screening$false_positive_qaly_loss[tested] <- 0.002
#'
#' # Example 1: 1,000 women for each operation
#' thousand_women <- run_shared_preop_screening_model(
#'   procedures = made_up$procedures,
#'   screening = made_up$screening,
#'   prevalence = made_up$prevalence,
#'   surgery_count = 1000,
#'   willingness_to_pay = 50000,
#'   verbose = TRUE
#' )
#' base::nrow(thousand_women)
#' #> [1] 18
#'
#' # Example 2: twice the women, twice the cost
#' two_thousand_women <- run_shared_preop_screening_model(
#'   procedures = made_up$procedures,
#'   screening = made_up$screening,
#'   prevalence = made_up$prevalence,
#'   surgery_count = 2000,
#'   willingness_to_pay = 50000,
#'   verbose = FALSE
#' )
#' base::sum(two_thousand_women$total_cost) /
#'   base::sum(thousand_women$total_cost)
#' #> [1] 2
#'
#' # Example 3: no disease at all, so testing can only cost money
#' no_disease <- run_shared_preop_screening_model(
#'   procedures = made_up$procedures,
#'   screening = made_up$screening,
#'   prevalence = base::c(ein = 0, cancer = 0),
#'   surgery_count = 1000,
#'   willingness_to_pay = 100000,
#'   verbose = FALSE
#' )
#' base::max(no_disease$incremental_nmb)
#' #> [1] 0
#' @importFrom dplyr arrange desc filter group_by if_else left_join mutate
#' @importFrom dplyr summarise ungroup
#' @importFrom rlang .data
#' @importFrom tibble tibble
#' @importFrom tidyr crossing
#' @export
run_shared_preop_screening_model <- function(
  procedures,
  screening,
  prevalence,
  surgery_count = 10000,
  willingness_to_pay = 100000,
  verbose = TRUE
) {
  log_shared <- function(...) if (verbose) base::message(...)
  log_shared("Validating procedure, screening, and prevalence inputs.")
  required_procedure <- c(
    "procedure", "pathology", "post_detection_prob", "cost_pre",
    "cost_post", "cost_missed", "qaly_pre", "qaly_post",
    "qaly_missed"
  )
  required_screen <- c(
    "strategy", "sensitivity_ein", "sensitivity_cancer",
    "specificity", "testing_cost", "positive_followup_cost",
    "false_positive_cost", "testing_qaly_loss",
    "false_positive_qaly_loss"
  )
  if (!base::is.data.frame(procedures) ||
      !base::all(required_procedure %in% base::names(procedures))) {
    base::stop("procedures lacks required columns.")
  }
  if (!base::is.data.frame(screening) ||
      !base::all(required_screen %in% base::names(screening))) {
    base::stop("screening lacks required columns.")
  }
  if (!base::identical(base::sort(base::names(prevalence)),
                       c("cancer", "ein"))) {
    base::stop("prevalence must be named c(ein=..., cancer=...).")
  }
  if (base::anyNA(procedures) || base::anyNA(screening) ||
      base::anyNA(prevalence)) {
    base::stop(
      "Unpopulated assumptions: fill every input before computing."
    )
  }
  probabilities <- c(
    prevalence, procedures$post_detection_prob,
    screening$sensitivity_ein, screening$sensitivity_cancer,
    screening$specificity
  )
  if (base::any(!base::is.finite(probabilities)) ||
      base::any(probabilities < 0 | probabilities > 1) ||
      base::sum(prevalence) > 1) {
    base::stop("All probabilities must be in [0,1], and total <= 1.")
  }
  numeric_values <- c(
    procedures$cost_pre, procedures$cost_post,
    procedures$cost_missed, screening$testing_cost,
    screening$positive_followup_cost,
    screening$false_positive_cost,
    screening$testing_qaly_loss,
    screening$false_positive_qaly_loss
  )
  if (base::any(!base::is.finite(numeric_values)) ||
      base::any(numeric_values < 0)) {
    base::stop("All cost parameters must be finite and nonnegative.")
  }
  if (base::any(!base::is.finite(
    c(procedures$qaly_pre, procedures$qaly_post,
      procedures$qaly_missed)
  ))) {
    base::stop("All QALY values must be finite.")
  }
  if (!base::is.numeric(surgery_count) ||
      base::length(surgery_count) != 1 ||
      !base::is.finite(surgery_count) || surgery_count <= 0 ||
      !base::is.finite(willingness_to_pay) ||
      willingness_to_pay < 0) {
    base::stop("Invalid cohort size or willingness-to-pay.")
  }
  procedure_ids <- base::unique(procedures$procedure)
  if (base::anyDuplicated(procedures[c("procedure", "pathology")]) ||
      base::anyDuplicated(screening$strategy) ||
      !base::all(procedures$pathology %in% c("ein", "cancer"))) {
    base::stop("Duplicate identifiers or invalid pathology category.")
  }
  for (procedure_id in procedure_ids) {
    pathology_ids <- procedures$pathology[
      procedures$procedure == procedure_id
    ]
    if (!base::setequal(pathology_ids, c("ein", "cancer"))) {
      base::stop("Each procedure requires EIN and cancer rows.")
    }
  }
  no_screen <- screening |>
    dplyr::filter(.data$strategy == "no_screen")
  if (base::nrow(no_screen) != 1 ||
      no_screen$sensitivity_ein != 0 ||
      no_screen$sensitivity_cancer != 0 ||
      no_screen$specificity != 1 ||
      no_screen$testing_cost != 0 ||
      no_screen$positive_followup_cost != 0 ||
      no_screen$false_positive_cost != 0 ||
      no_screen$testing_qaly_loss != 0 ||
      no_screen$false_positive_qaly_loss != 0) {
    base::stop("Provide a zero-cost, zero-detection no_screen row.")
  }
  log_shared("Expanding every screening strategy across procedures.")
  scenario_grid <- tidyr::crossing(
    procedure = procedure_ids,
    screening
  )
  pathology_grid <- tidyr::crossing(
    scenario_grid,
    pathology = c("ein", "cancer")
  ) |>
    dplyr::left_join(
      procedures, by = c("procedure", "pathology")
    ) |>
    dplyr::mutate(
      prevalence_pathology = dplyr::if_else(
        .data$pathology == "ein",
        unname(prevalence[["ein"]]),
        unname(prevalence[["cancer"]])
      ),
      sensitivity = dplyr::if_else(
        .data$pathology == "ein",
        .data$sensitivity_ein, .data$sensitivity_cancer
      ),
      cases = surgery_count * .data$prevalence_pathology,
      detected_pre = .data$cases * .data$sensitivity,
      not_detected_pre = .data$cases - .data$detected_pre,
      detected_post = .data$not_detected_pre *
        .data$post_detection_prob,
      not_detected_post = .data$not_detected_pre -
        .data$detected_post,
      disease_cost = .data$detected_pre * .data$cost_pre +
        .data$detected_post * .data$cost_post +
        .data$not_detected_post * .data$cost_missed,
      disease_qaly = .data$detected_pre * .data$qaly_pre +
        .data$detected_post * .data$qaly_post +
        .data$not_detected_post * .data$qaly_missed,
      true_positive_followup_cost = .data$detected_pre *
        .data$positive_followup_cost
    )
  log_shared("Aggregating expected disease and testing outcomes.")
  disease_summary <- pathology_grid |>
    dplyr::group_by(.data$procedure, .data$strategy) |>
    dplyr::summarise(
      expected_pre_detections = base::sum(.data$detected_pre),
      expected_post_detections = base::sum(.data$detected_post),
      expected_undetected = base::sum(.data$not_detected_post),
      disease_cost = base::sum(.data$disease_cost),
      disease_qaly = base::sum(.data$disease_qaly),
      positive_workup_cost =
        base::sum(.data$true_positive_followup_cost),
      .groups = "drop"
    )
  comparison_table <- scenario_grid |>
    dplyr::left_join(
      disease_summary, by = c("procedure", "strategy")
    ) |>
    dplyr::mutate(
      expected_false_positives =
        surgery_count * (1 - base::sum(prevalence)) *
        (1 - .data$specificity),
      screening_cost = surgery_count * .data$testing_cost,
      false_positive_cost = .data$expected_false_positives *
        .data$false_positive_cost,
      total_cost = .data$disease_cost + .data$screening_cost +
        .data$positive_workup_cost + .data$false_positive_cost,
      total_qaly = .data$disease_qaly -
        surgery_count * .data$testing_qaly_loss -
        .data$expected_false_positives *
        .data$false_positive_qaly_loss,
      nmb = willingness_to_pay * .data$total_qaly -
        .data$total_cost
    ) |>
    dplyr::group_by(.data$procedure) |>
    dplyr::mutate(
      incremental_cost = .data$total_cost -
        .data$total_cost[.data$strategy == "no_screen"],
      incremental_qaly = .data$total_qaly -
        .data$total_qaly[.data$strategy == "no_screen"],
      incremental_nmb = .data$nmb -
        .data$nmb[.data$strategy == "no_screen"]
    ) |>
    dplyr::ungroup() |>
    dplyr::arrange(
      .data$procedure,
      dplyr::desc(.data$nmb)
    )
  log_shared(
    "Model complete: ", base::nrow(comparison_table),
    " procedure-strategy combinations."
  )
  return(comparison_table)
}

#' Create required inputs without inventing evidence-based values
#'
#' All clinical downstream inputs are NA on purpose. Complete and
#' validate them against evidence or explicit expert elicitation.
#'
#' @param verbose `TRUE` says in the console what was made.
#' @return A list of three parts to fill in: `procedures`, `screening` and
#'   `prevalence`.
#'
#' @examples
#' # Example 1: what there is to fill in
#' blank_inputs <- make_shared_preop_screening_inputs(verbose = TRUE)
#' base::names(blank_inputs)
#' #> [1] "procedures" "screening"  "prevalence"
#'
#' # Example 2: six operations, each with an EIN row and a cancer row
#' base::nrow(make_shared_preop_screening_inputs(verbose = FALSE)$procedures)
#' #> [1] 12
#'
#' # Example 3: nothing is guessed, so the rates start out blank
#' make_shared_preop_screening_inputs(verbose = FALSE)$prevalence
#' #>    ein cancer
#' #>     NA     NA
#' @importFrom dplyr mutate
#' @importFrom tibble tibble
#' @importFrom tidyr crossing
#' @export
make_shared_preop_screening_inputs <- function(verbose = TRUE) {
  log_shared <- function(...) if (verbose) base::message(...)
  procedure_ids <- c(
    "tvh_usls", "usls_hysteropexy", "ssls_hysteropexy",
    "tlh_scp", "sch_scp", "sacral_hysteropexy"
  )
  procedure_inputs <- tidyr::crossing(
    procedure = procedure_ids,
    pathology = c("ein", "cancer")
  ) |>
    dplyr::mutate(
      post_detection_prob = NA_real_,
      cost_pre = NA_real_,
      cost_post = NA_real_,
      cost_missed = NA_real_,
      qaly_pre = NA_real_,
      qaly_post = NA_real_,
      qaly_missed = NA_real_
    )
  screening_inputs <- tibble::tibble(
    strategy = c("no_screen", "tvus_pathway", "biopsy_pathway"),
    sensitivity_ein = c(0, NA_real_, NA_real_),
    sensitivity_cancer = c(0, NA_real_, NA_real_),
    specificity = c(1, NA_real_, NA_real_),
    testing_cost = c(0, NA_real_, NA_real_),
    positive_followup_cost = c(0, NA_real_, NA_real_),
    false_positive_cost = c(0, NA_real_, NA_real_),
    testing_qaly_loss = c(0, NA_real_, NA_real_),
    false_positive_qaly_loss = c(0, NA_real_, NA_real_)
  )
  log_shared(
    "Created blank clinical parameter tables for 6 procedures."
  )
  return(base::list(
    procedures = procedure_inputs,
    screening = screening_inputs,
    prevalence = c(ein = NA_real_, cancer = NA_real_)
  ))
}
