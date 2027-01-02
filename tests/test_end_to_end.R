# End-to-end tests: every script, documented example and function in this
# repository, run from start to finish the way a new user would run it.
#
# Each run happens in a new R session, in a temporary copy of the repository,
# so that nothing left over from another session can hide a problem and no file
# is written here. Model numbers are the LeFort model's published defaults, or
# MADE UP; none is a finding.
#
# Run from the repository root (about a minute):
#   Rscript -e 'testthat::test_file("tests/test_end_to_end.R")'

repository_root <- base::normalizePath(
  if (base::file.exists("run_example.R")) "." else ".."
)
sandbox <- base::tempfile("end_to_end_")
base::dir.create(sandbox)
base::invisible(base::file.copy(
  base::file.path(repository_root, base::c(
    "colpocleisis_selective_testing_model.R", "generate_figures.R",
    "run_example.R", "DESCRIPTION", "README.md", "ONBOARDING.md", "R", "docs", "tests"
  )),
  sandbox, recursive = TRUE
))

# Helpers ---------------------------------------------------------------------

#' Run R code in a new session, in its own copy of the repository
#' @noRd
run_in_new_session <- function(code_lines, folder_name) {
  work_folder <- base::file.path(sandbox, "runs", folder_name)
  base::dir.create(work_folder, recursive = TRUE)
  base::file.copy(
    base::setdiff(base::list.files(sandbox, full.names = TRUE),
                  base::file.path(sandbox, "runs")),
    work_folder, recursive = TRUE
  )
  script_path <- base::file.path(work_folder, "session_code.R")
  base::writeLines(code_lines, script_path)
  home_folder <- base::setwd(work_folder)
  base::on.exit(base::setwd(home_folder))
  started_at <- base::Sys.time()
  console_lines <- base::suppressWarnings(base::system2(
    base::file.path(base::R.home("bin"), "Rscript"),
    base::c("--vanilla", "session_code.R"), stdout = TRUE, stderr = TRUE
  ))
  exit_code <- base::attr(console_lines, "status")
  exit_code <- if (base::is.null(exit_code)) 0L else exit_code
  base::message(
    "[end to end] ", folder_name, ": exit code ", exit_code, ", ",
    base::round(base::as.numeric(base::Sys.time() - started_at,
                                 units = "secs"), 1), " seconds"
  )
  base::list(
    exit_code = exit_code, console_lines = console_lines,
    folder = work_folder, last_lines = base::paste(
      utils::tail(console_lines, 6), collapse = "\n")
  )
}

#' R code blocks of a Markdown file, in order, leaving out package installs
#' @noRd
read_code_blocks <- function(document_name) {
  document_lines <- base::readLines(
    base::file.path(sandbox, document_name), warn = FALSE)
  fences <- base::grep("^```", document_lines)
  openings <- fences[base::seq(1, base::length(fences), by = 2)]
  closings <- fences[base::seq(2, base::length(fences), by = 2)]
  blocks <- base::Map(function(opening, closing) {
    if (document_lines[opening] != "```r" || closing - opening < 2) {
      return(base::character(0))
    }
    block <- document_lines[(opening + 1):(closing - 1)]
    if (base::any(base::grepl("install.packages", block, fixed = TRUE))) {
      return(base::character(0))
    }
    block
  }, openings, closings)
  base::Filter(base::length, blocks)
}

#' Code of every roxygen example in an R file
#' @noRd
read_documented_examples <- function(file_name) {
  file_lines <- base::readLines(base::file.path(sandbox, file_name))
  is_comment <- base::startsWith(file_lines, "#'")
  inside <- FALSE
  kept <- base::character(0)
  for (i in base::seq_along(file_lines)) {
    if (base::startsWith(file_lines[i], "#' @examples")) {
      inside <- TRUE
    } else if (!is_comment[i] || base::startsWith(file_lines[i], "#' @")) {
      inside <- FALSE
    } else if (inside) {
      kept <- base::c(kept, base::sub("^#' ?", "", file_lines[i]))
    }
  }
  kept
}

