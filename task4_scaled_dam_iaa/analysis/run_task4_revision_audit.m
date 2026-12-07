function report=run_task4_revision_audit(useTimeModel)
%RUN_TASK4_REVISION_AUDIT Reviewer-requested diagnostics without model refitting.
% The validated split-1 models and held-out predictions are left unchanged.
% Outputs are written to a revision-specific directory in the repository.
if nargin<1,useTimeModel=false;end

root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;
cfg=task4_config(root);
dataFile=fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat');
s=load(dataFile,'dataset');d=s.dataset;
if useTimeModel
    modelFile=fullfile(root,'results','revision_20261201','time_augmented_validation', ...
        'split_files','repeat_01.mat');m=load(modelFile,'result');split=m.result;tag="revision_time_";
else
    modelFile=fullfile(cfg.results_dir,'scale_aware','production','pointwise_fmrvr_split1.mat');
    m=load(modelFile,'splitOne');split=m.splitOne;tag="revision_";
end
out=fullfile(root,'results','revision_20261201');if ~exist(out,'dir'),mkdir(out);end

requiredFeatures=["density_core" "density_shell" "density_filter" "density_drainage" ...
    "modulus_core" "modulus_shell" "modulus_drainage" "modulus_alluvium" ...
    "poisson_core" "cohesion_core" "friction_shell" "friction_filter" ...
    "friction_drainage" "friction_alluvium" "water_level_m" ...
    "running_PGA_g" "scale_factor"];
[found,featureColumns]=ismember(requiredFeatures,string(d.feature_names));
assert(all(found),'Required production predictors are missing.');
X=double(d.X(:,featureColumns));if useTimeModel,X=[X double(d.time_s)];end
Y=double(d.Y);mask=logical(d.admissible);
recordId=double(d.record_id);time=double(d.time_s);scale=double(d.scale_factor);
isTest=ismember(recordId,double(split.test_records));

inputDefinitions=build_input_definitions(d);
writetable(inputDefinitions,fullfile(out,tag+'input_definitions.csv'));

scaleGeometry=build_scale_geometry(d.metadata);
writetable(scaleGeometry,fullfile(out,tag+'scale_geometry.csv'));

pgaAudit=build_pga_audit(X,recordId,time,scale);
writetable(pgaAudit,fullfile(out,tag+'running_pga_plateaus.csv'));

support=build_support_audit(mask,recordId,time,scale);
writetable(support,fullfile(out,tag+'support_by_scale_stage_point.csv'));
pgaSupport=build_pga_support_audit(mask,recordId,X(:,16),scale);
writetable(pgaSupport,fullfile(out,tag+'support_by_scale_pga_point.csv'));

[windowMetrics,finalMetrics,ranking]=build_saved_prediction_audit(split,d);
writetable(windowMetrics,fullfile(out,tag+'time_window_metrics_split1.csv'));
writetable(finalMetrics,fullfile(out,tag+'final_stage_metrics_split1.csv'));
writetable(ranking,fullfile(out,tag+'final_stage_ranking_split1.csv'));

[postprocess,capSummary]=build_postprocessing_audit(split,X,Y,mask,recordId,isTest,d);
writetable(postprocess,fullfile(out,tag+'postprocessing_ablation_split1.csv'));
writetable(capSummary,fullfile(out,tag+'cap_exceedance_split1.csv'));

latency=benchmark_latency(split.models,X,recordId,isTest);
writetable(latency,fullfile(out,tag+'inference_latency.csv'));

report=struct('output_directory',out,'input_definitions',inputDefinitions, ...
    'scale_geometry',scaleGeometry,'pga_audit',pgaAudit,'support',support, ...
    'pga_support',pgaSupport, ...
    'window_metrics',windowMetrics,'final_metrics',finalMetrics,'ranking',ranking, ...
    'postprocessing',postprocess,'cap_summary',capSummary,'latency',latency);
save(fullfile(out,tag+'audit.mat'),'report','-v7.3');
disp(inputDefinitions);disp(scaleGeometry);disp(pgaAudit);disp(latency);
end

function t=build_input_definitions(d)
names=string(d.record_feature_names(:));values=double(d.record_features);
distribution=repmat("Truncated normal; correlated Latin hypercube sample",numel(names),1);
zone=["Core";"Shell";"Filter";"Drainage";"Core";"Shell";"Drainage"; ...
    "Alluvium foundation";"Core";"Core";"Shell";"Filter";"Drainage"; ...
    "Alluvium foundation";"Reservoir boundary";"Geometry";"Reservoir boundary"];
units=["kg/m^3";"kg/m^3";"kg/m^3";"kg/m^3";"Pa";"Pa";"Pa";"Pa"; ...
    "-";"Pa";"degree";"degree";"degree";"degree";"m";"-";"-"];
