# The LeFort model now lives in R/colpocleisis_selective_testing_model.R.
#
# This file stays so that the line in the README, the onboarding notes and
# older scripts still works:
#   base::source("colpocleisis_selective_testing_model.R")
# It looks for the R folder beside itself, then in the working folder, and
# loads the model wherever this file was being loaded.
(function(load_into) {
  sourced_paths <- base::unlist(base::lapply(base::sys.frames(), function(one) {
    base::c(one$ofile, if (base::is.character(one$file)) one$file)
  }))
  model_paths <- base::file.path(
    base::c(base::rev(base::dirname(sourced_paths)), "."),
    "R", "colpocleisis_selective_testing_model.R"
  )
  model_paths <- model_paths[base::file.exists(model_paths)]
  if (base::length(model_paths) == 0) {
    base::stop("Can't find R/colpocleisis_selective_testing_model.R. Run this ",
               "from the repository root.", call. = FALSE)
  }
  needed <- base::c("assertthat", "dplyr", "purrr", "readr", "rlang", "tibble")
  missing_packages <- needed[
    !base::vapply(needed, base::requireNamespace, base::logical(1),
                  quietly = TRUE)
  ]
  if (base::length(missing_packages) > 0) {
    base::stop("Install these packages first: install.packages(c(",
               base::paste0('"', missing_packages, '"', collapse = ", "), "))",
               call. = FALSE)
  }
  base::sys.source(model_paths[[1]], envir = load_into)
})(base::environment())