#' Names of the functions defined at the top level of an R file
#' @noRd
top_level_functions <- function(file_name) {
  expressions <- base::parse(base::file.path(sandbox, file_name))
  found <- base::lapply(expressions, function(one) {
    if (base::is.call(one) && base::identical(one[[1]], base::as.name("<-")) &&
        base::is.call(one[[3]]) &&
        base::identical(one[[3]][[1]], base::as.name("function"))) {
      base::as.character(one[[2]])
    }
  })
  base::unlist(found)
}

#' Run a file's functions and list those that were never called
#' @noRd
functions_never_called <- function(file_name, entry_code, folder_name) {
  function_names <- top_level_functions(file_name)
  session <- run_in_new_session(base::c(
    base::sprintf("base::source(\"%s\")", file_name),
    base::sprintf("watched <- base::c(%s)", base::paste0(
      "\"", function_names, "\"", collapse = ", ")),
    "calls <- base::new.env()",
    "for (name in watched) local({",
    "  this_name <- name; original <- base::get(this_name, globalenv())",
    "  base::assign(this_name, function(...) {",
    "    base::assign(this_name, TRUE, envir = calls); original(...)",
    "  }, envir = globalenv())",
    "})",
    entry_code,
    "missed <- base::setdiff(watched, base::ls(calls))",
    "base::cat(\"MISSED:\", missed, \"\\n\")"
  ), folder_name)
  testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  missed_line <- base::grep("^MISSED:", session$console_lines, value = TRUE)
  base::trimws(base::sub("^MISSED:", "", missed_line))
}

#' TRUE when a file starts and ends the way a complete JPEG does
#' @noRd
is_whole_jpeg <- function(file_path) {
  file_bytes <- base::readBin(file_path, "raw", base::file.size(file_path))
  base::identical(file_bytes[1:2], base::as.raw(base::c(0xff, 0xd8))) &&
    base::identical(utils::tail(file_bytes, 2),
                    base::as.raw(base::c(0xff, 0xd9)))
}

# The documentation -----------------------------------------------------------

testthat::test_that("hall of shame: the README's first example, new session", {
  # Until December 31, 2026 this stopped with: could not find function "%>%"
  first_example <- read_code_blocks("README.md")[[1]]
  testthat::expect_true(base::any(base::grepl(
    "run_colpocleisis_selective_testing_model()", first_example, fixed = TRUE)))
  testthat::expect_false(base::any(base::grepl("library(", first_example,
                                              fixed = TRUE)))
  session <- run_in_new_session(first_example, "readme_first_example")
  testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  testthat::expect_true(base::any(base::grepl(
    "highest net monetary benefit", session$console_lines)))
})

for (document_name in base::c(
  "README.md", "ONBOARDING.md", "docs/REPRODUCIBILITY_AND_EXTENSION.md",
  "docs/SHARED_SCREENING_STUDY_PLAN.md"
)) {
  testthat::test_that(base::paste("every R example runs:", document_name), {
    blocks <- read_code_blocks(document_name)
    testthat::expect_gt(base::length(blocks), 0)
    session <- run_in_new_session(
      base::unlist(blocks),
      base::gsub("[^A-Za-z]", "_", document_name))
    testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  })
}

testthat::test_that("every documented example of the flowchart model runs", {
  examples <- read_documented_examples("R/flowchart_screening_model.R")
  testthat::expect_equal(base::sum(base::grepl("^# Example ", examples)), 6)
  session <- run_in_new_session(
    base::c("base::source(\"R/flowchart_screening_model.R\")", examples),
    "flowchart_examples")
  testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  # Example 2 says 72 rows
  testthat::expect_true("[1] 72" %in% session$console_lines)
})