declaredMin=[1300;1400;1300;1400;8e6;40e6;40e6;200e6;.25;10e3;36;27;30;20;nan;.25;.5];
declaredMax=[1800;1900;1900;2000;50e6;200e6;200e6;2000e6;.35;100e3;45;36;40;46;nan;1.5;1.0];
distribution(end-2)="Uniform relative reservoir level from 0.5H to 1.0H";
distribution(end-1)="Discrete prescribed scale";
distribution(end)="Derived water-level-to-dam-height ratio";
t=table(names,zone,units,distribution,declaredMin,declaredMax,min(values,[],1)', ...
    max(values,[],1)',mean(values,1)','VariableNames',{'predictor','zone', ...
    'unit','sampling_definition','declared_min','declared_max','sample_min', ...
    'sample_max','sample_mean'});
end

function t=build_scale_geometry(metadata)
levels=unique(double(metadata.scale_factor));n=numel(levels);
records=zeros(n,1);damHeight=65.92*levels;waterMin=zeros(n,1);waterMax=zeros(n,1);
ratioMin=zeros(n,1);ratioMax=zeros(n,1);
for k=1:n
    rows=double(metadata.scale_factor)==levels(k);records(k)=nnz(rows);
    waterMin(k)=min(double(metadata.water_level_m(rows)));
    waterMax(k)=max(double(metadata.water_level_m(rows)));
    ratioMin(k)=min(double(metadata.relative_water_level(rows)));
    ratioMax(k)=max(double(metadata.relative_water_level(rows)));
end
t=table(levels,records,damHeight,waterMin,waterMax,ratioMin,ratioMax, ...
    'VariableNames',{'scale_factor','records','dam_height_m','water_level_min_m', ...
    'water_level_max_m','water_level_ratio_min','water_level_ratio_max'});
end

function t=build_pga_audit(X,recordId,time,scale)
pga=X(:,16);ids=unique(recordId);n=numel(ids);repeated=zeros(n,1);uniqueCount=zeros(n,1);
longest=zeros(n,1);level=zeros(n,1);
for k=1:n
    rows=find(recordId==ids(k));v=pga(rows);same=abs(diff(v))<=1e-12;
    repeated(k)=sum(same);uniqueCount(k)=numel(unique(v));longest(k)=longest_run(same)+1;
    level(k)=scale(rows(1));
end
t=table(levels_from(level),zeros(numel(unique(level)),1),zeros(numel(unique(level)),1), ...
    zeros(numel(unique(level)),1),zeros(numel(unique(level)),1), ...
    'VariableNames',{'scale_factor','records','mean_repeated_transitions', ...
    'mean_unique_PGA_values','median_longest_plateau_rows'});
for k=1:height(t)
    rows=level==t.scale_factor(k);t.records(k)=nnz(rows);
    t.mean_repeated_transitions(k)=mean(repeated(rows));
    t.mean_unique_PGA_values(k)=mean(uniqueCount(rows));
    t.median_longest_plateau_rows(k)=median(longest(rows));
end
allrow=table(n,mean(repeated),mean(uniqueCount),median(longest), ...
    'VariableNames',{'records','mean_repeated_transitions','mean_unique_PGA_values', ...
    'median_longest_plateau_rows'});
allrow.scale_factor=nan;allrow=movevars(allrow,'scale_factor','Before',1);t=[t;allrow];
end

function value=longest_run(logicalVector)
if isempty(logicalVector)||~any(logicalVector),value=0;return;end
d=diff([false;logicalVector(:);false]);starts=find(d==1);stops=find(d==-1)-1;
value=max(stops-starts+1);
end

function levels=levels_from(x),levels=unique(x);end

function t=build_support_audit(mask,recordId,time,scale)
edges=[0 5 10 15 20.000001];labels=["0-5" "5-10" "10-15" "15-20"];
t=table;
for s=unique(scale(:))'
    for p=1:10
        cols=(p-1)*7+(1:7);safe=all(mask(:,cols),2);
        for w=1:4
            rows=scale==s & time>=edges(w) & time<edges(w+1);
            eligible=rows&safe;
            t=[t;table(s,p,labels(w),numel(unique(recordId(rows))), ...
                numel(unique(recordId(eligible))),nnz(rows),nnz(eligible), ...
                'VariableNames',{'scale_factor','point','time_window_s', ...
                'available_records','eligible_records','available_rows','eligible_rows'})]; %#ok<AGROW>
        end
        finalRows=scale==s & abs(time-20)<=.011;eligible=finalRows&safe;
        t=[t;table(s,p,"final",numel(unique(recordId(finalRows))), ...
            numel(unique(recordId(eligible))),nnz(finalRows),nnz(eligible), ...
            'VariableNames',{'scale_factor','point','time_window_s', ...
            'available_records','eligible_records','available_rows','eligible_rows'})]; %#ok<AGROW>
    end
