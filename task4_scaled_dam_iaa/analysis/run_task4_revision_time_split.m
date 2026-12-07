function result=run_task4_revision_time_split(repeat)
%RUN_TASK4_REVISION_TIME_SPLIT Run one outer split in a fresh MATLAB process.
% Keeping each split in a separate process avoids the native heap growth seen
% when all 100 FMRVR fits are executed in one MATLAB session.
arguments, repeat (1,1) double {mustBeInteger,mustBePositive}, end
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;cfg=task4_config(root);
s=load(fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat'),'dataset');d=s.dataset;
names=["density_core" "density_shell" "density_filter" "density_drainage" ...
 "modulus_core" "modulus_shell" "modulus_drainage" "modulus_alluvium" ...
 "poisson_core" "cohesion_core" "friction_shell" "friction_filter" ...
 "friction_drainage" "friction_alluvium" "water_level_m" "running_PGA_g" "scale_factor"];
[found,colsX]=ismember(names,string(d.feature_names));assert(all(found));
X=[double(d.X(:,colsX)) double(d.time_s)];Y=double(d.Y);mask=logical(d.admissible);
recordId=double(d.record_id);rowScale=double(d.scale_factor);recordScale=double(d.metadata.scale_factor);
seed=20260927+repeat;[development,test]=split_records(recordScale,seed);
isDev=ismember(recordId,development);isTest=ismember(recordId,test);
options=struct('output_rank',7,'center_count',80,'width_factors',[.2 .4 .8 1.6], ...
 'max_iterations',500,'tolerance',.03,'seed',seed,'target_transform',"log1p", ...
 'scale_normalize',false,'scale_column',17,'pga_column',16,'time_column',18);
metrics=table;scaleMetrics=table;predictions=cell(10,1);observations=cell(10,1);
scales=cell(10,1);recordIds=cell(10,1);models=cell(10,1);trainSeconds=0;
retainArtifacts=repeat==1;
out=fullfile(root,'results','revision_20261201','time_augmented_validation','split_files');if ~exist(out,'dir'),mkdir(out);end
prefix=fullfile(out,sprintf('repeat_%02d',repeat));checkpoint=prefix+"_checkpoint.mat";startPoint=1;
if isfile(checkpoint)
    saved=load(checkpoint,'partial');partial=saved.partial;
    metrics=partial.metrics;scaleMetrics=partial.scaleMetrics;models=partial.models;
    predictions=partial.predictions;observations=partial.observations;scales=partial.scales;
    recordIds=partial.recordIds;trainSeconds=partial.trainSeconds;startPoint=partial.last_point+1;
    fprintf('Resuming repeat %d at point %d.\n',repeat,startPoint);
end
for point=startPoint:10
    cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=isDev&safe;testRows=isTest&safe;
    options.seed=seed+100*point;started=tic;
    models{point}=fit_task4_pointwise_fmrvr(X(fitRows,:),Y(fitRows,cols),options);
    trainSeconds=trainSeconds+toc(started);
    q=predict_task4_fmrvr_peak(models{point},X(testRows,:));q=enforce(q,recordId(testRows));y=Y(testRows,cols);
    m=metric_rows(y,q,cols,d.output_dictionary);m.repeat(:)=repeat;metrics=[metrics;m]; %#ok<AGROW>
    for lambda=unique(recordScale(:))'
        at=rowScale(testRows)==lambda;sm=metric_rows(y(at,:),q(at,:),cols,d.output_dictionary);
        sm.repeat(:)=repeat;sm.scale_factor(:)=lambda;scaleMetrics=[scaleMetrics;sm]; %#ok<AGROW>
    end
    if retainArtifacts
        predictions{point}=single(q);observations{point}=single(y);
        scales{point}=rowScale(testRows);recordIds{point}=recordId(testRows);
    else
        models{point}=[];
    end
    partial=struct('last_point',point,'metrics',metrics,'scaleMetrics',scaleMetrics, ...
        'models',{models},'predictions',{predictions},'observations',{observations}, ...
        'scales',{scales},'recordIds',{recordIds},'trainSeconds',trainSeconds);
    save(checkpoint,'partial','-v7.3');
    fprintf('Repeat %d P%d complete: mean R2 %.4f.\n',repeat,point,mean(m.R2(~m.constant)));
end
usable=~metrics.constant;
outer=table(repeat,seed,mean(metrics.R2(usable)),median(metrics.R2(usable)),mean(metrics.nRMSE(usable)), ...
 mean(metrics.nMAE(usable)),mean(metrics.a10(usable),'omitnan'),sum(metrics.R2(usable)>=.7), ...
 sum(metrics.R2(usable)>=.8),sum(metrics.R2(usable)>=.9),'VariableNames',{'repeat','seed','mean_R2', ...
 'median_R2','mean_nRMSE','mean_nMAE','mean_a10','outputs_R2_ge_07','outputs_R2_ge_08','outputs_R2_ge_09'});
partition=repmat("development",numel(recordScale),1);partition(test)="test";
assignments=table(repmat(repeat,numel(recordScale),1),(1:numel(recordScale))',recordScale,partition, ...
 'VariableNames',{'repeat','record_id','scale_factor','partition'});
writetable(outer,prefix+"_outer.csv");writetable(metrics,prefix+"_outputs.csv");
writetable(scaleMetrics,prefix+"_scale_outputs.csv");writetable(assignments,prefix+"_assignments.csv");
result=struct('outer',outer,'metrics',metrics,'scale_metrics',scaleMetrics,'assignments',assignments, ...
 'training_s',trainSeconds,'models',{models},'predictions',{predictions},'observations',{observations}, ...
 'scales',{scales},'record_ids',{recordIds},'development_records',development,'test_records',test, ...
 'feature_names',[names "elapsed_time_s"]);
save(prefix+".mat",'result','-v7.3');disp(outer);
end

function [development,test]=split_records(scale,seed)
rng(seed,'twister');development=[];test=[];
for value=unique(scale(:))'
    ids=find(scale==value);ids=ids(randperm(numel(ids)));n=round(.2*numel(ids));
    test=[test;ids(1:n)];development=[development;ids(n+1:end)]; %#ok<AGROW>
end
development=sort(development);test=sort(test);
end

function q=enforce(q,ids)
for id=unique(ids(:))',rows=find(ids==id);q(rows,:)=cummax(max(q(rows,:),0),1);end
end

function m=metric_rows(y,q,cols,dictionary)
n=size(y,2);R2=nan(n,1);nRMSE=R2;nMAE=R2;a10=R2;constant=false(n,1);
for j=1:n
 span=max(y(:,j))-min(y(:,j));constant(j)=span<=max(1e-12,1e-10*max(abs(y(:,j))));
 R2(j)=1-sum((y(:,j)-q(:,j)).^2)/max(sum((y(:,j)-mean(y(:,j))).^2),eps);
 nRMSE(j)=sqrt(mean((y(:,j)-q(:,j)).^2))/max(span,eps);nMAE(j)=mean(abs(y(:,j)-q(:,j)))/max(span,eps);
 nz=abs(y(:,j))>0;if any(nz),e=max(1e-12,.01*median(abs(y(nz,j))));use=abs(y(:,j))>e;
  if any(use),a10(j)=mean(abs(q(use,j)-y(use,j))./abs(y(use,j))<=.1);end,end
end
m=table(cols(:),string({dictionary(cols).label})',[dictionary(cols).point]',[dictionary(cols).response]', ...
 R2,nRMSE,nMAE,a10,constant,'VariableNames',{'output_column','label','point','response','R2','nRMSE','nMAE','a10','constant'});
end