testthat::test_that("every documented example of the other two models runs", {
  for (model_file in base::c("colpocleisis_selective_testing_model.R",
                             "shared_preop_screening_model.R")) {
    examples <- read_documented_examples(base::file.path("R", model_file))
    testthat::expect_gte(base::sum(base::grepl("^# Example ", examples)), 3)
    session <- run_in_new_session(
      base::c(base::sprintf("base::source(\"R/%s\")", model_file), examples),
      base::paste0("examples_", model_file))
    testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
    # what the examples say they print is what they print, apart from spaces
    # and the times sign, which is a plain x where R can't draw one
    squeeze <- function(text_lines) {
      base::trimws(base::gsub(
        "[[:space:]]+", " ", base::gsub("\u00d7", "x", text_lines)))
    }
    promised <- base::sub("^#> ?", "", base::grep(
      "^#>", examples, value = TRUE))
    testthat::expect_gt(base::length(promised), 3)
    for (one_line in squeeze(promised)) {
      testthat::expect_true(one_line %in% squeeze(session$console_lines),
                            info = one_line)
    }
  }
})

# The scripts -----------------------------------------------------------------

testthat::test_that("run_example.R prints every part and saves both tables", {
  session <- run_in_new_session("base::source(\"run_example.R\")", "example")
  testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  for (heading in base::c("Strategy Table", "Efficiency Frontier", "Summary",
                          "Assumptions")) {
    testthat::expect_true(base::paste("===", heading, "===") %in%
                            session$console_lines, info = heading)
  }
  saved <- base::list.files(base::file.path(session$folder, "output"),
                            full.names = TRUE)
  testthat::expect_length(saved, 2)
  strategies <- utils::read.csv(base::grep("strategy", saved, value = TRUE))
  frontier <- utils::read.csv(base::grep("frontier", saved, value = TRUE))
  testthat::expect_setequal(strategies$strategy, base::c(
    "no_testing", "selective_tvus", "selective_office_pipelle",
    "selective_concurrent_dnc"))
  testthat::expect_false(base::any(base::duplicated(strategies$strategy)))
  # README: only no testing and ultrasound survive on the frontier
  testthat::expect_setequal(frontier$strategy,
                            base::c("no_testing", "selective_tvus"))
})

testthat::test_that("generate_figures.R saves three whole figures", {
  session <- run_in_new_session("base::source(\"generate_figures.R\")",
                                "figures")
  testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  figure_paths <- base::file.path(session$folder, "output", base::c(
    "figure1_ce_plane.jpeg", "figure2_tornado.jpeg",
    "figure3_threshold.jpeg"))
  testthat::expect_true(base::all(base::file.exists(figure_paths)))
  testthat::expect_true(base::all(base::file.size(figure_paths) > 50000))
  for (figure_path in figure_paths) {
    testthat::expect_true(is_whole_jpeg(figure_path), info = figure_path)
  }
  testthat::expect_length(base::list.files(
    session$folder, "Rplots.pdf", recursive = TRUE), 0)
})

testthat::test_that("the older test scripts pass in a new session", {
  for (script_name in base::c("test_shared_preop_screening_model",
                              "test_20_saboteurs")) {
    session <- run_in_new_session(
      base::sprintf("base::source(\"tests/%s.R\")", script_name), script_name)
    testthat::expect_equal(session$exit_code, 0L, info = session$last_lines)
  }
})

# Every function --------------------------------------------------------------

testthat::test_that("one full run calls every flowchart function", {
  missed <- functions_never_called("R/flowchart_screening_model.R", base::c(
    "made_up <- make_flowchart_screening_inputs(\"illustration\", TRUE)",
    "full_run <- base::do.call(run_flowchart_screening_model, base::c(",
    "  made_up, base::list(cohort_size = 10000, verbose = TRUE)))",
    "base::stopifnot(base::nrow(full_run$comparison) == 144)"
  ), "flowchart_functions")
  testthat::expect_equal(missed, "")
})

testthat::test_that("one full run calls every shared model function", {
  missed <- functions_never_called("R/shared_preop_screening_model.R", base::c(
    "filled <- make_shared_preop_screening_inputs()",
    "filled$prevalence <- base::c(ein = 0.01, cancer = 0.005)",
    "filled$procedures[base::is.na(filled$procedures)] <- 0.5",
    "filled$screening[base::is.na(filled$screening)] <- 0.5",
    "full_run <- run_shared_preop_screening_model(filled$procedures,",
    "  filled$screening, filled$prevalence)",
    "base::stopifnot(base::nrow(full_run) == 18)"
  ), "shared_functions")
  testthat::expect_equal(missed, "")
})

