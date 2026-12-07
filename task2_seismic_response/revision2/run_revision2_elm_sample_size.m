function results = run_revision2_elm_sample_size(output_dir, sizes, max_cases)
%RUN_REVISION2_ELM_SAMPLE_SIZE Fixed-configuration development-size study.
% For each outer split/case, reuse its development-selected hyperparameters
% and vary only the count of development realizations. The 90-case outer
% test set remains untouched and identical across size levels.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root=setup_task2(); cfg=task2_config(root);
if nargin<1||isempty(output_dir)
    output_dir=fullfile('E:','University','My Thesis','Flac model', ...
        'Data','Task2_Revision2_20261205');
end
if nargin<2||isempty(sizes), sizes=[60 120 180 210]; end
if nargin<3||isempty(max_cases), max_cases=inf; end
base=readtable(fullfile(output_dir,'elm_nested_repeated_metrics.csv'));
base=base(1:min(height(base),max_cases),:);
D=load(fullfile(output_dir,'task2_consolidated_dataset.mat'),'dataset');
F=load(fullfile(output_dir,'task2_failure_database.mat'),'failure_data');
csv_file=fullfile(output_dir,'elm_sample_size_metrics.csv');
if isfile(csv_file), results=readtable(csv_file); else, results=table(); end
for ib=1:height(base)
    seed=base.seed(ib); p=base.point(ib); r=base.response(ib);
    rng(seed,'twister'); ids=randperm(cfg.num_realizations);
    split=struct('development_ids',sort(ids(1:210))', ...
        'test_ids',sort(ids(211:300))');
    data=prepare_case_dataset(D.dataset,F.failure_data,split,p,r);
    rng(seed+15000,'twister'); order=split.development_ids(randperm(210));
    for ndev=sizes(:)'
        if ~isempty(results) && any(results.seed==seed & ...
                results.point==p & results.response==r & ...
                results.development_count==ndev)
            continue;
        end
        keep_ids=order(1:ndev);
        keep=ismember(data.development_sim_ids,keep_ids);
        [Xdev,ydev,reduced]=reduce_pga_per_template( ...
            data.X_development(keep,:),data.y_development(keep), ...
            cfg.production.max_pga_per_template);
        [Xd,sx]=fit_mapminmax_scaler(Xdev);
        [yd,sy]=fit_mapminmax_scaler(ydev);
        opts=struct('hidden_neurons',base.hidden_neurons(ib), ...
            'activation',char(base.activation(ib)), ...
            'ridge',base.ridge(ib),'multistart_count',30, ...
            'validation_fraction',0.2);
        sim_ids=data.development_sim_ids(keep);
        [model,selection]=train_elm_multistart(Xd,yd, ...
            sim_ids(reduced),opts,seed+100*p+r+ndev); %#ok<ASGLU>
        Xt=apply_mapminmax_scaler(data.X_test,sx);
        pred=max(0,reverse_mapminmax_scaler(predict_elm(model,Xt),sy));
        m=calculate_regression_metrics(data.y_test,pred);
        row=table(seed,p,r,ndev,m.R2,m.nRMSE,m.nMAE,m.a10, ...
            'VariableNames',{'seed','point','response', ...
            'development_count','R2','nRMSE','nMAE','a10'});
        results=[results;row]; %#ok<AGROW>
        writetable(results,csv_file);
        fprintf('[size] seed %d P%dR%d ndev=%d R2=%.4f\n', ...
            seed,p,r,ndev,m.R2);
    end
end
end
