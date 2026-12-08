function out = phase23_audit_current_discrepancy()
%PHASE23_AUDIT_CURRENT_DISCREPANCY Analyze preserved Phase 2.2 full traces.
% This is an evidence audit only; it does not rerun or overwrite Phase 2.2.
here = fileparts(mfilename('fullpath'));
projectRoot = fileparts(here);
baselineRoot = fullfile(fileparts(projectRoot), 'AI_Data_Centre_GFM_BESS_Phase2_2_v0.1');
baselineRun = fullfile(baselineRoot, '06_Results','Simulink_Fresh', ...
    'VoltageSag_D_Coordinated_Droop');
matFile = fullfile(baselineRun,'Phase22_MATLAB_Simulink_Comparison.mat');
simFile = fullfile(baselineRun,'Phase22_Simulink_Fresh_VoltageSag.mat');
assert(isfile(matFile) && isfile(simFile), 'phase23:MissingBaselineTrace', ...
    'Preserved Phase 2.2 comparison traces are missing.');
A = load(matFile,'matlabRef');
B = load(simFile,'trace');
matlabRef = A.matlabRef;
simTrace = B.trace;
tM = matlabRef.Time_s(:);
tS = simTrace.Time_s(:);
assert(numel(tM)==numel(tS) && max(abs(tM-tS))<1e-12, ...
    'phase23:TimeGridMismatch','Baseline time grids are not aligned.');

matNames = ["PCS_Current_pu";"PCS_Reference_Current_pu";"PCC_Voltage_pu"; ...
    "LV_Voltage_pu";"SOC";"DC_Link_V"];
simNames = ["BESS_I_pu";"BESS_Iref_pu";"PCC_V_pu";"LV_V_pu"; ...
    "BESS_SOC";"BESS_DC_V"];
units = ["pu RMS";"pu RMS";"pu RMS";"pu RMS";"SOC pu";"V"];
displayNames = ["BESS current magnitude";"BESS current reference"; ...
    "PCC voltage magnitude";"LV voltage magnitude";"Battery SOC";"BESS DC-link voltage"];
n = numel(matNames);
rmse = zeros(n,1); maxAbs = zeros(n,1); meanAbs = zeros(n,1);
peakMAT = zeros(n,1); peakSIM = zeros(n,1); peakTimeMAT = zeros(n,1); peakTimeSIM = zeros(n,1);
baselineScale = ones(n,1);
for k=1:n
    x = matlabRef.(matNames(k));
    y = simTrace.(simNames(k));
    e = x-y;
    if matNames(k)=="DC_Link_V", baselineScale(k)=1250; end
    rmse(k)=sqrt(mean(e.^2));
    maxAbs(k)=max(abs(e));
    meanAbs(k)=mean(abs(e));
    [peakMAT(k),im]=max(abs(x)); [peakSIM(k),is]=max(abs(y));
    peakTimeMAT(k)=tM(im); peakTimeSIM(k)=tS(is);
end
metrics=table(displayNames,matNames,simNames,units,meanAbs,rmse,maxAbs, ...
    peakMAT,peakSIM,peakTimeMAT,peakTimeSIM,baselineScale, ...
    'VariableNames',{'Channel','MATLAB_Variable','Simulink_Variable','Units', ...
    'MeanAbsDifference','RMSE','MaximumAbsDifference','MATLAB_PeakMagnitude', ...
    'Simulink_PeakMagnitude','MATLAB_PeakTime_s','Simulink_PeakTime_s','NormalizationScale'});

eventMask=tM>=1.0 & tM<=1.130;
eventNames=matNames(1:4); eventSimNames=simNames(1:4);
eventRMSE=zeros(4,1); eventMaxAbs=zeros(4,1); eventPeakMAT=zeros(4,1); eventPeakSIM=zeros(4,1);
for k=1:4
    x=matlabRef.(eventNames(k))(eventMask);
    y=simTrace.(eventSimNames(k))(eventMask);
    eventRMSE(k)=sqrt(mean((x-y).^2));
    eventMaxAbs(k)=max(abs(x-y));
    eventPeakMAT(k)=max(abs(x)); eventPeakSIM(k)=max(abs(y));
