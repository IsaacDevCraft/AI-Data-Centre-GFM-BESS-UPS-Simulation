function result = phase3_island_topology_validation(root)
%PHASE3_ISLAND_TOPOLOGY_VALIDATION Compare pre/post UPS topology correction.
% Replays only IslandReclose for both load definitions and the four control
% strategies at two integration steps. It keeps original campaign results.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
addpath(fullfile(root,'03_MATLAB'),fullfile(root,'06_Phase3_MATLAB'));
out=fullfile(root,'08_Phase3_Results');
figDir=fullfile(root,'09_Phase3_Figures');
if ~isfolder(out),mkdir(out);end
if ~isfolder(figDir),mkdir(figDir);end
p=phase2_parameters();c=phase3_control_settings(p);cs=phase2_cases(p);
a=cs(find(string({cs.name})=="IslandReclose",1));
controllers=["GFL","Droop","VSM","EnhancedGFM"];
loadSets=["Recomputed","Published_Eq19"];
steps=[2.5e-4,1.25e-4];
runs=cell(numel(controllers)*numel(loadSets)*numel(steps),1);
rows=cell(size(runs));n=0;
for dt=steps
    for loadSet=loadSets
        for controller=controllers
            n=n+1;
            tr=phase3_run_case(p,c,a,controller,loadSet,dt);
            runs{n}=struct('dt_s',dt,'loadSet',loadSet,'controller',controller,'trace',tr);
            rows{n}=summarizeRun(a,p,dt,loadSet,controller,tr);
            fprintf('Island topology validation %d/%d: %s %s %.0f us\n', ...
                n,numel(runs),controller,loadSet,dt*1e6);
        end
    end
end
metrics=vertcat(rows{:});
fine=metrics(metrics.SampleTime_s==steps(2),:);
coarse=metrics(metrics.SampleTime_s==steps(1),:);
convRows=cell(height(coarse),1);
for k=1:height(coarse)
    j=find(fine.Controller==coarse.Controller(k) & fine.Load_Set==coarse.Load_Set(k),1);
    dReclose=NaN;
    if isfinite(coarse.Reclose_Time_s(k)) && isfinite(fine.Reclose_Time_s(j))
        dReclose=abs(fine.Reclose_Time_s(j)-coarse.Reclose_Time_s(k));
    end
    convRows{k}=table(coarse.Controller(k),coarse.Load_Set(k), ...
        abs(fine.LV_Min_pu(j)-coarse.LV_Min_pu(k)), ...
        abs(fine.LV_Max_pu(j)-coarse.LV_Max_pu(k)), ...
        abs(fine.Max_Controller_Frequency_Deviation_Hz(j)-coarse.Max_Controller_Frequency_Deviation_Hz(k)), ...
        abs(fine.BESS_Peak_Current_pu(j)-coarse.BESS_Peak_Current_pu(k)),dReclose, ...
        'VariableNames',{'Controller','Load_Set','LV_Min_Difference_pu','LV_Max_Difference_pu', ...
        'Frequency_Deviation_Difference_Hz','Peak_Current_Difference_pu','Reclose_Time_Difference_s'});
end
conv=vertcat(convRows{:});
result=struct('parameters',p,'control',c,'steps_s',steps,'metrics',metrics, ...
    'convergence',conv,'runs',{runs});
writetable(metrics,fullfile(out,'Phase3_Island_Topology_Correction.csv'));
writetable(conv,fullfile(out,'Phase3_Island_Topology_Convergence.csv'));
save(fullfile(out,'Phase3_Island_Topology_Correction.mat'),'result','-v7.3');
writeComparisonFigure(root,figDir,runs,a,steps(1));
end

function m=summarizeRun(a,p,dt,loadSet,controller,t)
t=t(t.Time_s>=a.island_s-1e-12,:);
closeIdx=find(t.Circuit_Closed_This_Step,1);
if isempty(closeIdx)
    closeTime=NaN;vMismatch=NaN;fMismatch=NaN;angleMismatch=NaN;
    islandEnd=t.Time_s(end);
else
    closeTime=t.Time_s(closeIdx);
    vMismatch=abs(t.PCC_V1_pu(closeIdx)-t.Grid_Source_Voltage_pu(closeIdx));
    fMismatch=abs(t.Frequency_Hz(closeIdx)-t.Grid_Frequency_Hz(closeIdx));
    angleMismatch=abs(t.Angle_Error_deg(closeIdx));
    islandEnd=closeTime;
end
island=t.Time_s<islandEnd;
belowIsland=t.LV_Voltage_pu<0.70 & island;
recoveryIdx=find(t.LV_Voltage_pu>=0.90 & t.Time_s>=a.island_s & ...
    (isnan(closeTime)|t.Time_s<closeTime),1);
