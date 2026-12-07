# Task 2 Revision 2 experiment provenance

The new reviewer experiments are isolated from the published Task 2
checkpoints and the 5 December manuscript working copy. They use the
historical `Task2Data.mat` and `IAAPGA20sec.mat`, rebuild the 300-realization,
2000-step, 70-channel cumulative response dataset, and write outputs to
`E:\University\My Thesis\Flac model\Data\Task2_Revision2_20261205`.

## Screening database discrepancy found on 5 December 2026

Two archived screening databases have the same filename but different
contents:

| Source | Detected histories | Pre-onset rows | Matches selected-model P1R1 test rows? |
|---|---:|---:|---|
| `Maku_PT2_Data/Data/task2_failure_database.mat` | 19,306 | 21,770,943 | No: 113,722 test rows |
| `Maku_PT2_Data/Revision_codes/EarthDam-FLAC2D-SoftComputing/data/task2_failure_database.mat` | 19,722 | 23,895,101 | Yes: 111,886 test rows |

The current repository detector reproduces the second database. Its settings
match the production workflow, and all 70 per-case held-out row counts match
the archived selected-model CSV exactly (`screening_provenance_70_cases.csv`).
The P1R1 count, for example, is 111,886. The earlier 5 December manuscript
quoted the first database's 19,306 / 21,770,943 counts. The separate
`Working Draft 2026-12-05_ML_Review` now uses the production-compatible
19,722 / 23,895,101 counts; the earlier draft is preserved. Do not combine
metrics from the production-compatible mask with counts from the other archive.

SHA-256 of the production-compatible local MAT is
`7A1CFA9FCC031CCE23B79164775F139B861F70DFAEB241C976B2654CA8485E97`.
SHA-256 of the incompatible archive copy is
`A35AB7ABE90A1AD26C686713AC37F6D8AD48FD10984BBF8A68E9BAADEE9F11AC`.

The ELM rerun uses three new outer 210/90 realization splits, a 168/42
realization inner split for hyperparameter selection, and the production
screening mask. Inner tuning covers 10/20/30 hidden neurons, sigmoid/tanh
activation, and ridge values 1e-6/1e-4/1e-2. Scaling and response reduction
are fitted inside development data. Physical-unit RMSE/MAE are saved with the
normalized metrics. This is repeated resampling of the same historical 300
simulations, not external validation on newly generated simulations.