end
end

function t=build_pga_support_audit(mask,recordId,pga,scale)
edges=[-inf .075 .15 .225 inf];labels=["<=0.075" "0.075-0.150" "0.150-0.225" ">0.225"];
t=table;
for s=unique(scale(:))'
    for p=1:10
        cols=(p-1)*7+(1:7);safe=all(mask(:,cols),2);
        for w=1:4
            rows=scale==s&pga>edges(w)&pga<=edges(w+1);eligible=rows&safe;
            t=[t;table(s,p,labels(w),numel(unique(recordId(rows))), ...
                numel(unique(recordId(eligible))),nnz(rows),nnz(eligible), ...
                'VariableNames',{'scale_factor','point','running_PGA_g', ...
                'available_records','eligible_records','available_rows','eligible_rows'})]; %#ok<AGROW>
        end
    end
end
end

function [windowMetrics,finalMetrics,ranking]=build_saved_prediction_audit(split,d)
windowMetrics=table;finalMetrics=table;ranking=table;
edges=[0 5 10 15 20.000001];labels=["0-5" "5-10" "10-15" "15-20"];
for p=1:10
    obs=double(split.observations{p});pred=double(split.predictions{p});
    ids=double(split.record_ids{p});cols=(p-1)*7+(1:7);
    time=match_saved_rows(d,ids,cols);
    for w=1:4
        rows=time>=edges(w)&time<edges(w+1);
        metrics=metric_rows(obs(rows,:),pred(rows,:),cols,d.output_dictionary);
        metrics.point(:)=p;metrics.time_window_s(:)=labels(w);windowMetrics=[windowMetrics;metrics]; %#ok<AGROW>
    end
    finalIndex=false(size(ids));
    for id=unique(ids(:))',r=find(ids==id);finalIndex(r(end))=true;end
    metrics=metric_rows(obs(finalIndex,:),pred(finalIndex,:),cols,d.output_dictionary);
    metrics.point(:)=p;finalMetrics=[finalMetrics;metrics]; %#ok<AGROW>
    o=obs(finalIndex,:);q=pred(finalIndex,:);
    for j=1:7
        rho=corr(o(:,j),q(:,j),'Type','Spearman','Rows','complete');
        threshold=prctile(o(:,j),90);truth=o(:,j)>=threshold;[~,order]=sort(q(:,j),'descend');
        predictedTop=false(size(truth));predictedTop(order(1:max(1,nnz(truth))))=true;
        recall=sum(truth&predictedTop)/max(nnz(truth),1);
        ranking=[ranking;table(cols(j),string(d.output_dictionary(cols(j)).label),p, ...
            string(d.output_dictionary(cols(j)).response),rho,recall,nnz(truth), ...
            'VariableNames',{'output_column','label','point','response', ...
            'spearman_rho','top_decile_recall','top_decile_count'})]; %#ok<AGROW>
    end
end
end

function time=match_saved_rows(d,ids,cols)
safe=all(logical(d.admissible(:,cols)),2);test=ismember(double(d.record_id),unique(ids));
sourceRows=find(safe&test);assert(isequal(double(d.record_id(sourceRows)),ids));
time=double(d.time_s(sourceRows));
end

function [postprocess,capSummary]=build_postprocessing_audit(split,X,Y,mask,recordId,isTest,d)
postprocess=table;capSummary=table;
stages=["raw" "nonnegative" "capped" "cumulative"];
for p=1:10
    cols=(p-1)*7+(1:7);safe=all(mask(:,cols),2);rows=isTest&safe;
    ids=recordId(rows);obs=Y(rows,cols);raw=predict_raw(split.models{p},X(rows,:));
    nonnegative=max(raw,0);capped=min(nonnegative,split.models{p}.target_max);
    cumulative=enforce(capped,ids);predictions={raw,nonnegative,capped,cumulative};
    for k=1:numel(stages)
        metrics=metric_rows(obs,predictions{k},cols,d.output_dictionary);
        usable=~metrics.constant;
        postprocess=[postprocess;table(p,stages(k),mean(metrics.R2(usable)), ...
            mean(metrics.nRMSE(usable)),mean(metrics.nMAE(usable)), ...
            'VariableNames',{'point','stage','mean_R2','mean_nRMSE','mean_nMAE'})]; %#ok<AGROW>
    end
    for j=1:7
        observedOver=sum(obs(:,j)>split.models{p}.target_max(j));
        rawOver=sum(raw(:,j)>split.models{p}.target_max(j));
        final=false(size(ids));for id=unique(ids(:))',r=find(ids==id);final(r(end))=true;end
        signedFinal=mean(cumulative(final,j)-obs(final,j));
        high=obs(final,j)>=prctile(obs(final,j),90);
        highSigned=nan;
        if any(high)
            finalPred=cumulative(final,j);finalObs=obs(final,j);
            highSigned=mean(finalPred(high)-finalObs(high),'omitnan');
        end
        capSummary=[capSummary;table(cols(j),string(d.output_dictionary(cols(j)).label),p, ...
            string(d.output_dictionary(cols(j)).response),observedOver,rawOver, ...
            observedOver/size(obs,1),rawOver/size(raw,1),signedFinal,highSigned, ...
            'VariableNames',{'output_column','label','point','response', ...
            'observed_rows_above_dev_cap','raw_prediction_rows_above_dev_cap', ...
            'observed_fraction_above_dev_cap','raw_fraction_above_dev_cap', ...
            'mean_signed_final_error','mean_signed_upper_decile_final_error'})]; %#ok<AGROW>
    end
