function report=run_task4_loso_similarity_scaling()
%RUN_TASK4_LOSO_SIMILARITY_SCALING Test dimensionally motivated scale transfer.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;cfg=task4_config(root);
s=load(fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat'),'dataset');d=s.dataset;
required=["density_core" "density_shell" "density_filter" "density_drainage" ...
    "modulus_core" "modulus_shell" "modulus_drainage" "modulus_alluvium" ...
    "poisson_core" "cohesion_core" "friction_shell" "friction_filter" ...
    "friction_drainage" "friction_alluvium" "water_level_m" "running_PGA_g" "scale_factor"];
[ok,columns]=ismember(required,string(d.feature_names));assert(all(ok));X=double(d.X(:,columns));
relativeColumn=find(string(d.record_feature_names)=="relative_water_level",1);recordId=double(d.record_id);
X(:,15)=double(d.record_features(recordId,relativeColumn));time=double(d.time_s);
Y=double(d.Y);mask=logical(d.admissible);scale=double(d.scale_factor);recordScale=double(d.metadata.scale_factor);
out=fullfile(root,'results','revision_20261201');if ~exist(out,'dir'),mkdir(out);end
options=struct('output_rank',7,'center_count',80,'width_factors',[.2 .4 .8 1.6], ...
    'max_iterations',500,'tolerance',.03,'seed',20261240,'target_transform',"log1p", ...
    'scale_normalize',false,'scale_column',17);
variants=["similarity_relative" "similarity_relative_time"];
% R1/R2 are displacements; R3/R4 stresses; R5 pressure; R6/R7 strains.
powers=[2 2 1 1 1 1 1];allMetrics=table;summary=table;
for v=1:numel(variants)
    if v==1,Xv=X;else,Xv=[X time];end
    for held=unique(recordScale(:))'
        dev=ismember(recordId,find(recordScale~=held));test=ismember(recordId,find(recordScale==held));
        oneScale=table;started=tic;
        for point=1:10
            cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=dev&safe;testRows=test&safe;
            normalized=Y(fitRows,cols)./(scale(fitRows).^powers);
            options.seed=20261240+100*v+round(10*held)+point;
            model=fit_task4_pointwise_fmrvr(Xv(fitRows,:),normalized,options);
            prediction=predict_task4_fmrvr_peak(model,Xv(testRows,:)).*(scale(testRows).^powers);
            prediction=enforce(prediction,recordId(testRows));
            metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);
            metrics.point(:)=point;metrics.held_scale(:)=held;metrics.variant(:)=variants(v);
            oneScale=[oneScale;metrics]; %#ok<AGROW>
            fprintf('%s, held scale %.2f, point %d/10 complete.\n',variants(v),held,point);
        end
        allMetrics=[allMetrics;oneScale];usable=~oneScale.constant;
        summary=[summary;table(variants(v),held,numel(unique(recordId(test))),mean(oneScale.R2(usable)), ...
            median(oneScale.R2(usable)),mean(oneScale.nRMSE(usable)),mean(oneScale.nMAE(usable)), ...
            sum(oneScale.R2(usable)>0),toc(started),'VariableNames',{'variant','held_scale','test_records', ...
            'mean_R2','median_R2','mean_nRMSE','mean_nMAE','positive_R2_outputs','runtime_s'})]; %#ok<AGROW>
        writetable(allMetrics,fullfile(out,'revision_loso_similarity_checkpoint.csv'));
        writetable(summary,fullfile(out,'revision_loso_similarity_summary_checkpoint.csv'));
    end
end
writetable(allMetrics,fullfile(out,'revision_loso_similarity_per_output.csv'));
writetable(summary,fullfile(out,'revision_loso_similarity_summary.csv'));
report=struct('metrics',allMetrics,'summary',summary);save(fullfile(out,'revision_loso_similarity.mat'),'report','-v7.3');disp(summary);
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
