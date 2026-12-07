# Revision 2 analysis and review package

These scripts reproduce supplementary checks for the Applied Soft Computing
Revision 2. They use the original 300 FLAC2D realizations and preserve the
submitted production results. The scripts and their outputs should be reviewed
alongside `DATA_PROVENANCE.md` and `EXPERIMENT_PROTOCOL.md` before use.

## Run order

1. Run `build_revision2_data` and `validate_revision2_provenance` in MATLAB.
   The latter must match every archived selected-model test-row count.
2. Run `recover_selected_physical_errors` to reconstruct case-wise RMSE and
   MAE in response units from the archived normalized metrics and held-out
   response ranges.
3. Run `run_revision2_elm_nested` for three realization-level outer splits.
4. Run `run_revision2_elm_sample_size` for the conditional 60/120/180/210
   development-realization comparison.
5. Run `run_revision2_meta_repeated` for ABC, ACOR, and IGWO on the same
   three outer splits and diagnostic cases P1R1, P7R5, and P10R4.
6. Run `python summarize_revision2_runs.py`, then inspect the case-level and
   aggregate CSVs. Manuscript and response drafting helpers are retained with
   the separate local paper working copy, outside this repository.

The MATLAB functions accept an output-directory argument. With no argument,
they use the authors' local `Task2_Revision2_20261205` results directory. The
three outer split seeds are 20261206, 20261207, and 20261208. The optimizer
panel is deliberately small; its nine case–split outcomes are not a test of
the overall 67-case ranking, and correlated cases must not be used as
independent observations in a significance test.

The manuscript source, reviewer responses, and PDFs are kept outside this
repository in the Revision 2 paper folder. Five compact summary and provenance
CSVs are in `../reference_results/revision2/`; complete case-level rerun files
remain in the separate local results directory.
