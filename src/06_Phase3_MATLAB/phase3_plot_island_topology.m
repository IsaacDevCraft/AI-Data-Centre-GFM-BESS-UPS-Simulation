function file = phase3_plot_island_topology(root)
%PHASE3_PLOT_ISLAND_TOPOLOGY Plot the archived and corrected UPS topology runs.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
oldFile=fullfile(root,'08_Phase3_Results','Phase3_PreRectifierTopologyCorrection', ...
    'Phase3_Raw_Results.mat');
newFile=fullfile(root,'08_Phase3_Results','Phase3_Island_Topology_Correction.mat');
oldData=load(oldFile,'result');newData=load(newFile,'result');
old=oldData.result.upsTraces;
old=old(old.Scenario=="IslandReclose" & old.Controller=="EnhancedGFM" & ...
    old.Load_Set=="Recomputed",:);
runs=newData.result.runs;
idx=find(cellfun(@(x)x.dt_s==2.5e-4 && x.controller=="EnhancedGFM" && ...
    x.loadSet=="Recomputed",runs),1);
new=runs{idx}.trace;
figDir=fullfile(root,'09_Phase3_Figures');
if ~isfolder(figDir),mkdir(figDir);end
oldStep=median(diff(old.Time_s));newStep=median(diff(new.Time_s));
oldSkip=max(1,round(0.005/oldStep));newSkip=max(1,round(0.005/newStep));
oi=1:oldSkip:height(old);ni=1:newSkip:height(new);
fig=figure('Visible','off','Color','w','Position',[100,80,1280,1050]);
tiledlayout(4,1,'TileSpacing','compact','Padding','compact');
nexttile;plot(old.Time_s(oi),old.LV_Voltage_pu(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.LV_Voltage_pu(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(0.70,'k--','0.70 pu screen');xline(1.0,'k:','utility tie opens');
ylabel('LV voltage (pu)');grid on;legend('Archived failed run: wrong rectifier topology','Corrected topology','Location','best');
xlim([0.95 1.40]);
title(sprintf('Pre-correction trace is retained for diagnosis, not performance comparison (LV %.2f to %.2f pu)', ...
    min(old.LV_Voltage_pu),max(old.LV_Voltage_pu)));
nexttile;plot(old.Time_s(oi),old.Controller_Frequency_Hz(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.Controller_Frequency_Hz(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(50,'k:');ylabel('GFM frequency (Hz)');grid on;xlim([0.95 1.40]);
nexttile;plot(old.Time_s(oi),old.PCS_Current_pu(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.PCS_Current_pu(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(1.10,'k--','1.10 pu reference ceiling');ylabel('BESS current (pu)');grid on;xlim([0.95 1.40]);
nexttile;plot(old.Time_s(oi),old.UPS_Battery_Power_MW(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.UPS_Battery_Power_MW(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
ylabel('UPS battery power (MW)');xlabel('Time (s)');grid on;xlim([0.95 1.40]);
file=fullfile(figDir,'Phase3_Island_Topology_Before_After.png');
exportgraphics(fig,file,'Resolution',300);close(fig);

fig=figure('Visible','off','Color','w','Position',[100,80,1280,950]);
tiledlayout(4,1,'TileSpacing','compact','Padding','compact');
nexttile;plot(old.Time_s(oi),old.LV_Voltage_pu(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.LV_Voltage_pu(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(0.70,'k--','0.70 pu screen');xline(2.6,':','reclose request','Color',[0.3 0.3 0.3]);
rec=find(new.Circuit_Closed_This_Step,1);if ~isempty(rec),xline(new.Time_s(rec),'b:','supervised close');end
ylabel('LV voltage (pu)');grid on;xlim([2.4 4.1]);
title('Resynchronization: archived failed topology (red) vs corrected case (blue); red is not a benchmark');
nexttile;plot(old.Time_s(oi),abs(old.Angle_Error_deg(oi)),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),abs(new.Angle_Error_deg(ni)),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(6,'k--','6 degree limit');ylabel('|Phase error| (deg)');grid on;xlim([2.4 4.1]);
nexttile;plot(old.Time_s(oi),old.Controller_Frequency_Hz(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.Controller_Frequency_Hz(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(50,'k:');ylabel('GFM frequency (Hz)');grid on;xlim([2.4 4.1]);
nexttile;plot(old.Time_s(oi),old.PCS_Current_pu(oi),'Color',[0.75 0.25 0.20],'LineWidth',0.9);hold on;
plot(new.Time_s(ni),new.PCS_Current_pu(ni),'Color',[0.00 0.35 0.65],'LineWidth',1.3);
yline(1.10,'k--','1.10 pu reference ceiling');ylabel('BESS current (pu)');xlabel('Time (s)');grid on;xlim([2.4 4.1]);
file2=fullfile(figDir,'Phase3_Island_Resynchronization_Before_After.png');
exportgraphics(fig,file2,'Resolution',300);close(fig);
end
