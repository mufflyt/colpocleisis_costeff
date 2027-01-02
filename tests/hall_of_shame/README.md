# Hall of shame

One small file for every bug this repository has had. Each file is named after
the failure and holds the inputs that showed it. `tests/test_hall_of_shame.R`
runs them all, so a bug that comes back is caught the same minute.

When you fix a bug:

1. Save the inputs that showed it here, in a file named after the failure.
2. Add a test that fails without your fix.
3. Add a row below.

| File | What went wrong | Fixed |
|---|---|---|
| `pipelle_followup_cost_left_out_known_cancers.csv` | The cost of following up inadequate samples left out women whose cancer would have been found anyway | April 2026 |
| `frontier_flag_was_a_list_not_true_or_false.csv` | A column meant to be true or false was a list, which stopped the filter after it | April 2026 |
| `frontier_table_kept_columns_from_before.csv` | The frontier table carried over columns worked out against no testing | April 2026 |
| `zero_threshold_was_accepted.csv` | A willingness to pay of $0 was let through | April 2026 |
| `higher_risk_rate_below_lower_risk_rate.csv` | Higher-risk women could be given a lower cancer rate than the others | April 2026 |
| `threshold_printed_as_1e05.csv` | $100,000 was printed as $1e+05 | 2026 |
| (in `tests/test_end_to_end.R`) | The README's first example stopped in a new R session: no function `%>%` | December 2026 |
