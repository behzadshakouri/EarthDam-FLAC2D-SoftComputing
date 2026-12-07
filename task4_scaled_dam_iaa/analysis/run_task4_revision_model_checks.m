function report=run_task4_revision_model_checks(includeSingleOutput)
%RUN_TASK4_REVISION_MODEL_CHECKS Matched analyses requested during review.
% Results are revision diagnostics and do not replace the validated production run.
if nargin<1,includeSingleOutput=true;end
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;cfg=task4_config(root);
s=load(fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat'),'dataset');d=s.dataset;
p=load(fullfile(cfg.results_dir,'scale_aware','production','pointwise_fmrvr_split1.mat'),'splitOne');split=p.splitOne;
required=["density_core" "density_shell" "density_filter" "density_drainage" ...
    "modulus_core" "modulus_shell" "modulus_drainage" "modulus_alluvium" ...
    "poisson_core" "cohesion_core" "friction_shell" "friction_filter" ...
    "friction_drainage" "friction_alluvium" "water_level_m" "running_PGA_g" "scale_factor"];
[ok,columns]=ismember(required,string(d.feature_names));assert(all(ok));
X=double(d.X(:,columns));Y=double(d.Y);mask=logical(d.admissible);recordId=double(d.record_id);
scale=double(d.scale_factor);time=double(d.time_s);recordScale=double(d.metadata.scale_factor);
out=fullfile(root,'results','revision_20261201');if ~exist(out,'dir'),mkdir(out);end
options=struct('output_rank',7,'center_count',80,'width_factors',[.2 .4 .8 1.6], ...
    'max_iterations',500,'tolerance',.03,'seed',20260928, ...
    'target_transform',"log1p",'scale_normalize',false,'scale_column',17);

% A deliberately simple stage-scale polynomial gives the reviewer-requested
% low-information reference without introducing a second tuning study.
[baselineMetrics,baselineSummary]=run_baseline(X,Y,mask,recordId,split,d);
writetable(baselineMetrics,fullfile(out,'revision_stage_scale_baseline_per_output.csv'));
writetable(baselineSummary,fullfile(out,'revision_stage_scale_baseline_summary.csv'));

% Leave each scale entirely outside model fitting. These are transfer tests,
% distinct from the scale-stratified interpolation estimates in the paper.
[losoMetrics,losoSummary]=run_loso(X,Y,mask,recordId,scale,recordScale,options,d);
writetable(losoMetrics,fullfile(out,'revision_loso_per_output.csv'));
writetable(losoSummary,fullfile(out,'revision_loso_summary.csv'));

% Elapsed time is added to the otherwise unchanged 17-predictor contract.
[timeMetrics,timeSummary]=run_time_sensitivity(X,Y,mask,recordId,time,split,options,d);
writetable(timeMetrics,fullfile(out,'revision_elapsed_time_per_output.csv'));
writetable(timeSummary,fullfile(out,'revision_elapsed_time_summary.csv'));

singleMetrics=table;singleSummary=table;
if includeSingleOutput
    [singleMetrics,singleSummary]=run_single_output(X,Y,mask,recordId,split,options,d);
    writetable(singleMetrics,fullfile(out,'revision_single_output_fmrvr_per_output.csv'));
    writetable(singleSummary,fullfile(out,'revision_single_output_fmrvr_summary.csv'));
end
report=struct('baseline_metrics',baselineMetrics,'baseline_summary',baselineSummary, ...
    'loso_metrics',losoMetrics,'loso_summary',losoSummary, ...
    'time_metrics',timeMetrics,'time_summary',timeSummary, ...
    'single_metrics',singleMetrics,'single_summary',singleSummary);
save(fullfile(out,'revision_model_checks.mat'),'report','-v7.3');
disp(baselineSummary);disp(losoSummary);disp(timeSummary);if includeSingleOutput,disp(singleSummary);end
end

function [allMetrics,summary]=run_baseline(X,Y,mask,recordId,split,d)
dev=ismember(recordId,double(split.development_records));test=ismember(recordId,double(split.test_records));
allMetrics=table;
for point=1:10
    cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=dev&safe;testRows=test&safe;
    A=polynomial_basis(X(fitRows,16),X(fitRows,17));B=polynomial_basis(X(testRows,16),X(testRows,17));
    prediction=zeros(nnz(testRows),7);
    for j=1:7
        target=log1p(Y(fitRows,cols(j)));coefficient=A\target;
        prediction(:,j)=max(expm1(B*coefficient),0);
        prediction(:,j)=min(prediction(:,j),max(Y(fitRows,cols(j))));
    end
    prediction=enforce(prediction,recordId(testRows));
    metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);metrics.point(:)=point;
    allMetrics=[allMetrics;metrics]; %#ok<AGROW>
end
summary=summarize(allMetrics,"Stage-scale quadratic baseline");
end

function A=polynomial_basis(pga,scale)
A=[ones(size(pga)) pga scale pga.^2 scale.^2 pga.*scale];
end