# The numbers, worked out a second way ----------------------------------------

lefort_model <- base::new.env()
base::sys.source(base::file.path(
  sandbox, "colpocleisis_selective_testing_model.R"), lefort_model)
run_lefort <- function(...) base::suppressMessages(
  lefort_model$run_colpocleisis_selective_testing_model(...))

testthat::test_that("LeFort model: costs and healthy years by hand", {
  strategies <- base::as.data.frame(run_lefort()$strategy_table)
  base::rownames(strategies) <- strategies$strategy
  high_risk <- 3000
  cancers <- 3000 * 0.0056
  healthy <- 3000 - cancers
  all_cancers <- cancers + 7000 * 0.0022
  found_anyway <- all_cancers * 0.10
  open_to_gain <- cancers * 0.90
  adequate <- 1 - 0.291
  gain <- base::c(
    no_testing = 0, selective_tvus = open_to_gain * 0.941,
    selective_office_pipelle = open_to_gain * (adequate + 0.291 * 0.5 * 0.88),
    selective_concurrent_dnc = open_to_gain * 0.88)
  testing <- base::c(
    0, high_risk * 125.23 + (cancers * 0.941 + healthy * 0.332) * 172.55,
    high_risk * 172.55 + healthy * adequate * 0.02 * 172.55 +
      high_risk * 0.291 * 0.5 * 2310, high_risk * 800)
  by_hand <- testing + (all_cancers - found_anyway - gain) * 20000
  credit <- base::c(1, 1, 1, 0.5)
  ordered <- strategies[base::names(gain), ]
  testthat::expect_equal(ordered$total_cost, base::unname(by_hand))
  testthat::expect_equal(ordered$qaly_gained,
                         base::unname((found_anyway + gain * credit) * 0.10))
})

testthat::test_that("LeFort model: the README's 0.72% tipping point holds", {
  best_plan <- function(prevalence) run_lefort(
    high_risk_prevalence = prevalence)$strategy_table$strategy[1]
  testthat::expect_equal(best_plan(0.0056), "no_testing")
  testthat::expect_equal(best_plan(0.0071), "no_testing")
  testthat::expect_equal(best_plan(0.0073), "selective_tvus")
})

testthat::test_that("LeFort model: saved tables equal the returned ones", {
  save_folder <- base::file.path(sandbox, "new_folder", "inside")
  saved_run <- run_lefort(save_csv = TRUE, output_dir = save_folder)
  for (part in base::c("strategy", "frontier")) {
    from_file <- utils::read.csv(saved_run[[base::paste0(part, "_csv_path")]])
    returned <- base::as.data.frame(
      saved_run[[base::paste0(part, "_table")]])
    testthat::expect_equal(from_file$total_cost, returned$total_cost)
    testthat::expect_equal(from_file$strategy, returned$strategy)
  }
  # without save_csv nothing is written
  files_before <- base::list.files(sandbox, recursive = TRUE)
  quiet_run <- run_lefort(output_dir = base::file.path(sandbox, "unused"))
  testthat::expect_equal(base::list.files(sandbox, recursive = TRUE),
                         files_before)
  testthat::expect_true(base::is.na(quiet_run$strategy_csv_path))
})

shared_model <- base::new.env()
base::sys.source(base::file.path(
  sandbox, "R", "shared_preop_screening_model.R"), shared_model)

