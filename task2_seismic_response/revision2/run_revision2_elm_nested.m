function results = run_revision2_elm_nested(output_dir, outer_seeds, cases)
%RUN_REVISION2_ELM_NESTED Additional outer splits with inner-only tuning.
% Results are separate from the published production checkpoints. The 300
% historical simulations were previously inspected, so these are repeated
% resampling checks, not a newly acquired external validation set.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root = setup_task2();
cfg = task2_config(root);
if nargin < 1 || isempty(output_dir)
    output_dir = fullfile('E:', 'University', 'My Thesis', 'Flac model', ...
        'Data', 'Task2_Revision2_20261205');
end
if nargin < 2 || isempty(outer_seeds), outer_seeds = [20261206 20261207 20261208]; end
if nargin < 3 || isempty(cases)
    cases = [repelem((1:10)',7), repmat((1:7)',10,1)];
end
dataset_file = fullfile(output_dir, 'task2_consolidated_dataset.mat');
failure_file = fullfile(output_dir, 'task2_failure_database.mat');
assert(isfile(dataset_file) && isfile(failure_file));
D = load(dataset_file, 'dataset');
F = load(failure_file, 'failure_data');
assert(nnz(F.failure_data.failure_detected) == 19722, ...
    'The production-compatible v4.2 detector mask is required.');
csv_file = fullfile(output_dir, 'elm_nested_repeated_metrics.csv');
if isfile(csv_file)
    results = readtable(csv_file);
else
    results = table();
end
grid = struct('hidden',{},'activation',{},'ridge',{});
for h = [10 20 30]
    for act = {'sigmoid','tanh'}
        for ridge = [1e-6 1e-4 1e-2]
            grid(end+1) = struct('hidden',h,'activation',act{1},'ridge',ridge); %#ok<AGROW>
        end
    end
end
for seed = outer_seeds(:)'
    rng(seed,'twister');
    ids = randperm(cfg.num_realizations);
    split = struct('development_ids',sort(ids(1:210))', ...
        'test_ids',sort(ids(211:300))');
    rng(seed+7919,'twister');
    inner_ids = split.development_ids(randperm(210));
    val_ids = inner_ids(1:42);
    for ic = 1:size(cases,1)
        p = cases(ic,1); r = cases(ic,2);
        if ~isempty(results) && any(results.seed==seed & ...
                results.point==p & results.response==r)
            fprintf('[resume] seed %d P%dR%d\n',seed,p,r);
            continue;
        end
        data = prepare_case_dataset(D.dataset,F.failure_data,split,p,r);
        if isempty(data.y_development) || ...
                range(data.y_development) <= eps(max(1,max(abs(data.y_development))))
            fprintf('[constant] seed %d P%dR%d\n',seed,p,r);
            continue;
        end
        is_val = ismember(data.development_sim_ids,val_ids);
        [Xi,yi] = reduce_pga_per_template(data.X_development(~is_val,:), ...
            data.y_development(~is_val),cfg.production.max_pga_per_template);
        [Xis,sx] = fit_mapminmax_scaler(Xi);
        [yis,sy] = fit_mapminmax_scaler(yi);
        Xv = apply_mapminmax_scaler(data.X_development(is_val,:),sx);
        yv = data.y_development(is_val);
        scores = inf(numel(grid),1);
        for g = 1:numel(grid)
            opts = struct('hidden_neurons',grid(g).hidden, ...
                'activation',grid(g).activation,'ridge',grid(g).ridge);
            for start = 1:5
                model = train_elm(Xis,yis,opts,seed+10000*p+100*r+100*g+start);
                pv = max(0,reverse_mapminmax_scaler(predict_elm(model,Xv),sy));
                score = sqrt(mean((double(pv)-double(yv)).^2));
                scores(g) = min(scores(g),score);
            end
        end
        [inner_rmse,best] = min(scores);
        opts = struct('hidden_neurons',grid(best).hidden, ...
            'activation',grid(best).activation,'ridge',grid(best).ridge, ...
            'multistart_count',30,'validation_fraction',0.2);
        [Xo,yo,keep] = reduce_pga_per_template(data.X_development, ...
            data.y_development,cfg.production.max_pga_per_template);
        [Xos,sxo] = fit_mapminmax_scaler(Xo);
        [yos,syo] = fit_mapminmax_scaler(yo);
        model = train_elm_multistart(Xos,yos, ...
            data.development_sim_ids(keep),opts,seed+100*p+r);
        Xt = apply_mapminmax_scaler(data.X_test,sxo);
        pred = max(0,reverse_mapminmax_scaler(predict_elm(model,Xt),syo));
        m = calculate_regression_metrics(data.y_test,pred);
        delta = double(data.y_test)-double(pred);
        rmse = sqrt(mean(delta.^2)); mae = mean(abs(delta));
        row = table(seed,p,r,opts.hidden_neurons,string(opts.activation), ...
            opts.ridge,inner_rmse,m.n,m.R2,m.nRMSE,m.nMAE,m.a10, ...
            rmse,mae,'VariableNames',{'seed','point','response', ...
            'hidden_neurons','activation','ridge','inner_RMSE', ...
            'n_test','R2','nRMSE','nMAE','a10','RMSE','MAE'});
        results = [results;row]; %#ok<AGROW>
        writetable(results,csv_file);
        fprintf('[done] seed %d P%dR%d h=%d %s ridge=%.1g R2=%.4f\n', ...
            seed,p,r,opts.hidden_neurons,opts.activation,opts.ridge,m.R2);
    end
end
end