function [allMetrics,summary]=run_loso(X,Y,mask,recordId,scale,recordScale,options,d)
allMetrics=table;summary=table;
for held=unique(recordScale(:))'
    devRecords=find(recordScale~=held);testRecords=find(recordScale==held);
    dev=ismember(recordId,devRecords);test=ismember(recordId,testRecords);oneScale=table;
    started=tic;
    for point=1:10
        cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=dev&safe;testRows=test&safe;
        options.seed=20261201+round(100*held)+point;model=fit_task4_pointwise_fmrvr(X(fitRows,:),Y(fitRows,cols),options);
        prediction=predict_task4_fmrvr_peak(model,X(testRows,:));prediction=enforce(prediction,recordId(testRows));
        metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);
        metrics.point(:)=point;metrics.held_scale(:)=held;oneScale=[oneScale;metrics]; %#ok<AGROW>
        fprintf('LOSO scale %.2f point %d/10 complete.\n',held,point);
    end
    allMetrics=[allMetrics;oneScale];usable=~oneScale.constant;
    summary=[summary;table(held,numel(testRecords),mean(oneScale.R2(usable)), ...
        median(oneScale.R2(usable)),mean(oneScale.nRMSE(usable)),mean(oneScale.nMAE(usable)),toc(started), ...
        'VariableNames',{'held_scale','test_records','mean_R2','median_R2','mean_nRMSE','mean_nMAE','training_and_prediction_s'})]; %#ok<AGROW>
    writetable(allMetrics,fullfile(fileparts(mfilename('fullpath')),'..','results','revision_20261201','revision_loso_checkpoint.csv'));
end
end

function [allMetrics,summary]=run_time_sensitivity(X,Y,mask,recordId,time,split,options,d)
dev=ismember(recordId,double(split.development_records));test=ismember(recordId,double(split.test_records));
Xtime=[X time];options.scale_column=17;allMetrics=table;started=tic;
for point=1:10
    cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=dev&safe;testRows=test&safe;
    options.seed=20261300+point;model=fit_task4_pointwise_fmrvr(Xtime(fitRows,:),Y(fitRows,cols),options);
    prediction=predict_task4_fmrvr_peak(model,Xtime(testRows,:));prediction=enforce(prediction,recordId(testRows));
    metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);metrics.point(:)=point;
    allMetrics=[allMetrics;metrics];fprintf('Elapsed-time sensitivity point %d/10 complete.\n',point); %#ok<AGROW>
end
summary=summarize(allMetrics,"FMRVR with elapsed time");summary.runtime_s(:)=toc(started);
end

function [allMetrics,summary]=run_single_output(X,Y,mask,recordId,split,options,d)
dev=ismember(recordId,double(split.development_records));test=ismember(recordId,double(split.test_records));
allMetrics=table;started=tic;
for point=1:10
    cols=(point-1)*7+(1:7);jointSafe=all(mask(:,cols),2);fitRows=dev&jointSafe;testRows=test&jointSafe;
    prediction=zeros(nnz(testRows),7);
    for j=1:7
        one=options;one.output_rank=1;one.seed=20261400+100*point;
        model=fit_task4_pointwise_fmrvr(X(fitRows,:),Y(fitRows,cols(j)),one);
        prediction(:,j)=predict_task4_fmrvr_peak(model,X(testRows,:));
    end
    prediction=enforce(prediction,recordId(testRows));
    metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);metrics.point(:)=point;
    allMetrics=[allMetrics;metrics];fprintf('Single-output FMRVR point %d/10 complete.\n',point); %#ok<AGROW>
end
summary=summarize(allMetrics,"Matched single-output FMRVR");summary.runtime_s(:)=toc(started);
end

function summary=summarize(metrics,name)
usable=~metrics.constant;summary=table(string(name),sum(usable),mean(metrics.R2(usable)), ...
    median(metrics.R2(usable)),mean(metrics.nRMSE(usable)),mean(metrics.nMAE(usable)), ...
    sum(metrics.R2(usable)>=.8),'VariableNames',{'method','outputs','mean_R2', ...
    'median_R2','mean_nRMSE','mean_nMAE','outputs_R2_ge_08'});
end

function Y=enforce(Y,ids)
Y=max(Y,0);for id=unique(ids(:))',rows=find(ids==id);Y(rows,:)=cummax(Y(rows,:),1);end
end

function metrics=metric_rows(observed,predicted,cols,dictionary)
n=size(observed,2);R2=nan(n,1);nRMSE=R2;nMAE=R2;constant=false(n,1);
for j=1:n
    y=observed(:,j);q=predicted(:,j);finite=isfinite(y)&isfinite(q);y=y(finite);q=q(finite);
    if isempty(y),constant(j)=true;continue;end
    span=max(y)-min(y);constant(j)=span<=max(1e-12,1e-10*max(abs(y)));
    R2(j)=1-sum((y-q).^2)/max(sum((y-mean(y)).^2),eps);
    nRMSE(j)=sqrt(mean((y-q).^2))/max(span,eps);nMAE(j)=mean(abs(y-q))/max(span,eps);
end
metrics=table(cols(:),string({dictionary(cols).label})',[dictionary(cols).point]', ...
    [dictionary(cols).response]',R2,nRMSE,nMAE,constant,'VariableNames', ...
    {'output_column','label','point','response','R2','nRMSE','nMAE','constant'});
end
