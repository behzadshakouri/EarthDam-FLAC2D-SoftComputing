# Task 2 Revision 2 supplementary checks

These scripts support the Applied Soft Computing Revision 2 response. They operate on copies of the historical 300-realization, 20-s Task 2 database and do not overwrite the archived production results.

- `build_revision2_data.m` recreates the consolidated data and the production-compatible failure mask in the separate local results directory. `validate_revision2_provenance.m` checks that its admissible held-out row counts match all 70 archived selected-model cases.
- `run_revision2_elm_nested.m` uses three 210/90 realization-level outer partitions (seeds 20261206–20261208). It selects hidden count, activation, and ridge parameter using only a 168/42 partition within development data, then refits on development realizations and evaluates once on each outer test partition. The 67 nonconstant response-location cases are retained. No time-step row from a test realization is used in fitting or tuning.
- `run_revision2_elm_sample_size.m` uses the same outer partitions and test realizations, subsampling 60, 120, 180, and 210 development realizations. It **fixes the hyperparameters chosen using the complete 210-realization development set**, so this is a conditional learning-curve diagnostic, not a nested estimate of optimal performance at each smaller sample size.
- `run_revision2_meta_repeated.m` refits the archived production ABC, ACOR, and IGWO settings on new outer partitions. Those settings were chosen using historical evidence, so these checks describe robustness under resampling of the existing database; they are not a newly acquired external validation set. Initial diagnostic cases are P1R1, P7R5, and P10R4, selected to include one common response and two historically difficult responses. This small case panel cannot establish an overall 67-case method ranking.
- `summarize_revision2_runs.py` generates aggregate and matched-pair CSVs from completed runs. Case-level rows share realization partitions and are correlated. Do not use them as independent replications for a significance test.
- `recover_selected_physical_errors.m` combines archived selected-model normalized RMSE/MAE with the exact held-out target ranges. It checks all 280 method/case test-row counts before reconstructing physical-unit errors. Values inherit the archived CSV rounding and are therefore approximate to its printed precision.

The source data and outputs are held separately at `E:\University\My Thesis\Flac model\Data\Task2_Revision2_20261205`. The manuscript and response files are edited in a separate working-copy folder; previous draft folders remain intact. Manuscript-editing helpers are kept with that working copy, outside this repository.

## Verified outcomes (5 December 2026)

- The development-tuned ELM completed 201 nonconstant case–split fits. Mean
  held-out R2 across the 67 cases was 0.794, 0.799, and 0.808 on the three
  outer partitions; the corresponding mean nRMSE was 0.070, 0.072, and 0.070.
- The conditional sample-size check completed 201 outcomes at each of 60,
  120, 180, and 210 development realizations. Mean R2 was 0.738, 0.784,
  0.798, and 0.801, respectively. These values are not a separately tuned
  learning curve for each smaller development size.
- On the three-case diagnostic panel, each optimizer completed nine matched
  case–split outcomes. Compared with development-tuned ELM, ABC had higher
  R2 in 6/9 (mean delta +0.020), ACOR in 1/9 (mean delta -0.109), and IGWO
  in 6/9 (mean delta +0.061). These are descriptive and do not establish a
  whole-database method ranking or statistical significance.
- The physical-error reconstruction checked all 280 archived method/case
  test-row counts. Three constant-reference cases per method retain undefined
  normalized and physical-error entries; the other 268 records have RMSE and
  MAE in the response's physical units. Values inherit archived CSV rounding.

The exact values and case-level records are in `elm_nested_seed_summary.csv`,
`elm_sample_size_summary.csv`, `optimizer_panel_summary.csv`, and
`selected_physical_errors_reconstructed.csv` in the separate results folder.