recoveryTime=NaN;if ~isempty(recoveryIdx),recoveryTime=t.Time_s(recoveryIdx)-a.island_s;end
ens=trapz(t.Time_s,max(0,t.UPS_Critical_Unserved_MW))/3.6;
essEns=trapz(t.Time_s,max(0,t.UPS_Essential_Unserved_MW))/3.6;
gpuShed=trapz(t.Time_s,max(0,t.UPS_GPU_Load_Shed_MW))/3.6;
if controller=="GFL"
    maxFrequencyDeviation=NaN; % Dead-bus island has no physical frequency.
    controllerFrequencyMin=NaN;controllerFrequencyMax=NaN;
else
    maxFrequencyDeviation=max(abs(t.Controller_Frequency_Hz-p.f_Hz));
    controllerFrequencyMin=min(t.Controller_Frequency_Hz);
    controllerFrequencyMax=max(t.Controller_Frequency_Hz);
end
m=table(controller,loadSet,dt,min(t.PCC_V1_pu),max(t.PCC_V1_pu), ...
    min(t.LV_Voltage_pu),max(t.LV_Voltage_pu), ...
    longestRun(belowIsland,dt),recoveryTime, ...
    controllerFrequencyMin,controllerFrequencyMax, ...
    maxFrequencyDeviation, ...
    max(t.PCS_Current_pu),max(t.PCS_Reference_Current_pu), ...
    max(abs(t.Battery_Power_MW)),min(t.SOC), ...
    max(abs(t.UPS_Battery_Power_MW)),min(t.UPS_SOC), ...
    ens,essEns,gpuShed,closeTime,vMismatch,fMismatch,angleMismatch, ...
    'VariableNames',{'Controller','Load_Set','SampleTime_s','PCC_Min_pu','PCC_Max_pu', ...
    'LV_Min_pu','LV_Max_pu','LV_Below070_Longest_s','LV_RecoveryTo090_s', ...
    'Controller_Frequency_Min_Hz','Controller_Frequency_Max_Hz', ...
    'Max_Controller_Frequency_Deviation_Hz','BESS_Peak_Current_pu', ...
    'BESS_Peak_Reference_Current_pu','BESS_Peak_Power_MW','BESS_Min_SOC', ...
    'UPS_Peak_Battery_Power_MW','UPS_Min_SOC','UPS_Critical_ENS_kWh', ...
    'UPS_Essential_ENS_kWh','UPS_GPU_Shed_Energy_kWh','Reclose_Time_s', ...
    'Reclose_Voltage_Mismatch_pu','Reclose_Frequency_Mismatch_Hz','Reclose_Angle_Error_deg'});
end

function d=longestRun(mask,dt)
if ~any(mask),d=0;return;end
edges=diff([false;mask(:);false]);
starts=find(edges==1);ends=find(edges==-1)-1;
d=max(ends-starts+1)*dt;
end

function writeComparisonFigure(root,figDir,runs,a,dt)
before=load(fullfile(root,'08_Phase3_Results','Phase3_PreRectifierTopologyCorrection', ...
    'Phase3_Raw_Results.mat'),'result');
old=before.result.upsTraces;
old=old(old.Scenario=="IslandReclose" & old.Controller=="EnhancedGFM" & ...
    old.Load_Set=="Recomputed",:);
idx=find(cellfun(@(x)x.dt_s==dt && x.controller=="EnhancedGFM" && ...
    x.loadSet=="Recomputed",runs),1);
new=runs{idx}.trace;
fig=figure('Visible','off','Color','w','Position',[100,100,1200,820]);
tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
nexttile;plot(old.Time_s,old.LV_Voltage_pu,'Color',[0.75 0.25 0.20],'LineWidth',1.0);hold on;
plot(new.Time_s,new.LV_Voltage_pu,'Color',[0.00 0.35 0.65],'LineWidth',1.1);
yline(0.70,'k--','0.70 pu screen');xline(a.island_s,'k:','utility tie opens');
xline(a.reclose_s,':','reclose request','Color',[0.3 0.3 0.3]);
ylabel('LV voltage (pu)');grid on;legend('Pre-correction','Corrected topology','Location','best');
title('Island/reclose: online UPS input tied to campus bus');
nexttile;plot(old.Time_s,old.Controller_Frequency_Hz,'Color',[0.75 0.25 0.20],'LineWidth',1.0);hold on;
plot(new.Time_s,new.Controller_Frequency_Hz,'Color',[0.00 0.35 0.65],'LineWidth',1.1);
yline(50,'k:');ylabel('GFM frequency (Hz)');grid on;
nexttile;plot(old.Time_s,old.PCS_Current_pu,'Color',[0.75 0.25 0.20],'LineWidth',1.0);hold on;
plot(new.Time_s,new.PCS_Current_pu,'Color',[0.00 0.35 0.65],'LineWidth',1.1);
yline(1.10,'k--','1.10 pu reference ceiling');ylabel('BESS current (pu)');xlabel('Time (s)');grid on;
exportgraphics(fig,fullfile(figDir,'Phase3_Island_Topology_Before_After.png'),'Resolution',300);
close(fig);
end
