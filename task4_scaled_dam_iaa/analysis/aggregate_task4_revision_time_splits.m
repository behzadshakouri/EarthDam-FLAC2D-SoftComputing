function report=aggregate_task4_revision_time_splits(repeats)
%AGGREGATE_TASK4_REVISION_TIME_SPLITS Combine independently executed splits.
if nargin<1,repeats=10;end
root=fileparts(fileparts(mfilename('fullpath')));out=fullfile(root,'results','revision_20261201','time_augmented_validation');
splitDir=fullfile(out,'split_files');outer=table;perOutput=table;perScaleOutput=table;assignments=table;timing=table;
for repeat=1:repeats
    prefix=fullfile(splitDir,sprintf('repeat_%02d',repeat));
    assert(isfile(prefix+".mat"),'Missing split %d.',repeat);s=load(prefix+".mat",'result');r=s.result;
    outer=[outer;r.outer];perOutput=[perOutput;r.metrics]; %#ok<AGROW>
    perScaleOutput=[perScaleOutput;r.scale_metrics];assignments=[assignments;r.assignments]; %#ok<AGROW>
    timing=[timing;table(repeat,r.training_s,'VariableNames',{'repeat','training_s'})]; %#ok<AGROW>
end
summary=table(mean(outer.mean_R2),std(outer.mean_R2),min(outer.mean_R2),max(outer.mean_R2), ...
 mean(outer.median_R2),mean(outer.mean_nRMSE),mean(outer.mean_nMAE),mean(outer.mean_a10), ...
 mean(outer.outputs_R2_ge_07),mean(outer.outputs_R2_ge_08),mean(outer.outputs_R2_ge_09), ...
 'VariableNames',{'mean_R2','sd_R2','minimum_R2','maximum_R2','mean_median_R2', ...
 'mean_nRMSE','mean_nMAE','mean_a10','mean_outputs_R2_ge_07','mean_outputs_R2_ge_08','mean_outputs_R2_ge_09'});
scaleSummary=table;
for scale=unique(perScaleOutput.scale_factor)'
 rows=perScaleOutput(perScaleOutput.scale_factor==scale & ~perScaleOutput.constant,:);
 scaleSummary=[scaleSummary;table(scale,height(rows),mean(rows.R2),median(rows.R2),prctile(rows.R2,10), ...
  prctile(rows.R2,25),mean(rows.nRMSE),mean(rows.nMAE),mean(rows.a10,'omitnan'),mean(rows.R2>=.7), ...
  mean(rows.R2>=.8),'VariableNames',{'scale_factor','output_evaluations','mean_R2','median_R2','p10_R2', ...
  'p25_R2','mean_nRMSE','mean_nMAE','mean_a10','fraction_R2_ge_07','fraction_R2_ge_08'})]; %#ok<AGROW>
end
pointSummary=groupsummary(perOutput(~perOutput.constant,:),"point","mean",["R2" "nRMSE" "nMAE" "a10"]);
responseSummary=groupsummary(perOutput(~perOutput.constant,:),"response","mean",["R2" "nRMSE" "nMAE" "a10"]);
writetable(outer,fullfile(out,'time_augmented_outer_metrics.csv'));
writetable(perOutput,fullfile(out,'time_augmented_per_output.csv'));
writetable(perScaleOutput,fullfile(out,'time_augmented_per_scale_output.csv'));
writetable(assignments,fullfile(out,'time_augmented_split_assignments.csv'));
writetable(timing,fullfile(out,'time_augmented_training.csv'));
writetable(summary,fullfile(out,'time_augmented_summary.csv'));
writetable(scaleSummary,fullfile(out,'time_augmented_scale_summary.csv'));
writetable(pointSummary,fullfile(out,'time_augmented_point_summary.csv'));
writetable(responseSummary,fullfile(out,'time_augmented_response_summary.csv'));
first=load(fullfile(splitDir,'repeat_01.mat'),'result');splitOne=first.result; %#ok<NASGU>
save(fullfile(out,'time_augmented_split1.mat'),'splitOne','-v7.3');
report=struct('summary',summary,'outer',outer,'per_output',perOutput,'per_scale_output',perScaleOutput, ...
 'timing',timing,'scale_summary',scaleSummary,'split_assignments',assignments);
disp(summary);disp(scaleSummary);disp(timing);
end
