function results = run_revision2_meta_repeated(method, output_dir, outer_seeds, cases)
%RUN_REVISION2_META_REPEATED Refit frozen production optimizers on new splits.
% This is a repeated-resampling robustness check of the historical 300
% simulations. It does not undo the original test-informed hyperparameter
% choice and must not be described as external validation.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root = setup_task2(); cfg = task2_config(root);
method = upper(string(method));
assert(ismember(method,["ELMABC","ELMACOR","ELMIGWO"]));
if nargin < 2 || isempty(output_dir)
    output_dir = fullfile('E:', 'University', 'My Thesis', 'Flac model', ...
        'Data', 'Task2_Revision2_20261205');
end
if nargin < 3 || isempty(outer_seeds), outer_seeds = [20261206 20261207 20261208]; end
if nargin < 4 || isempty(cases)
    cases = [repelem((1:10)',7), repmat((1:7)',10,1)];
end
D = load(fullfile(output_dir,'task2_consolidated_dataset.mat'),'dataset');
F = load(fullfile(output_dir,'task2_failure_database.mat'),'failure_data');
assert(nnz(F.failure_data.failure_detected)==19722, ...
    'The production-compatible detector mask is required.');
csv_file = fullfile(output_dir,sprintf('%s_repeated_metrics.csv',lower(method)));
if isfile(csv_file), results=readtable(csv_file); else, results=table(); end
pcfg = cfg.production;
switch method
    case "ELMABC", opts=pcfg.abc;
    case "ELMACOR", opts=pcfg.acor;
    case "ELMIGWO", opts=pcfg.igwo;
end
eo = cfg.production.elm;
eo.hidden_neurons = opts.hidden_neurons;
for seed = outer_seeds(:)'
    rng(seed,'twister'); ids=randperm(cfg.num_realizations);
    split=struct('development_ids',sort(ids(1:210))', ...
        'test_ids',sort(ids(211:300))');
    for ic=1:size(cases,1)
        p=cases(ic,1); r=cases(ic,2);
        if ~isempty(results) && any(results.seed==seed & ...
                results.point==p & results.response==r)
            fprintf('[resume] %s seed %d P%dR%d\n',method,seed,p,r);
            continue;
        end
        data=prepare_case_dataset(D.dataset,F.failure_data,split,p,r);
        if isempty(data.y_development) || ...
                range(data.y_development)<=eps(max(1,max(abs(data.y_development))))
            fprintf('[constant] %s seed %d P%dR%d\n',method,seed,p,r);
            continue;
        end
        [Xdev,ydev]=reduce_pga_per_template(data.X_development, ...
            data.y_development,pcfg.max_pga_per_template);
        [Xd,sx]=fit_mapminmax_scaler(Xdev);
        [yd,sy]=fit_mapminmax_scaler(ydev);
        Xt=apply_mapminmax_scaler(data.X_test,sx);
        rng(seed+100*p+r,'twister');
        nfit=min(size(Xd,1),pcfg.max_fit_samples);
        idx=randperm(size(Xd,1),nfit); Xf=Xd(idx,:); yf=yd(idx);
        initial=train_elm(Xf,yf,eo,seed+100*p+r);
        x0=[initial.input_weights(:);initial.bias(:)];
        span=min(pcfg.bound_cap,max(1,pcfg.bound_scale*max(abs(x0))));
        cost=@(x)elm_candidate_cost(x,Xf,yf,eo);
        t=tic;
        [x,history]=optimize_elm_weights(method,x0,-span,span,cost,opts); %#ok<ASGLU>
        train_s=toc(t);
        model=elm_candidate_model(x,Xd,yd,eo);
        pred=max(0,reverse_mapminmax_scaler(predict_elm(model,Xt),sy));
        m=calculate_regression_metrics(data.y_test,pred);
        delta=double(data.y_test)-double(pred);
        rmse=sqrt(mean(delta.^2)); mae=mean(abs(delta));
        row=table(string(method),seed,p,r,eo.hidden_neurons,m.n,m.R2, ...
            m.nRMSE,m.nMAE,m.a10,rmse,mae,train_s, ...
            'VariableNames',{'method','seed','point','response', ...
            'hidden_neurons','n_test','R2','nRMSE','nMAE','a10', ...
            'RMSE','MAE','train_s'});
        results=[results;row]; %#ok<AGROW>
        writetable(results,csv_file);
        fprintf('[done] %s seed %d P%dR%d R2=%.4f %.1fs\n', ...
            method,seed,p,r,m.R2,train_s);
    end
end
end
