function report = verify_task4_revision_artifacts()
%VERIFY_TASK4_REVISION_ARTIFACTS Check compact evidence used in Revision 1.

root = fileparts(mfilename('fullpath'));
resultDir = fullfile(root, 'results', 'revision_20261201');
if ~isfile(fullfile(resultDir, 'time_augmented_validation', ...
        'time_augmented_summary.csv'))
    resultDir = fullfile(root, 'reference_results', 'revision_20261201');
end
validationDir = fullfile(resultDir, 'time_augmented_validation');

required = {
    fullfile(validationDir, 'time_augmented_summary.csv')
    fullfile(validationDir, 'time_augmented_outer_metrics.csv')
    fullfile(validationDir, 'time_augmented_per_output.csv')
    fullfile(validationDir, 'time_augmented_split_assignments.csv')
    fullfile(resultDir, 'revision_time_inference_latency.csv')
    fullfile(resultDir, 'revision_stage_scale_baseline_summary.csv')
    fullfile(resultDir, 'revision_single_output_fmrvr_summary.csv')
    fullfile(resultDir, 'revision_loso_point_invariant_summary.csv')};

for i = 1:numel(required)
    assert(isfile(required{i}), 'Task4:MissingRevisionArtifact', ...
        'Missing revision artifact: %s', required{i});
end

summary = readtable(required{1});
outer = readtable(required{2});
perOutput = readtable(required{3});
assignments = readtable(required{4});
latency = readtable(required{5});
baseline = readtable(required{6});
singleOutput = readtable(required{7});
loso = readtable(required{8});

assert(height(outer) == 10, 'Task4:RevisionSplits', ...
    'Expected ten outer splits.');
assert(numel(unique(perOutput.output_column(perOutput.constant == 0))) == 67, ...
    'Task4:RevisionOutputs', 'Expected 67 nonconstant outputs.');
assert(numel(unique(assignments.record_id)) == 750, ...
    'Task4:RevisionRecords', 'Expected 750 unique records.');
assert(abs(summary.mean_R2 - 0.899655338866648) < 1e-10, ...
    'Task4:RevisionMeanR2', 'Unexpected revision mean R2.');
assert(abs(summary.mean_nRMSE - 0.0518245954324994) < 1e-10, ...
    'Task4:RevisionNRMSE', 'Unexpected revision mean nRMSE.');
assert(abs(latency.single_record_median_s - 0.0280961) < 1e-8, ...
    'Task4:RevisionLatency', 'Unexpected single-record latency.');
assert(abs(baseline.mean_R2 - 0.81505705378011) < 1e-10, ...
    'Task4:RevisionBaseline', 'Unexpected quadratic-baseline result.');
assert(abs(singleOutput.mean_R2 - 0.88220149666552) < 1e-10, ...
    'Task4:RevisionSingleOutput', 'Unexpected single-output result.');
assert(height(loso) == 4 && all(abs(loso.held_scale(:) - [0.25; 0.5; 1; 1.5]) < eps), ...
    'Task4:RevisionLOSO', 'Unexpected leave-one-scale-out summary.');

report = table(summary.mean_R2, summary.sd_R2, summary.mean_nRMSE, ...
    summary.mean_nMAE, summary.mean_outputs_R2_ge_08, ...
    latency.single_record_median_s, latency.batch_amortized_s_per_record, ...
    'VariableNames', {'mean_R2','sd_R2','mean_nRMSE','mean_nMAE', ...
    'outputs_R2_ge_08','single_record_s','batch_s_per_record'});

disp(report);
fprintf('Task 4 revision evidence verified.\n');
end
