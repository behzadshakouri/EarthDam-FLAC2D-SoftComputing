# Revision 1 reference results

This directory contains the compact evidence for the final 18-predictor Task
4 workflow. The production evaluation uses ten realization-level,
scale-stratified splits with 600 development and 150 held-out simulations per
split. Across the 67 nonconstant outputs, mean R2 is 0.8997 +/- 0.0028, mean
nRMSE is 0.0518, mean nMAE is 0.0344, and an average of 61 outputs exceed R2 =
0.8.

`time_augmented_validation/` contains the repeated-validation summaries and
exact split assignments. The files in this directory document the matched
stage-scale quadratic baseline, matched single-output FMRVR benchmark,
leave-one-scale-out transfer diagnostic, inference timing, input definitions,
and post-processing audits used in the revised analysis.

Run `verify_task4_revision_artifacts` from MATLAB to check the reported values.
The verifier uses the complete private `results/revision_20261201/` tree when
available and otherwise validates this compact package. Raw FLAC2D histories,
trained models, MAT checkpoints, and complete prediction arrays are excluded.
