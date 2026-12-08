% Post-process the completed filtered UPS traces; this does not rerun simulation.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
campaignDir = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development', ...
    'campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step2p5us_full');
status = readtable(fullfile(campaignDir,'UPS_Campaign_Status.csv'),'TextType','string');
nominalPhaseRMS = 400/sqrt(3);
faultStart_s = 0.040;
faultClear_s = 0.055;
postStart_s = 0.060;
postEnd_s = 0.080;
rows = cell(height(status),1);
traces = cell(height(status),1);
for k = 1:height(status)
    caseID = status.CaseID(k);
    T = readtable(fullfile(campaignDir,caseID+"_trace.csv"));
    traces{k} = T;
    fault = T.Time_s>=faultStart_s & T.Time_s<faultClear_s;
    post = T.Time_s>=postStart_s & T.Time_s<postEnd_s;
    Vload = T{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}};
    Vutility = T{:,{'UtilityVA_V','UtilityVB_V','UtilityVC_V'}};
    loadFault = phaseEquivalentRMS(Vload(fault,:));
    utilityFault = phaseEquivalentRMS(Vutility(fault,:));
    loadPost = phaseEquivalentRMS(Vload(post,:));
    dcFaultPeak = max(abs(T.BatteryDCCurrent_A(fault)));
    batteryFaultPeak = max(abs(T.Battery_A(fault)));
    rows{k} = table(caseID,status.Variant(k),status.Status(k), ...
        sum(fault),mean(utilityFault),mean(loadFault), ...
        mean(loadFault)/nominalPhaseRMS,mean(loadPost), ...
        100*abs(mean(loadFault)-nominalPhaseRMS)/nominalPhaseRMS, ...
        max(loadFault),min(loadFault),batteryFaultPeak,dcFaultPeak, ...
        abs(mean(loadFault)-nominalPhaseRMS)<=0.05*nominalPhaseRMS, ...
        abs(mean(loadPost)-nominalPhaseRMS)<=0.05*nominalPhaseRMS, ...
        'VariableNames',{'CaseID','Variant','CampaignStatus','FaultSamples', ...
        'UtilityFaultPhaseEqRMS_V','CriticalFaultPhaseEqRMS_V','CriticalFault_pu', ...
        'CriticalPostFaultPhaseEqRMS_V','FaultVoltageDeviation_pct', ...
        'CriticalFaultPeakEnvelope_V','CriticalFaultMinimumEnvelope_V', ...
        'BatteryCurrentPeak_Fault_A','BatteryDCCurrentPeak_Fault_A', ...
        'FaultOnOutputWithin5pct','PostFaultOutputWithin5pct'});
end
audit = vertcat(rows{:});
writetable(audit,fullfile(campaignDir,'FaultOn_Output_Audit.csv'));

% Compare the 15 ms input sag and the critical output through fault clearing.
fig = figure('Visible','off','Color','w','Position',[100 100 1500 900]);
tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
ax = nexttile; hold(ax,'on');
colors = [0.12 0.35 0.67; 0.85 0.33 0.10; 0.20 0.60 0.45; 0.50 0.30 0.65];
labels = ["Utility | averaged";"Critical bus | averaged"; ...
    "Utility | switching";"Critical bus | switching"];
plotIds = [find(status.CaseID=="AVG_Sag_SOC80",1),find(status.CaseID=="SW_Sag_SOC80",1)];
for j = 1:numel(plotIds)
    T = traces{plotIds(j)};
    t = T.Time_s;
    use = t>=0.025 & t<=0.100;
    eUtility = phaseEquivalentRMS(T{:,{'UtilityVA_V','UtilityVB_V','UtilityVC_V'}});
    eLoad = phaseEquivalentRMS(T{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}});
    if j==1, base=1; ls='--'; else, base=3; ls='-.'; end
    plot(ax,t(use),eUtility(use)/nominalPhaseRMS,ls,'Color',colors(base,:), ...
        'LineWidth',1.25,'DisplayName',labels(base));
    plot(ax,t(use),eLoad(use)/nominalPhaseRMS,'-','Color',colors(base+1,:), ...
        'LineWidth',1.45,'DisplayName',labels(base+1));
end
yline(ax,1,'k:','HandleVisibility','off');
yline(ax,0.95,'Color',[0.35 0.35 0.35],'LineStyle',':','HandleVisibility','off');
xline(ax,faultStart_s,'k--','HandleVisibility','off');
xline(ax,faultClear_s,'k--','HandleVisibility','off');
xline(ax,0.080,'k:','HandleVisibility','off');
xlim(ax,[0.025 0.100]); ylim(ax,[0 1.15]); grid(ax,'on');
xlabel(ax,'Time (s)'); ylabel(ax,'Phase-equivalent RMS envelope (pu)');
title(ax,'Critical-load ride-through: 20% utility voltage sag, 40–55 ms');
legend(ax,'Location','southoutside','NumColumns',2);

ax = nexttile; hold(ax,'on');
for j = 1:numel(plotIds)
    T = traces{plotIds(j)}; t=T.Time_s; use=t>=0.025 & t<=0.100;
    if j==1, col=colors(2,:); lab='Averaged model'; else, col=colors(4,:); lab='Switching model'; end
    plot(ax,t(use),T.Battery_A(use),'-','Color',col,'LineWidth',1.15,'DisplayName',lab);
end
xline(ax,faultStart_s,'k--','HandleVisibility','off');
xline(ax,faultClear_s,'k--','HandleVisibility','off');
xline(ax,0.080,'k:','HandleVisibility','off');
xlim(ax,[0.025 0.100]); grid(ax,'on'); xlabel(ax,'Time (s)');
ylabel(ax,'UPS battery current (A; positive = discharge)');
title(ax,'Battery response during fault-on and recovery');
legend(ax,'Location','best');
exportgraphics(fig,fullfile(campaignDir,'Phase3_LC_Filter_Fault_On_RideThrough.png'),'Resolution',300);
close(fig);
disp(audit);

function envelope = phaseEquivalentRMS(V)
% For balanced three-phase waveforms this equals phase RMS; it also exposes switching ripple.
envelope = sqrt(mean(V.^2,2));
end
