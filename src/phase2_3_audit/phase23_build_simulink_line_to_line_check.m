%PHASE23_BUILD_SIMULINK_LINE_TO_LINE_CHECK Run the reconciled line-to-line fault case.
% This is an isolated Phase 2.3 development run; prior files are preserved.
root="C:/Users/Isaac ofuje oguns/Documents/Codex/2026-11-27/ca/AI_Data_Centre_GFM_BESS_Phase2_3_v0.1";
src=fullfile(root,'03_MATLAB');
mdlDir=fullfile(root,'05_Simulink_Models');
outDir=fullfile(root,'07_Validation','Model_Reconciliation','Corrected_Sim_LineToLine');
figDir=fullfile(root,'08_Figures','Model_Reconciliation');
addpath(genpath(src));
clear phase23_campus_sfun
if ~isfolder(outDir),mkdir(outDir);end
if ~isfolder(figDir),mkdir(figDir);end
[p,c,meta]=phase23_shared_parameters(); %#ok<ASGLU>
c.criticalFraction=0.78; % match original Phase 2.1 failure-matrix split
cases=phase2_cases(p);
a=cases(find(string({cases.name})=="LineToLineFault",1));
a.duration_s=3.4;
dt=250e-6;
cfg=struct('p',p,'c',c,'a',a,'dt',dt,'architecture',"D_Coordinated", ...
    'controller',"Droop",'loadSet',"Recomputed",'upsEnabled',true);
model='Phase23_Integrated_Campus_Averaged_Reconciled_Droop_LineToLine';
modelFile=fullfile(mdlDir,[model '.slx']);
assert(~isfile(modelFile),'phase22:SimulinkPreserve', ...
    'Refusing to overwrite an existing Phase 2.2 Simulink model.');
if bdIsLoaded(model),close_system(model,0);end
new_system(model);open_system(model);
set_param(model,'SolverType','Fixed-step','Solver','FixedStepDiscrete', ...
    'FixedStep',sprintf('%.17g',dt),'StopTime',sprintf('%.17g',a.duration_s), ...
    'ReturnWorkspaceOutputs','on','SaveTime','on','SaveOutput','off', ...
    'SignalLogging','off','SimulationMode','normal');
mw=get_param(model,'ModelWorkspace');
mw.assignin('phase23SimConfig',cfg);

% The integrated solver advances the utility, transformer and LV network,
% BESS current/battery/DC link, UPS front end/storage, loads and interlocks
% together. Channel views and named scopes are external to this coupled core.
plant=[model '/Integrated Campus Averaged Plant'];
add_block('simulink/Ports & Subsystems/Subsystem',plant, ...
    'Position',[230 160 500 280]);
subBlocks=find_system(plant,'SearchDepth',1,'Type','Block');
for k=1:numel(subBlocks)
    if ~strcmp(subBlocks{k},plant),delete_block(subBlocks{k});end
end
sfun=[plant '/Coupled Dynamic Phasor Solver'];
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function', ...
    sfun,'Position',[75 60 245 115]);
% Set the dialog expression before FunctionName so S-function initialization
% sees its required configuration parameter on the first validation pass.
set_param(sfun,'Parameters','phase23SimConfig');
set_param(sfun,'FunctionName','phase23_campus_sfun');
add_block('simulink/Ports & Subsystems/Out1',[plant '/Campus Channels'], ...
    'Position',[315 78 345 98]);
set_param([plant '/Campus Channels'],'Port','1');
add_line(plant,'Coupled Dynamic Phasor Solver/1','Campus Channels/1','autorouting','on');

% Channel index map for vector output and named scope groups.
add_block('simulink/Signal Routing/Demux',[model '/Channel Decoder'], ...
    'Outputs','26','Position',[580 145 585 690]);
add_line(model,'Integrated Campus Averaged Plant/1','Channel Decoder/1','autorouting','on');
add_block('simulink/Sinks/To Workspace',[model '/Raw Simulation Channels'], ...
    'VariableName','Phase23SimulinkRaw','SaveFormat','Structure With Time', ...
    'MaxDataPoints','Inf','Position',[570 720 710 760]);
add_line(model,'Integrated Campus Averaged Plant/1','Raw Simulation Channels/1','autorouting','on');