end
eventMetrics=table(displayNames(1:4),eventNames,eventSimNames,eventRMSE,eventMaxAbs, ...
    eventPeakMAT,eventPeakSIM,'VariableNames',{'Channel','MATLAB_Variable', ...
    'Simulink_Variable','Event_RMSE','Event_MaxAbsDifference', ...
    'MATLAB_EventPeak','Simulink_EventPeak'});

outDir=fullfile(projectRoot,'07_Validation','Model_Reconciliation');
if ~isfolder(outDir), mkdir(outDir); end
writetable(metrics,fullfile(outDir,'Phase22_Full_Waveform_Comparison.csv'));
writetable(eventMetrics,fullfile(outDir,'Phase22_Sag_Window_Comparison.csv'));
save(fullfile(outDir,'Phase22_Full_Waveform_Audit.mat'),'metrics','eventMetrics', ...
    'tM','tS','matNames','simNames','baselineRoot','-v7.3');

fig=figure('Color','w','Position',[100 80 1500 950]);
tl=tiledlayout(fig,3,2,'TileSpacing','compact','Padding','compact');
plotPair(tl,matlabRef,simTrace,tM,'PCS_Current_pu','BESS_I_pu', ...
    'RMS positive-sequence BESS current','Current (pu RMS)');
plotPair(tl,matlabRef,simTrace,tM,'PCS_Reference_Current_pu','BESS_Iref_pu', ...
    'BESS current reference','Reference (pu RMS)');
plotPair(tl,matlabRef,simTrace,tM,'PCC_Voltage_pu','PCC_V_pu', ...
    'PCC voltage magnitude','Voltage (pu RMS)');
plotPair(tl,matlabRef,simTrace,tM,'LV_Voltage_pu','LV_V_pu', ...
    'Campus LV voltage magnitude','Voltage (pu RMS)');
plotPair(tl,matlabRef,simTrace,tM,'SOC','BESS_SOC', ...
    'Battery state of charge','SOC (pu)');
plotPair(tl,matlabRef,simTrace,tM,'DC_Link_V','BESS_DC_V', ...
    'BESS DC-link voltage','Voltage (V)');
title(tl,'Preserved Phase 2.2 MATLAB–Simulink full-waveform discrepancy');
exportgraphics(fig,fullfile(outDir,'Phase22_Current_Mismatch_Full_Waveform.png'),'Resolution',300);
close(fig);

fig=figure('Color','w','Position',[100 100 1300 650]);
tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
nexttile; plot(tM,matlabRef.PCS_Current_pu,'LineWidth',1.5); hold on;
plot(tS,simTrace.BESS_I_pu,'LineWidth',1.4); xlim([0.98 1.16]); grid on;
ylabel('Current (pu RMS)'); title('Measured BESS current around the 0.62 pu, 130 ms sag');
legend('MATLAB Phase 2.2','Simulink Phase 2.2','Location','best');
nexttile; plot(tM,matlabRef.PCS_Reference_Current_pu,'LineWidth',1.5); hold on;
plot(tS,simTrace.BESS_Iref_pu,'LineWidth',1.4); xlim([0.98 1.16]); grid on;
xlabel('Time (s)'); ylabel('Reference (pu RMS)'); title('Current references around the sag event');
legend('MATLAB Phase 2.2','Simulink Phase 2.2','Location','best');
exportgraphics(fig,fullfile(outDir,'Phase22_Current_Mismatch_Sag_Window.png'),'Resolution',300);
close(fig);
out=struct('fullWaveformMetrics',metrics,'eventMetrics',eventMetrics,'outputDirectory',outDir);
end

function plotPair(layout,matTrace,simTrace,time,matField,simField,titleText,ylabelText)
ax=nexttile(layout);
plot(ax,time,matTrace.(matField),'LineWidth',1.3); hold(ax,'on');
plot(ax,time,simTrace.(simField),'LineWidth',1.2);
xline(ax,1.0,':k','Sag onset'); xline(ax,1.13,':k','Sag end');
grid(ax,'on'); xlabel(ax,'Time (s)'); ylabel(ax,ylabelText); title(ax,titleText);
legend(ax,'MATLAB','Simulink','Location','best');
end
