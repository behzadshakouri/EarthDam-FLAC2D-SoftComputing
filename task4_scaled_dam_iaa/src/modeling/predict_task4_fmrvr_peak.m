function [Y,support]=predict_task4_fmrvr_peak(model,X)
%PREDICT_TASK4_FMRVR_PEAK Predict one point's seven cumulative envelopes jointly.
X=double(X);
Zx=(X-model.x_location)./model.x_scale;
Phi=local_basis(Zx,model);
latent=Phi(:,model.used)*model.Mu+model.latent_mean;
Ty=latent*model.output_basis';
Ty=Ty.*model.y_scale+model.y_location;
switch model.target_transform
    case "log1p",normalizedY=expm1(Ty).*model.target_scale;
    case "asinh",normalizedY=sinh(Ty).*model.target_scale;
    case "none",normalizedY=Ty;
end
normalizedY=max(normalizedY,0);
if model.scale_normalize
    hasNormalizedCap=isfield(model,'normalized_target_max');
    if hasNormalizedCap
        normalizedY=min(normalizedY,model.normalized_target_max);
    end
    scaleValue=double(X(:,model.scale_column));
    scaleTrend=exp(model.scale_intercept).*scaleValue.^model.scale_power;
    Y=normalizedY.*scaleTrend;
    if ~hasNormalizedCap
        Y=min(Y,model.target_max); % Backward compatibility for older saved models.
    end
else
    Y=min(normalizedY,model.target_max);
end
if nargout>1
    if isfield(model,'input_min')&&isfield(model,'input_max')
        outside=X<model.input_min|X>model.input_max;
    else
        outside=false(size(X));
    end
    support=struct('within_all_predictor_bounds',all(~outside,2), ...
        'outside_predictor_count',sum(outside,2), ...
        'outside_predictor_mask',outside);
    if isfield(model,'support_scale_levels')
        supportedStage=false(size(X,1),1);
        for k=1:numel(model.support_scale_levels)
            atScale=X(:,model.options.scale_column)==model.support_scale_levels(k);
            supportedStage(atScale)=X(atScale,model.options.pga_column)>=model.support_pga_min(k) & ...
                X(atScale,model.options.pga_column)<=model.support_pga_max(k) & ...
                X(atScale,model.options.time_column)>=model.support_time_min(k) & ...
                X(atScale,model.options.time_column)<=model.support_time_max(k);
        end
        support.within_scale_stage_support=supportedStage;
    else
        support.within_scale_stage_support=support.within_all_predictor_bounds;
    end
end
end

function Phi=local_basis(X,model)
d2=pdist2(X,model.centers,'squaredeuclidean');
R=zeros(size(X,1),numel(model.widths)*size(model.centers,1)); offset=0;
for width=model.widths
    n=size(model.centers,1);
    R(:,offset+(1:n))=exp(-d2/(2*max(width,eps)^2)); offset=offset+n;
end
Phi=[ones(size(X,1),1) X X.^2 R];
end