scopeGroups={ ...
    'Campus Voltage and Frequency',[1 2 3 4], [150 330 400 520]; ...
    'BESS Current SOC DC Link and Power',[5 6 7 8 9 18 19 20 21], [750 140 990 300]; ...
    'UPS Transfer Storage and Critical Load',[10 11 12 13 14 15 16 22 25], [750 350 990 520]; ...
    'Grid and Transformer Currents',[17 23 24 26], [750 570 990 730]};
for g=1:size(scopeGroups,1)
    name=scopeGroups{g,1};idx=scopeGroups{g,2};pos=scopeGroups{g,3};
    mux=[model '/Mux_' num2str(g)];
    add_block('simulink/Signal Routing/Mux',mux,'Inputs',num2str(numel(idx)), ...
        'Position',[640 pos(2)+25 645 pos(2)+25+18*numel(idx)]);
    for j=1:numel(idx)
        add_line(model,sprintf('Channel Decoder/%d',idx(j)), ...
            sprintf('Mux_%d/%d',g,j),'autorouting','on');
    end
    scope=[model '/' name];
    add_block('simulink/Sinks/Scope',scope,'Position',pos);
    set_param(scope,'OpenAtSimulationStart','off','NumInputPorts','1');
    add_line(model,sprintf('Mux_%d/1',g),[name '/1'],'autorouting','on');
end

ann=Simulink.Annotation(model, ...
    'PHASE 2.3 | Reconciled droop campus model');
ann.Position=[140 45 920 115];
set_param(model,'ZoomFactor','FitSystem');
save_system(model,modelFile);

simOut=sim(model,'ReturnWorkspaceOutputs','on');
raw=simOut.get('Phase23SimulinkRaw');
time=double(raw.time(:));values=squeeze(double(raw.signals.values));
if size(values,1)~=numel(time),values=values.';end
assert(size(values,2)==26,'phase22:SimulinkChannels','Unexpected channel count.');
names={'Utility_V_pu','PCC_V_pu','LV_V_pu','Frequency_Hz','BESS_I_pu', ...
    'BESS_Iref_pu','BESS_SOC','BESS_DC_V','BESS_Battery_P_MW', ...
    'UPS_Input_Closed','UPS_Rectifier_Ramp_pu','UPS_SOC','UPS_DC_V', ...
    'UPS_Battery_P_MW','UPS_Critical_Served_MW','UPS_Critical_Unserved_MW', ...
    'Fault_Current_pu','BESS_P_MW','BESS_Q_MVAr','Network_Residual_MW', ...
    'BESS_Locked_Out','UPS_Ramp_Active','Grid_Current_pu','LV_Load_Current_pu', ...
    'UPS_DC_Power_Residual_MW','BESS_DC_Power_Residual_MW'};
trace=array2table(values,'VariableNames',names);
trace.Time_s=time;
trace=movevars(trace,'Time_s','Before',1);
trace.Scenario=repmat(a.name,height(trace),1);
trace.Architecture=repmat(cfg.architecture,height(trace),1);
trace.Controller=repmat(cfg.controller,height(trace),1);
trace.Load_Set=repmat(cfg.loadSet,height(trace),1);
save(fullfile(outDir,'Phase23_Simulink_Reconciled_LineToLineFault_r3.mat'), ...
    'trace','raw','cfg','simOut','modelFile','-v7.3');
writetable(trace,fullfile(outDir,'Phase23_Simulink_Reconciled_LineToLineFault_r3.csv'));

% Independent MATLAB dynamic-phasor run, used as a model comparison reference.
matlabRef=phase22_run_integrated_case(p,c,a,cfg.architecture,cfg.controller,cfg.loadSet,dt);
refMetrics=[min(matlabRef.PCC_Voltage_pu),min(matlabRef.LV_Voltage_pu), ...
    max(matlabRef.PCS_Current_pu),matlabRef.SOC(end), ...
    trapz(matlabRef.Time_s,matlabRef.UPS_Critical_Unserved_MW)/3600];
simMetrics=[min(trace.PCC_V_pu),min(trace.LV_V_pu),max(trace.BESS_I_pu), ...
    trace.BESS_SOC(end),trapz(trace.Time_s,trace.UPS_Critical_Unserved_MW)/3600];