testthat::test_that("shared model: one row by hand (MADE-UP numbers)", {
  filled <- base::suppressMessages(
    shared_model$make_shared_preop_screening_inputs())
  filled$prevalence <- base::c(ein = 0.02, cancer = 0.01)
  downstream <- base::c(
    post_detection_prob = 0.6, cost_pre = 4000, cost_post = 9000,
    cost_missed = 14000, qaly_pre = -0.01, qaly_post = -0.04,
    qaly_missed = -0.09)
  for (name in base::names(downstream)) {
    filled$procedures[[name]] <- downstream[[name]]
  }
  pathway <- base::c(
    sensitivity_ein = 0.7, sensitivity_cancer = 0.8, specificity = 0.9,
    testing_cost = 100, positive_followup_cost = 300,
    false_positive_cost = 250, testing_qaly_loss = 0.0001,
    false_positive_qaly_loss = 0.002)
  tested <- filled$screening$strategy != "no_screen"
  for (name in base::names(pathway)) {
    filled$screening[[name]][tested] <- pathway[[name]]
  }
  compared <- base::suppressMessages(
    shared_model$run_shared_preop_screening_model(
      filled$procedures, filled$screening, filled$prevalence, 1000, 50000))
  testthat::expect_equal(base::nrow(compared), 18)
  one_row <- compared[compared$procedure == "sch_scp" &
                        compared$strategy == "biopsy_pathway", ]
  found <- 20 * 0.7 + 10 * 0.8
  left <- 30 - found
  alarms <- 970 * 0.1
  testthat::expect_equal(one_row$expected_pre_detections, found)
  testthat::expect_equal(one_row$expected_post_detections, left * 0.6)
  testthat::expect_equal(
    one_row$total_cost, found * (4000 + 300) + left * 0.6 * 9000 +
      left * 0.4 * 14000 + 1000 * 100 + alarms * 250)
  testthat::expect_equal(
    one_row$total_qaly, found * -0.01 + left * 0.6 * -0.04 +
      left * 0.4 * -0.09 - 1000 * 0.0001 - alarms * 0.002)
})

flowchart_model <- base::new.env()
base::sys.source(base::file.path(
  sandbox, "R", "flowchart_screening_model.R"), flowchart_model)

#' Payments for one woman, written apart from the model's own code
#' @noRd
payments_by_hand <- function(plan, operation_row, group_row, tests, prices,
                             completion_share) {
  share <- base::c(ein = group_row$prevalence_ein,
                   cancer = group_row$prevalence_cancer)
  share <- base::c(share, healthy = 1 - base::sum(share))
  positive <- function(test_name) base::c(
    tests[[base::paste0(test_name, "_sensitivity_ein")]],
    tests[[base::paste0(test_name, "_sensitivity_cancer")]],
    1 - tests[[base::paste0(test_name, "_specificity")]])
  biopsied <- base::switch(plan, no_testing = 0,
                           ultrasound_first = positive("ultrasound"), 1) * share
  scoped <- biopsied * tests$biopsy_inadequate_rate *
    tests$inadequate_hysteroscopy_share
  flagged <- biopsied * (1 - tests$biopsy_inadequate_rate) *
    positive("biopsy") + scoped * positive("hysteroscopy")
  ultrasounds <- plan %in% base::c("ultrasound_first",
                                   "ultrasound_and_biopsy_all")
  before <- ultrasounds * prices$ultrasound_cost +
    base::sum(biopsied) * prices$office_biopsy_cost +
    base::sum(scoped) * prices$hysteroscopy_dc_cost +
    flagged[[3]] * prices$false_alarm_cost +
    flagged[[1]] * operation_row$changed_plan_ein_cost +
    flagged[[2]] * operation_row$changed_plan_cancer_cost
  late_ein <- (share[[1]] - flagged[[1]]) * operation_row$ein_found_after_share
  late_cancer <- (share[[2]] - flagged[[2]]) *
    operation_row$cancer_found_after_share
  before + (late_ein + late_cancer) * (operation_row$evaluation_after_cost +
                                         operation_row$oncology_visit_cost) +
    late_ein * completion_share * operation_row$completion_after_ein_cost +
    late_cancer * operation_row$cancer_after_cost
}

