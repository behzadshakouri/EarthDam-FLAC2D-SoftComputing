function report=run_task4_loso_point_invariant()
%RUN_TASK4_LOSO_POINT_INVARIANT Test scale-normalized residual transfer.
% Estimate point-response scale powers using development scales only, divide
% the targets by lambda^p, and deliberately omit lambda from the RBF inputs.
% This avoids asking a stationary radial kernel to extrapolate in scale after
% the deterministic scale trend has already been removed.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;cfg=task4_config(root);
s=load(fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat'),'dataset');d=s.dataset;
required=["density_core" "density_shell" "density_filter" "density_drainage" ...
    "modulus_core" "modulus_shell" "modulus_drainage" "modulus_alluvium" ...
    "poisson_core" "cohesion_core" "friction_shell" "friction_filter" ...
    "friction_drainage" "friction_alluvium" "water_level_m" "running_PGA_g" "scale_factor"];
[ok,columns]=ismember(required,string(d.feature_names));assert(all(ok));X=double(d.X(:,columns));
recordId=double(d.record_id);relativeColumn=find(string(d.record_feature_names)=="relative_water_level",1);
X(:,15)=double(d.record_features(recordId,relativeColumn));
X=[X(:,1:16) double(d.time_s)]; % relative water and time; lambda intentionally omitted
Y=double(d.Y);mask=logical(d.admissible);scale=double(d.scale_factor);recordScale=double(d.metadata.scale_factor);
out=fullfile(root,'results','revision_20261201');if ~exist(out,'dir'),mkdir(out);end
options=struct('output_rank',7,'center_count',80,'width_factors',[.2 .4 .8 1.6], ...
    'max_iterations',500,'tolerance',.03,'seed',20261280,'target_transform',"log1p", ...
    'scale_normalize',false,'scale_column',16);
allMetrics=table;summary=table;powerTable=table;
for held=unique(recordScale(:))'
    dev=ismember(recordId,find(recordScale~=held));test=ismember(recordId,find(recordScale==held));
    powers=nan(10,7);
    oneScale=table;started=tic;
    for point=1:10
        cols=(point-1)*7+(1:7);safe=all(mask(:,cols),2);fitRows=dev&safe;testRows=test&safe;
        pointPowers=estimate_powers(Y(:,cols),mask(:,cols),scale,dev);
        powers(point,:)=pointPowers;
        normalized=Y(fitRows,cols)./(scale(fitRows).^pointPowers);
        options.seed=20261280+round(10*held)+point;
        model=fit_task4_pointwise_fmrvr(X(fitRows,:),normalized,options);
        prediction=predict_task4_fmrvr_peak(model,X(testRows,:)).*(scale(testRows).^pointPowers);
        prediction=enforce(prediction,recordId(testRows));
        metrics=metric_rows(Y(testRows,cols),prediction,cols,d.output_dictionary);
        metrics.point(:)=point;metrics.held_scale(:)=held;oneScale=[oneScale;metrics]; %#ok<AGROW>
        fprintf('Invariant point scaling, held %.2f, point %d/10 complete.\n',held,point);
    end
    powerTable=[powerTable;table(repmat(held,70,1),repelem((1:10)',7),repmat((1:7)',10,1),reshape(powers',[],1), ...
        'VariableNames',{'held_scale','point','response','development_power'})]; %#ok<AGROW>
    allMetrics=[allMetrics;oneScale];usable=~oneScale.constant;
    summary=[summary;table(held,numel(unique(recordId(test))),mean(oneScale.R2(usable)), ...
        median(oneScale.R2(usable)),mean(oneScale.nRMSE(usable)),mean(oneScale.nMAE(usable)), ...
        sum(oneScale.R2(usable)>0),toc(started),'VariableNames',{'held_scale','test_records', ...
        'mean_R2','median_R2','mean_nRMSE','mean_nMAE','positive_R2_outputs','runtime_s'})]; %#ok<AGROW>
    writetable(allMetrics,fullfile(out,'revision_loso_point_invariant_checkpoint.csv'));
    writetable(summary,fullfile(out,'revision_loso_point_invariant_summary_checkpoint.csv'));
end
writetable(allMetrics,fullfile(out,'revision_loso_point_invariant_per_output.csv'));
writetable(summary,fullfile(out,'revision_loso_point_invariant_summary.csv'));
writetable(powerTable,fullfile(out,'revision_loso_point_invariant_powers.csv'));
report=struct('metrics',allMetrics,'summary',summary,'powers',powerTable);
save(fullfile(out,'revision_loso_point_invariant.mat'),'report','-v7.3');disp(powerTable);disp(summary);
end

function powers=estimate_powers(Y,mask,scale,development)
powers=zeros(1,7);levels=unique(scale(development));
for response=1:7
    cols=response;medians=nan(numel(levels),1);
    for k=1:numel(levels)
        rows=development&scale==levels(k);values=Y(rows,cols);valid=mask(rows,cols)&isfinite(values)&values>0;
        if any(valid,'all'),medians(k)=median(values(valid));end
    end
    usable=isfinite(medians)&medians>0;
    if nnz(usable)>=2,c=polyfit(log(levels(usable)),log(medians(usable)),1);powers(response)=c(1);end
end
powers=max(min(powers,3),-1);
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