comparison=table(["MATLAB coupled reference";"Simulink averaged plant"], ...
    [refMetrics(1);simMetrics(1)],[refMetrics(2);simMetrics(2)], ...
    [refMetrics(3);simMetrics(3)],[refMetrics(4);simMetrics(4)], ...
    [refMetrics(5);simMetrics(5)],'VariableNames',{'Model','Min_PCC_pu', ...
    'Min_LV_pu','Peak_BESS_I_pu','Final_BESS_SOC','Critical_ENS_MWh'});
writetable(comparison,fullfile(outDir,'Phase23_MATLAB_Simulink_Comparison_LineToLine.csv'));
save(fullfile(outDir,'Phase23_MATLAB_Simulink_Comparison_LineToLine.mat'), ...
    'comparison','matlabRef','-v7.3');

% Full-waveform reproducibility gate, declared before this Phase 2.3 run.
matVars=["PCS_Current_pu";"PCS_Reference_Current_pu";"PCC_Voltage_pu"; ...
    "LV_Voltage_pu";"SOC";"DC_Link_V"];
simVars=["BESS_I_pu";"BESS_Iref_pu";"PCC_V_pu";"LV_V_pu";"BESS_SOC";"BESS_DC_V"];
waveNames=["BESS current magnitude";"BESS current reference";"PCC voltage"; ...
    "LV voltage";"BESS SOC";"BESS DC-link voltage"];
waveRMSE=zeros(numel(matVars),1);waveMax=zeros(numel(matVars),1);
peakRel=zeros(numel(matVars),1);normScale=ones(numel(matVars),1);
for k=1:numel(matVars)
    x=matlabRef.(matVars(k));y=trace.(simVars(k));e=x-y;
    waveRMSE(k)=sqrt(mean(e.^2));waveMax(k)=max(abs(e));
    peakRel(k)=abs(max(abs(x))-max(abs(y)))/max(0.01,mean([max(abs(x)),max(abs(y))]));
    if matVars(k)=="DC_Link_V",normScale(k)=1250;end
end
waveformAgreement=table(waveNames,matVars,simVars,waveRMSE,waveMax,peakRel,normScale, ...
    (waveRMSE./normScale<=0.01)&(waveMax./normScale<=0.02)&(peakRel<=0.02), ...
    'VariableNames',{'Channel','MATLAB_Variable','Simulink_Variable','RMSE', ...
    'MaxAbsDifference','RelativePeakDifference','NormalizationScale','Passed'});
timeAligned=numel(matlabRef.Time_s)==numel(time) && ...
    max(abs(matlabRef.Time_s-time))<1e-12;
agreementChecks=table(["Common sample grid";"Current waveform"; ...
    "Current-reference waveform";"PCC-voltage waveform";"LV-voltage waveform"; ...
    "Final SOC";"DC-link waveform"], ...
    [timeAligned;waveformAgreement.Passed(1);waveformAgreement.Passed(2); ...
     waveformAgreement.Passed(3);waveformAgreement.Passed(4); ...
     abs(matlabRef.SOC(end)-trace.BESS_SOC(end))<=0.001;waveformAgreement.Passed(6)], ...
    'VariableNames',{'Check','Passed'});
writetable(waveformAgreement,fullfile(outDir,'Phase23_Full_Waveform_Metrics_LineToLine.csv'));
writetable(agreementChecks,fullfile(outDir,'Phase23_Cross_Platform_Agreement_LineToLine.csv'));
save(fullfile(outDir,'Phase23_Full_Waveform_Metrics_LineToLine.mat'), ...
    'waveformAgreement','agreementChecks','matlabRef','trace','timeAligned','-v7.3');