testthat::test_that("flowchart model: all 144 rows by hand (MADE-UP numbers)", {
  made_up <- flowchart_model$make_flowchart_screening_inputs(
    "illustration", FALSE)
  compared <- base::as.data.frame(base::do.call(
    flowchart_model$run_flowchart_screening_model,
    base::c(made_up, base::list(cohort_size = 5000, verbose = FALSE))
  )$comparison)
  by_hand <- base::vapply(base::seq_len(base::nrow(compared)), function(i) {
    operation_row <- made_up$operations[
      made_up$operations$operation == compared$operation[i], ]
    group_row <- made_up$menopause_groups[
      made_up$menopause_groups$menopause_group ==
        compared$menopause_group[i], ]
    everyone <- base::as.numeric(operation_row$organ_left != "nothing")
    completion_share <- base::switch(
      compared$completion_scenario[i], no_one = 0, everyone = everyone,
      main_case = operation_row$completion_share_ein)
    5000 * payments_by_hand(compared$plan[i], operation_row, group_row,
                            made_up$test_performance, made_up$unit_costs,
                            completion_share)
  }, base::numeric(1))
  testthat::expect_length(by_hand, 144)
  testthat::expect_equal(compared$total_payments, by_hand)
})

testthat::test_that("LeFort model: the frontier drops the right plans", {
  # MADE-UP numbers: no cost for a late cancer, no false alarms, so a plan's
  # price per cancer found is its cost divided by its sensitivity
  frontier_with <- function(ultrasound_cost, biopsy_cost) run_lefort(
    delayed_cancer_cost = 0, baseline_capture = 0,
    tvus_sensitivity = 0.2, tvus_specificity = 1,
    tvus_cost = ultrasound_cost, tvus_abnormal_workup_cost = 0,
    pipelle_conditional_sensitivity = 0.5, pipelle_conditional_specificity = 1,
    pipelle_inadequate_rate = 0, pipelle_cost = biopsy_cost,
    concurrent_dnc_sensitivity = 1, concurrent_dnc_incremental_cost = 800,
    concurrent_dnc_effective_detection_credit = 1)$frontier_table
  # 500, 600 and 800 per unit found: each step costs more, so all stay
  rising <- frontier_with(100, 300)
  testthat::expect_equal(rising$strategy, base::c(
    "no_testing", "selective_tvus", "selective_office_pipelle",
    "selective_concurrent_dnc"))
  testthat::expect_true(base::all(base::diff(rising$sequential_icer[-1]) > 0))
  # 2,000 and 1,400 per unit found, against 800 for the last: both drop out
  falling <- frontier_with(400, 700)
  testthat::expect_equal(falling$strategy, base::c(
    "no_testing", "selective_concurrent_dnc"))
  testthat::expect_equal(
    falling$sequential_icer[2], 3000 * 800 / (3000 * 0.0056 * 0.10))
})

testthat::test_that("LeFort model: wrong inputs stop the run", {
  testthat::expect_error(run_lefort(tvus_sensitivity = 1.2), "between 0 and 1")
  testthat::expect_error(run_lefort(baseline_capture = NA), "between 0 and 1")
  testthat::expect_error(run_lefort(tvus_cost = -1), "non-negative")
  testthat::expect_error(run_lefort(surgery_count = 0), "positive")
  testthat::expect_error(run_lefort(
    high_risk_prevalence = 0.001, low_risk_prevalence = 0.002), "must be >=")
})

testthat::test_that("blank inputs stop both screening models", {
  blank_flowchart <- flowchart_model$make_flowchart_screening_inputs(
    "blank", FALSE)
  testthat::expect_error(base::do.call(
    flowchart_model$run_flowchart_screening_model,
    base::c(blank_flowchart, base::list(verbose = FALSE))), "blank")
  blank_shared <- base::suppressMessages(
    shared_model$make_shared_preop_screening_inputs())
  testthat::expect_error(base::suppressMessages(
    shared_model$run_shared_preop_screening_model(
      blank_shared$procedures, blank_shared$screening,
      blank_shared$prevalence)), "Unpopulated")
})

testthat::test_that("the same inputs give the same answer twice", {
  testthat::expect_identical(run_lefort()$strategy_table,
                             run_lefort()$strategy_table)
})

base::unlink(sandbox, recursive = TRUE)
