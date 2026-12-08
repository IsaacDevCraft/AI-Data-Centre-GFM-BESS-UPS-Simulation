function summary = plot_plecs_protection_before_after(resultFolder)
%PLOT_PLECS_PROTECTION_BEFORE_AFTER Compare the retained failing and revised runs.
arguments
    resultFolder (1,1) string
end
beforeFile = fullfile(resultFolder,'PLECS_Module_Switching_Pre_UV', ...
    'PLECS_Module_Switching_Raw.mat');
afterFile = fullfile(resultFolder,'PLECS_Module_Switching_Raw.mat');
before = load(beforeFile,'result');
after = load(afterFile,'result');
old = before.result.raw{4};
new = after.result.raw{4};
oldPeak = max(abs(old{:,2:4}),[],'all');
newPeak = max(abs(new{:,2:4}),[],'all');
oldTrip = find(old.Protection_Trip>0.5,1);
newTrip = find(new.Protection_Trip>0.5,1);
oldTripTime = NaN;
newTripTime = NaN;
if ~isempty(oldTrip), oldTripTime = old.Time_s(oldTrip); end
if ~isempty(newTrip), newTripTime = new.Time_s(newTrip); end
summary = table(oldPeak,newPeak,oldTripTime,newTripTime, ...
    'VariableNames',{'Before_Peak_Phase_A','After_Peak_Phase_A', ...
    'Before_Trip_Time_s','After_Trip_Time_s'});
writetable(summary,fullfile(resultFolder,'PLECS_Module_Switching_Protection_Before_After.csv'));
save(fullfile(resultFolder,'PLECS_Module_Switching_Protection_Before_After.mat'), ...
    'summary','old','new','-v7.3');

phaseRatedPeak = sqrt(2)*3.75e6/(sqrt(3)*660);
referenceCeiling = 1.10*phaseRatedPeak;
instantaneousTrip = 1.55*phaseRatedPeak;
fig = figure('Visible','off','Color','w','Position',[0 0 1180 760]);
layout = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','loose');
title(layout,'Native PLECS deep-sag protection | 3.75 MVA, 660 V module');
colors = [0.74,0.27,0.12;0.04,0.51,0.45];
ax = nexttile(layout); hold(ax,'on');
patch(ax,[50 90 90 50],[0 0 8 8],[0.92 0.93 0.95], ...
    'EdgeColor','none','FaceAlpha',0.42,'DisplayName','0.06 pu source sag');
for k = 1:2
    if k==1, x=old; traceLabel='Before: no voltage pickup'; else, x=new; traceLabel='After: 0.20 pu / 2 ms pickup'; end
    keep=x.Time_s>=0.045 & x.Time_s<=0.11;
    stride=max(1,floor(nnz(keep)/12000));
    index=find(keep); index=index(1:stride:end);
    envelope=max(abs(x{index,2:4}),[],2)/1000;
    plot(ax,1000*x.Time_s(index),envelope,'Color',colors(k,:), ...
        'LineWidth',1.25,'DisplayName',traceLabel);
end
yline(ax,referenceCeiling/1000,'--','1.10 pu current-reference ceiling', ...
    'Color',[0.18 0.35 0.62],'LineWidth',1.1,'LabelHorizontalAlignment','left');
yline(ax,instantaneousTrip/1000,':','1.55 pu instantaneous phase trip', ...
    'Color',[0.27 0.27 0.32],'LineWidth',1.2,'LabelHorizontalAlignment','left');
xline(ax,1000*newTripTime,'-.','Revised trip at 52 ms','Color',colors(2,:), ...
    'LineWidth',1.0,'LabelVerticalAlignment','bottom');
styleAxis(ax,'Maximum measured phase-current magnitude','Time (ms)','Phase current (kA)');
xlim(ax,[45 110]); ylim(ax,[0 8]);
ax=nexttile(layout); hold(ax,'on');
stairs(ax,1000*old.Time_s,old.Protection_Trip,'Color',colors(1,:), ...
    'LineWidth',1.35,'DisplayName','Before: trip latch');
stairs(ax,1000*new.Time_s,new.Protection_Trip,'Color',colors(2,:), ...
    'LineWidth',1.35,'DisplayName','After: trip latch');
stairs(ax,1000*new.Time_s,new.Breaker_Close_Command,'--', ...
    'Color',[0.10 0.24 0.43],'LineWidth',1.15,'DisplayName','After: breaker-close command');
styleAxis(ax,'Protection and isolation commands','Time (ms)','Logic state (0 / 1)');
xlim(ax,[45 110]); ylim(ax,[-0.08 1.15]); yticks(ax,[0 1]);
legend(ax,'Location','eastoutside');
exportgraphics(fig,fullfile(resultFolder,'PLECS_Module_Switching_Protection_Before_After.pdf'), ...
    'ContentType','vector');
exportgraphics(fig,fullfile(resultFolder,'PLECS_Module_Switching_Protection_Before_After.png'), ...
    'Resolution',300);
close(fig);
disp(summary);
end

function styleAxis(ax,titleText,xText,yText)
title(ax,titleText,'FontWeight','bold');
xlabel(ax,xText); ylabel(ax,yText);
grid(ax,'on'); box(ax,'on');
set(ax,'FontName','Arial','FontSize',10,'LineWidth',0.8);
end