startDemand=a.loadInitial_fraction*p.LOAD_MW;
deltaDemand=(a.loadEvent_fraction-a.loadInitial_fraction)*p.LOAD_MW;
computeRamp=min(1,max(0,(time-a.event_s)/0.020));
expectedCritical=c.criticalFraction*startDemand+0.93*deltaDemand.*computeRamp;
% Model-state and power-bound screens. Differences between independent
% dynamic-phasor implementations remain visible in the comparison table.
checks=table( ...
    ["Finite channels";"BESS current reference <= 1.10 pu"; ...
     "BESS SOC in configured bounds";"BESS DC link in protection window"; ...
     "UPS SOC in configured bounds";"UPS DC link in protection window"; ...
     "UPS service does not exceed N-1 rating";"UPS service plus ENS closes demand"; ...
     "Finite network and energy residuals"], ...
    [all(isfinite(values),'all');max(trace.BESS_Iref_pu)<=1.10+1e-8; ...
     min(trace.BESS_SOC)>=p.socMin-1e-8 && max(trace.BESS_SOC)<=p.socMax+1e-8; ...
     min(trace.BESS_DC_V)>=c.dcUnder_V-1e-6 && max(trace.BESS_DC_V)<=c.dcOver_V+1e-6; ...
     min(trace.UPS_SOC)>=c.upsSOCMin-1e-8 && max(trace.UPS_SOC)<=c.upsSOCMax+1e-8; ...
     min(trace.UPS_DC_V)>=560-1e-6 && max(trace.UPS_DC_V)<=880+1e-6; ...
     max(trace.UPS_Critical_Served_MW)<=c.upsNminus1_MW+1e-8; ...
     max(abs(trace.UPS_Critical_Served_MW+trace.UPS_Critical_Unserved_MW- ...
         expectedCritical))<=1e-6; ...
     all(isfinite(trace.Network_Residual_MW)) && all(isfinite(trace.UPS_DC_Power_Residual_MW))], ...
    'VariableNames',{'Check','Passed'});
writetable(checks,fullfile(outDir,'Phase23_Simulink_Checks_LineToLine.csv'));

fig=figure('Visible','off','Color','w','Position',[80 80 1500 1000]);
tl=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);plot(ax,time,trace.Utility_V_pu,'k--',time,trace.PCC_V_pu, ...
    'LineWidth',1.2);hold(ax,'on');plot(ax,time,trace.LV_V_pu,'LineWidth',1.2);
grid(ax,'on');ylabel(ax,'Voltage (pu)');xlabel(ax,'Time (s)');
legend(ax,{'Utility source','PCC','Campus LV bus'},'Location','best');title(ax,'Campus voltage response');
ax=nexttile(tl);plot(ax,time,trace.BESS_I_pu,'LineWidth',1.2);hold(ax,'on');
plot(ax,time,trace.BESS_Iref_pu,'--','LineWidth',1.2);grid(ax,'on');
ylabel(ax,'Current (pu)');xlabel(ax,'Time (s)');legend(ax,{'Measured','Reference'},'Location','best');
title(ax,'BESS current tracking');
ax=nexttile(tl);yyaxis(ax,'left');plot(ax,time,100*trace.BESS_SOC,'LineWidth',1.2);
ylabel(ax,'BESS SOC (%)');yyaxis(ax,'right');plot(ax,time,trace.BESS_DC_V,'LineWidth',1.2);
ylabel(ax,'BESS DC link (V)');grid(ax,'on');xlabel(ax,'Time (s)');title(ax,'BESS energy state');
ax=nexttile(tl);yyaxis(ax,'left');plot(ax,time,trace.UPS_Critical_Served_MW,'LineWidth',1.2);hold(ax,'on');
plot(ax,time,trace.UPS_Critical_Unserved_MW,'--','LineWidth',1.2);ylabel(ax,'Critical power (MW)');
yyaxis(ax,'right');stairs(ax,time,trace.UPS_Input_Closed,'LineWidth',1.0);hold(ax,'on');
plot(ax,time,trace.UPS_Rectifier_Ramp_pu,'LineWidth',1.0);ylabel(ax,'Breaker / ramp (pu)');
grid(ax,'on');xlabel(ax,'Time (s)');legend(ax,{'Served','Unserved','Input breaker','Rectifier ramp'},'Location','best');
title(ax,'UPS continuity and restoration');
title(tl,'Phase 2.3 | Reconciled averaged campus model | Droop line-to-line fault case');
exportgraphics(fig,fullfile(figDir,'Phase23_Simulink_Campus_Validation_LineToLine.png'),'Resolution',300);
exportgraphics(fig,fullfile(figDir,'Phase23_Simulink_Campus_Validation_LineToLine.pdf'),'ContentType','vector');
close(fig);
fprintf('Phase 2.3 targeted Simulink run saved: %s (%d samples).\n',outDir,height(trace));
disp(comparison);
disp(waveformAgreement);
disp(agreementChecks);
disp(checks);






