# Style check for every R file, by the rules in .lintr. Stops if any line
# breaks one. From the repository root: Rscript .github/lint.R
r_files <- base::list.files(
  ".", "[.]R$", recursive = TRUE, full.names = TRUE, all.files = TRUE
)
r_files <- base::grep("/renv/|/output/", r_files, value = TRUE, invert = TRUE)
style_problems <- base::do.call(base::c, base::lapply(r_files, lintr::lint))
if (base::length(style_problems) > 0) {
  base::invisible(base::lapply(style_problems, base::print))
  base::stop(base::length(style_problems), " style problems, listed above.")
}
base::message("No style problems in ", base::length(r_files), " R files.")
