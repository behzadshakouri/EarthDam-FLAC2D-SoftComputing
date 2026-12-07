function report = validate_revision2_provenance(output_dir)
%VALIDATE_REVISION2_PROVENANCE Match the archived selected-model row counts.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root=setup_task2(); cfg=task2_config(root);
if nargin<1||isempty(output_dir)
    output_dir=fullfile('E:','University','My Thesis','Flac model', ...
        'Data','Task2_Revision2_20261205');
end
F=load(fullfile(output_dir,'task2_failure_database.mat'),'failure_data');
S=load(fullfile(output_dir,'task2_realization_split.mat'),'split');
expected=readtable(fullfile(root,'reference_results','selected_metrics', ...
    'ELMIGWO_N005_metrics.csv'));
rows=[];
for p=1:10
    for r=1:7
        onset=F.failure_data.onset_step(S.split.test_ids,p,r);
        kept=2000*ones(size(onset));
        detected=isfinite(onset);
        kept(detected)=onset(detected)-1;
        actual=sum(kept);
        ix=find(expected.point==p & expected.response==r,1);
        if isempty(ix), continue; end
        rows=[rows; p,r,actual,expected.n_test(ix),actual-expected.n_test(ix)]; %#ok<AGROW>
    end
end
report=array2table(rows,'VariableNames',{'point','response', ...
    'mask_test_rows','archived_model_test_rows','difference'});
writetable(report,fullfile(output_dir,'screening_provenance_70_cases.csv'));
fprintf('Matched %d/%d archived model test-row counts.\n', ...
    sum(report.difference==0),height(report));
assert(all(report.difference==0), ...
    'Fresh screening/database differs from archived selected model rows.');
end
