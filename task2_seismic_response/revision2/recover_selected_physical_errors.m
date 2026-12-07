function out = recover_selected_physical_errors(output_dir)
%RECOVER_SELECTED_PHYSICAL_ERRORS Convert archived normalized errors to units.
% The selected CSVs preserve nRMSE/nMAE but not physical RMSE/MAE. Their
% normalization denominator is each case's held-out target range. Recover
% those ranges from the exact archived realization split and production
% failure mask, checking every test-row count before multiplication.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root=setup_task2(); cfg=task2_config(root);
if nargin<1||isempty(output_dir)
    output_dir=fullfile('E:','University','My Thesis','Flac model', ...
        'Data','Task2_Revision2_20261205');
end
D=load(fullfile(output_dir,'task2_consolidated_dataset.mat'),'dataset');
F=load(fullfile(output_dir,'task2_failure_database.mat'),'failure_data');
split=create_realization_split(cfg);
methods={'ELM_N030','ELMABC_N015','ELMACOR_N015','ELMIGWO_N005'};
out=table();
for im=1:numel(methods)
    source=fullfile(root,'reference_results','selected_metrics', ...
        [methods{im} '_metrics.csv']);
    archived=readtable(source);
    for i=1:height(archived)
        p=archived.point(i); r=archived.response(i);
        data=prepare_case_dataset(D.dataset,F.failure_data,split,p,r);
        n=numel(data.y_test);
        assert(n==archived.n_test(i), ...
            'Test-row mismatch for %s P%dR%d',methods{im},p,r);
        target_range=range(double(data.y_test));
        if archived.constant_reference(i)
            rmse=NaN; mae=NaN;
        else
            assert(target_range>0 && isfinite(target_range));
            rmse=archived.nRMSE(i)*target_range;
            mae=archived.nMAE(i)*target_range;
        end
        row=table(string(archived.model(i)),p,r,n,target_range, ...
            archived.R2(i),archived.nRMSE(i),archived.nMAE(i),rmse,mae, ...
            'VariableNames',{'model','point','response','n_test', ...
            'target_range','R2','nRMSE','nMAE','RMSE','MAE'});
        out=[out;row]; %#ok<AGROW>
    end
end
assert(height(out)==280);
writetable(out,fullfile(output_dir,'selected_physical_errors_reconstructed.csv'));
fprintf('Reconstructed physical errors for %d archived case-method rows.\n',height(out));
end
