function paths=generate_task4_revision_trajectory_figure(outputDir)
%GENERATE_TASK4_REVISION_TRAJECTORY_FIGURE Held-out loading/response example.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);setup_task4;cfg=task4_config(root);
if nargin<1||strlength(string(outputDir))==0
    outputDir=fullfile(root,'results','revision_20261201','figures');
end
if ~exist(outputDir,'dir'),mkdir(outputDir);end
s=load(fullfile(cfg.results_dir,'scale_aware','task4_scale_aware_dataset.mat'),'dataset');d=s.dataset;
m=load(fullfile(root,'results','revision_20261201','time_augmented_validation','time_augmented_split1.mat'),'splitOne');split=m.splitOne;
point=1;ids=double(split.record_ids{point});obs=double(split.observations{point});pred=double(split.predictions{point});
uniqueIds=unique(ids);lengths=zeros(size(uniqueIds));finalDemand=zeros(size(uniqueIds));
for k=1:numel(uniqueIds)
    rows=find(ids==uniqueIds(k));lengths(k)=numel(rows);finalDemand(k)=obs(rows(end),1);
end
threshold=prctile(finalDemand,80);eligible=find(finalDemand>=threshold);
[~,order]=sortrows([lengths(eligible) finalDemand(eligible)],[-1 -2]);chosen=uniqueIds(eligible(order(1)));
responseRows=find(ids==chosen);dataRows=find(double(d.record_id)==chosen);
tAll=double(d.time_s(dataRows));pga=double(d.X(dataRows,string(d.feature_names)=="running_PGA_g"));
safeMask=all(logical(d.admissible(dataRows,1:7)),2);tResponse=tAll(safeMask);
assert(numel(tResponse)==numel(responseRows),'Saved held-out rows do not match the prepared data.');

f=figure('Visible','off','Color','w','Position',[100 100 920 650]);
tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl,1);plot(ax,tAll,pga,'Color',[.10 .35 .64],'LineWidth',1.8);grid(ax,'on');
xlabel(ax,'Elapsed time (s)');ylabel(ax,'Running PGA (g)');panel(ax,'(a)');
plot_response(nexttile(tl,2),tResponse,obs(responseRows,1),pred(responseRows,1),'\Delta_x (m)','(b)',true);
plot_response(nexttile(tl,3),tResponse,obs(responseRows,4),pred(responseRows,4),'\sigma_{yy} (Pa)','(c)',false);
plot_response(nexttile(tl,4),tResponse,obs(responseRows,6),pred(responseRows,6),'\delta\gamma','(d)',false);
set(findall(f,'Type','axes'),'FontName','Arial','FontSize',10,'LineWidth',.8,'Box','on');
paths.pdf=fullfile(outputDir,'task4_heldout_trajectory.pdf');paths.png=fullfile(outputDir,'task4_heldout_trajectory.png');
exportgraphics(f,paths.pdf,'ContentType','vector');exportgraphics(f,paths.png,'Resolution',350);close(f);
metadata=table(chosen,double(d.metadata.scale_factor(chosen)),numel(responseRows),max(tResponse), ...
    'VariableNames',{'record_id','scale_factor','admissible_samples','last_admissible_time_s'});
writetable(metadata,fullfile(outputDir,'task4_heldout_trajectory_metadata.csv'));disp(metadata);
end

function plot_response(ax,time,observed,predicted,ytext,tag,showLegend)
plot(ax,time,observed,'Color',[.15 .15 .15],'LineWidth',1.7);hold(ax,'on');
plot(ax,time,predicted,'--','Color',[.82 .32 .18],'LineWidth',1.7);grid(ax,'on');
xlabel(ax,'Elapsed time (s)');ylabel(ax,ytext,'Interpreter','tex');panel(ax,tag);
% These cumulative envelopes occupy the upper-right area; keep the key in
% the empty lower-right portion instead of MATLAB's variable "best" placement.
if showLegend,legend(ax,{'FLAC2D','FMRVR'},'Location','southeast','Box','off');end
end

function panel(ax,tag)
text(ax,.02,.96,tag,'Units','normalized','HorizontalAlignment','left', ...
    'VerticalAlignment','top','FontName','Arial','FontSize',11,'FontWeight','bold');
end
