# The LeFort model's base case: prints every table and saves two CSV files.
# From the repository root: Rscript run_example.R
base::source("R/colpocleisis_selective_testing_model.R")

strategy_bundle <- run_colpocleisis_selective_testing_model(
  surgery_count = 10000,
  save_csv = TRUE,
  output_dir = "output"
)

base::cat("\n=== Strategy Table ===\n")
base::print(strategy_bundle$strategy_table)

base::cat("\n=== Efficiency Frontier ===\n")
base::print(strategy_bundle$frontier_table)

base::cat("\n=== Summary ===\n")
base::cat(strategy_bundle$summary_sentence, "\n")

base::cat("\n=== Assumptions ===\n")
base::print(strategy_bundle$assumptions)