end
end

function Y=predict_raw(model,X)
Zx=(double(X)-model.x_location)./model.x_scale;d2=pdist2(Zx,model.centers,'squaredeuclidean');
R=zeros(size(Zx,1),numel(model.widths)*size(model.centers,1));offset=0;
for width=model.widths,n=size(model.centers,1);R(:,offset+(1:n))=exp(-d2/(2*max(width,eps)^2));offset=offset+n;end
Phi=[ones(size(Zx,1),1) Zx Zx.^2 R];latent=Phi(:,model.used)*model.Mu+model.latent_mean;
Ty=latent*model.output_basis';Ty=Ty.*model.y_scale+model.y_location;
switch model.target_transform
    case "log1p",normalized=expm1(Ty).*model.target_scale;
    case "asinh",normalized=sinh(Ty).*model.target_scale;
    otherwise,normalized=Ty;
end
if model.scale_normalize
    scaleValue=double(X(:,model.scale_column));trend=exp(model.scale_intercept).*scaleValue.^model.scale_power;
    Y=normalized.*trend;
else,Y=normalized;end
end

function Y=enforce(Y,ids)
for id=unique(ids(:))',rows=find(ids==id);Y(rows,:)=cummax(Y(rows,:),1);end
end

function metrics=metric_rows(observed,predicted,cols,dictionary)
n=size(observed,2);R2=nan(n,1);nRMSE=R2;nMAE=R2;constant=false(n,1);
for j=1:n
    y=observed(:,j);q=predicted(:,j);finite=isfinite(y)&isfinite(q);y=y(finite);q=q(finite);
    if isempty(y),constant(j)=true;continue;end
    span=max(y)-min(y);
    constant(j)=span<=max(1e-12,1e-10*max(abs(y)));
    R2(j)=1-sum((y-q).^2)/max(sum((y-mean(y)).^2),eps);
    nRMSE(j)=sqrt(mean((y-q).^2))/max(span,eps);nMAE(j)=mean(abs(y-q))/max(span,eps);
end
metrics=table(cols(:),string({dictionary(cols).label})',[dictionary(cols).point]', ...
    string({dictionary(cols).response})',R2,nRMSE,nMAE,constant,'VariableNames', ...
    {'output_column','label','point','response','R2','nRMSE','nMAE','constant'});
end

function latency=benchmark_latency(models,X,recordId,isTest)
testIds=unique(recordId(isTest));oneId=testIds(1);oneRows=recordId==oneId;
batchRows=isTest;warmups=2;repeats=7;
for k=1:warmups,predict_task4_pointwise_fmrvr(models,X(oneRows,:),recordId(oneRows));end
single=zeros(repeats,1);for k=1:repeats,t=tic;predict_task4_pointwise_fmrvr(models,X(oneRows,:),recordId(oneRows));single(k)=toc(t);end
for k=1:2,predict_task4_pointwise_fmrvr(models,X(batchRows,:),recordId(batchRows));end
batch=zeros(5,1);for k=1:5,t=tic;predict_task4_pointwise_fmrvr(models,X(batchRows,:),recordId(batchRows));batch(k)=toc(t);end
latency=table(median(single),prctile(single,25),prctile(single,75),median(batch), ...
    median(batch)/numel(testIds),numel(testIds),100, ...
    "Includes model transforms, inverse target transform, clipping/capping, and cumulative-envelope projection; excludes disk I/O and FLAC2D feature extraction.", ...
    'VariableNames',{'single_record_median_s','single_record_p25_s','single_record_p75_s', ...
    'batch_median_s','batch_amortized_s_per_record','batch_records','rows_per_record','scope'});
end
