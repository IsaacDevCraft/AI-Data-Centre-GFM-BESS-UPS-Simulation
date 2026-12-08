function campaign = phase3_run_plecs_ups(root, runSwitching, modelFolder, campaignTag, maxCases, debugChannels, averageStep, switchingStep, averageSolver, fixedSolverStep, circuitSampleStep, selectedCase, sagDuration_s, sagResidual_pu)
%PHASE3_RUN_PLECS_UPS Run and checkpoint the native Phase 3 UPS PLECS models.
% These are representative 250 kVA module studies, not site or hardware tests.
% The default averaged solver remains variable-step ode45 to preserve earlier
% campaign methodology. An optional fixed-step ode4 mode is available for the
% LC filter candidate, where ode45 exhausted data-logging memory.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
    runSwitching (1,1) logical = true
    modelFolder (1,1) string = ""
    campaignTag (1,1) string = "campaign_20261206_rerun2"
    maxCases (1,1) double = Inf
    debugChannels (1,1) logical = false
    averageStep (1,1) double = 25e-6
    switchingStep (1,1) double = 2.5e-6
    averageSolver (1,1) string = "variable_ode45"
    fixedSolverStep (1,1) double = NaN
    circuitSampleStep (1,1) double = 10e-6
    selectedCase (1,1) string = ""
    sagDuration_s (1,1) double = 15e-3
    sagResidual_pu (1,1) double = 0.20
end

if strlength(modelFolder)==0
    modelFolder=fullfile(root,'10_Phase3_Models','PLECS_UPS');
end
assert(isfolder(modelFolder),'phase3:ModelFolder','Model folder not found: %s',modelFolder);
assert(~isempty(regexp(char(campaignTag),'^[A-Za-z0-9_-]+$','once')), ...
    'phase3:CampaignTag','Campaign tag must be a simple folder name.');

assert(averageStep>0 && switchingStep>0,'phase3:StepSize','Simulation steps must be positive.');
assert(circuitSampleStep>0,'phase3:CircuitStep','PLECS circuit sample time must be positive.');
assert(any(averageSolver==["variable_ode45","fixed_ode4"]), ...
    'phase3:AveragedSolver','averageSolver must be variable_ode45 or fixed_ode4.');
if averageSolver=="fixed_ode4"
    assert(isfinite(fixedSolverStep) && fixedSolverStep>0, ...
        'phase3:FixedSolverStep','fixedSolverStep is required for fixed_ode4.');
    plecsCircuitStep = circuitSampleStep;
    assert(abs(averageStep/fixedSolverStep-round(averageStep/fixedSolverStep))<1e-9 && ...
           abs(plecsCircuitStep/fixedSolverStep-round(plecsCircuitStep/fixedSolverStep))<1e-9, ...
        'phase3:FixedStepAlignment', ...
        'Fixed solver step must divide both control step %.17g and PLECS circuit step %.17g.', ...
        averageStep,plecsCircuitStep);
    assert(abs(averageStep/plecsCircuitStep-round(averageStep/plecsCircuitStep))<1e-9, ...
        'phase3:CircuitControllerAlignment', ...
        'PLECS circuit sample time %.17g must divide controller period %.17g.', ...
        plecsCircuitStep,averageStep);
end
dtAvg = averageStep;
dtSw = switchingStep;
tStop = 0.12;
if startsWith(selectedCase,"EXT_")
    assert(sagDuration_s>0 && sagDuration_s<=0.100, ...
        'phase31:FaultDuration','Extended sag duration must be in (0,100 ms].');
    assert(sagResidual_pu>=0 && sagResidual_pu<=1, ...
        'phase31:FaultResidual','Sag residual voltage must be in [0,1] pu.');
    tStop=max(tStop,0.040+sagDuration_s+0.040);
end
campaignDir = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development',campaignTag);
if ~isfolder(campaignDir), mkdir(campaignDir); end
effectiveCircuitSampleStep = NaN;
if averageSolver=="fixed_ode4", effectiveCircuitSampleStep=circuitSampleStep; end
cfg = table(string(campaignTag),averageStep,switchingStep,fixedSolverStep, ...
    effectiveCircuitSampleStep,averageSolver,selectedCase,sagDuration_s,sagResidual_pu, ...
    'VariableNames',{'CampaignTag','ControllerSampleTime_s','SwitchingSolverStep_s', ...
    'SimulinkFixedStep_s','PLECSCircuitSampleTime_s','AveragedSolver','SelectedCase', ...
    'SagDuration_s','SagResidual_pu'});
cfgFile=fullfile(campaignDir,'Campaign_Configuration.csv');
if isfile(cfgFile)
    prior=readtable(cfgFile,'TextType','string');
    if strlength(selectedCase)>0 && ismember('SelectedCase',prior.Properties.VariableNames)
        prior=prior(prior.SelectedCase~=selectedCase,:);
    end
    cfg=[prior;cfg];
end
writetable(cfg,cfgFile);
if plecs('checkout') ~= 1
    error('phase3:PLECSCheckout','PLECS license checkout did not succeed.');
end

cases = table(["AVG_Normal_SOC80";"AVG_Sag_SOC80";"AVG_Sag_SOC25";"AVG_Sag_SOC90"], ...
    repmat("Averaged",4,1),[0.80;0.80;0.25;0.90],[0;1;1;1], ...
    'VariableNames',{'CaseID','Variant','InitialSOC','FaultMode'});
if startsWith(selectedCase,"EXT_")
    cases=table(selectedCase,"Averaged",0.80,1, ...
        'VariableNames',cases.Properties.VariableNames);
end
if runSwitching
    cases = [cases; table("SW_Sag_SOC80","Switching",0.80,1, ...
        'VariableNames',cases.Properties.VariableNames)];
end
if strlength(selectedCase)>0
    keep = cases.CaseID==selectedCase;
    assert(any(keep),'phase3:UnknownCase','Unknown case selection: %s',selectedCase);
    cases = cases(keep,:);
end
if isfinite(maxCases)
    assert(maxCases>=1 && maxCases==fix(maxCases),'phase3:MaxCases','maxCases must be a positive integer or Inf.');
    cases=cases(1:min(height(cases),maxCases),:);
end

recordTemplate = struct('CaseID',"",'Status',"NotRun",'Message',"", ...
    'Metrics',table(),'Checks',table(),'PLECSMode',"",'Variant',"", ...
    'InitialSOC',NaN,'FaultMode',NaN,'SampleTime_s',NaN,'StopTime_s',NaN,'ModelFile',"");
records = repmat(recordTemplate,height(cases),1);
for k = 1:height(cases)
    id = cases.CaseID(k);
    checkpoint = fullfile(campaignDir,id+".mat");
    if isfile(checkpoint)
        cached = load(checkpoint);
        if isfield(cached,'record') && cached.record.Status == "PASS"
            records(k) = cached.record;
            fprintf('Using completed checkpoint %s\n',id);
            continue
        end
    end
    fprintf('Starting %s\n',id);
    try
        variant = cases.Variant(k);
        model = "Phase3_PLECS_Online_UPS_"+variant;
        modelFile = fullfile(modelFolder,model+".slx");
        assert(isfile(modelFile),'phase3:MissingPLECSModel','Missing model: %s',modelFile);
        if bdIsLoaded(model), close_system(model,0); end
        load_system(modelFile);
        closeModel = onCleanup(@() closeLoadedModel(model));
        circuit = model+"/Electrical module circuit";
        cscript = circuit+"/UPS supervisor, PWM and battery states";
        dt = dtAvg;
        if variant == "Switching", dt = dtSw; end
        plecs('set',char(cscript),'Ts',sprintf('%.17g',dt));
        if startsWith(selectedCase,"EXT_")
            phase31_configure_ups_sag(cscript,sagDuration_s,sagResidual_pu);
        end
        plecs('set',char(cscript),'Parameters',sprintf('%.17g, %d, %.17g, %d, %d', ...
            dt,double(variant=="Switching"),cases.InitialSOC(k),cases.FaultMode(k),double(debugChannels)));
        if variant=="Averaged" && averageSolver=="fixed_ode4"
            plecs('set',char(circuit),'SampleTime',sprintf('%.17g',circuitSampleStep));
        end
        actualCircuitSampleStep = str2double(plecs('get',char(circuit),'SampleTime'));
        if variant=="Averaged" && averageSolver=="fixed_ode4"
            assert(abs(actualCircuitSampleStep-circuitSampleStep)<=max(1e-12,1e-9*circuitSampleStep), ...
                'phase3:CircuitStepReadback','PLECS circuit sample time readback differs from requested value.');
        end
        actualCircuitMode = string(plecs('get',char(circuit),'CircuitModel'));
        % PLECS Continuous State-Space requires a variable-step Simulink solver.
        % For the fixed-step diagnostic, select PLECS Discrete State-Space so
        % non-sampled electrical events use PLECS's physical-model
        % discretization instead of unsupported Simulink zero-crossing logic.
        if variant == "Averaged" && averageSolver == "fixed_ode4" && ...
                actualCircuitMode ~= "DiscStateSpace"
            plecs('set',char(circuit),'CircuitModel','DiscStateSpace');
            actualCircuitMode = string(plecs('get',char(circuit),'CircuitModel'));
        end
        if variant == "Switching"
            assert(strcmpi(actualCircuitMode,"DiscStateSpace"), ...
                'phase3:WrongPLECSMode','Switching model is %s, expected DiscStateSpace.',actualCircuitMode);
            in = Simulink.SimulationInput(model);
            in = in.setModelParameter('StopTime',sprintf('%.17g',tStop), ...
                'SolverType','Fixed-step','Solver','ode4','FixedStep',sprintf('%.17g',dt), ...
                'MaxStep',sprintf('%.17g',dt),'ReturnWorkspaceOutputs','on');
        else
            expectedAverageMode = "ContStateSpace";
            if averageSolver == "fixed_ode4", expectedAverageMode = "DiscStateSpace"; end
            assert(strcmpi(actualCircuitMode,expectedAverageMode), ...
                'phase3:WrongPLECSMode','Averaged model is %s, expected %s.', ...
                actualCircuitMode,expectedAverageMode);
            in = Simulink.SimulationInput(model);
            if averageSolver=="fixed_ode4"
                in = in.setModelParameter('StopTime',sprintf('%.17g',tStop), ...
                    'SolverType','Fixed-step','Solver','ode4','FixedStep',sprintf('%.17g',fixedSolverStep), ...
                    'ReturnWorkspaceOutputs','on');
            else
                in = in.setModelParameter('StopTime',sprintf('%.17g',tStop), ...
                    'SolverType','Variable-step','Solver','ode45','MaxStep',sprintf('%.17g',dt), ...
                    'RelTol','1e-6','AbsTol','1e-8','ReturnWorkspaceOutputs','on');
            end
        end
        simOut = sim(in);
        raw = simOut.get('Phase3UPSRaw');
        isUtilityCommandDiagnostic=contains(modelFolder,"utility_command_diagnostic");
        [trace,rawCheck] = convertRaw(raw,isUtilityCommandDiagnostic,debugChannels);
        metrics = calculateMetrics(trace,cases.InitialSOC(k),cases.FaultMode(k),variant,dt,tStop);
        checks = validateTrace(trace,metrics,rawCheck,cases.InitialSOC(k),cases.FaultMode(k),variant,tStop);
        record=recordTemplate;
        record.CaseID=id; record.Status="PASS"; record.Message="";
        record.Metrics=metrics; record.Checks=checks; record.PLECSMode=actualCircuitMode;
        record.Variant=variant; record.InitialSOC=cases.InitialSOC(k);
        record.FaultMode=cases.FaultMode(k); record.SampleTime_s=dt;
        record.StopTime_s=tStop; record.ModelFile=modelFile;
        if any(~checks.Passed)
            record.Status = "REVIEW";
            record.Message = strjoin(checks.Check(~checks.Passed),'; ');
        end
        save(checkpoint,'record','trace','-v7.3');
        writetable(trace,fullfile(campaignDir,id+"_trace.csv"));
        writetable(checks,fullfile(campaignDir,id+"_checks.csv"));
        saveFigure(trace,metrics,campaignDir,id);
        records(k)=record;
        fprintf('%s complete: %s; %d checks, %d passed\n',id,record.Status, ...
            height(checks),sum(checks.Passed));
        clear closeModel
    catch ME
        rec=recordTemplate; rec.CaseID=id; rec.Status="FAIL";
        rec.Message=getReport(ME,'extended','hyperlinks','off');
        records(k)=rec;
        if isfile(checkpoint)
            save(checkpoint,'rec','-append');
        else
            save(checkpoint,'rec','-v7.3');
        end
        fid=fopen(fullfile(campaignDir,id+"_failure.txt"),'w');
        if fid>=0, fprintf(fid,'%s\n',rec.Message); fclose(fid); end
        fprintf(2,'%s failed: %s\n',id,ME.message);
        if exist('closeModel','var'), clear closeModel; end
    end
end

campaign = records;
save(fullfile(campaignDir,'campaign_checkpoint.mat'),'campaign','records','cases','-v7.3');
writeCampaignTables(records,campaignDir);
fprintf('Campaign files: %s\n',campaignDir);
end

function closeLoadedModel(model)
if bdIsLoaded(model), close_system(model,0); end
end

function [trace,check] = convertRaw(raw,isUtilityCommandDiagnostic,debugChannels)
assert(isa(raw,'timeseries'),'phase3:RawType','Expected Phase3UPSRaw to be a timeseries.');
t=double(raw.Time(:)); y=squeeze(double(raw.Data));
if size(y,1)~=numel(t) && size(y,2)==numel(t), y=y.'; end
assert(size(y,1)==numel(t),'phase3:RawShape','PLECS times and data dimensions disagree.');
assert(size(y,2)==30,'phase3:ChannelCount','Expected 30 native output channels, got %d.',size(y,2));
[t,ix]=unique(t,'last'); y=y(ix,:);
names={'GridIA_A','GridIB_A','GridIC_A','DCLink_V','Battery_A', ...
    'LoadVA_V','LoadVB_V','LoadVC_V','SOC','ProtectionTrip','LoadPowerCommand_W', ...
    'PoleA_V','PoleB_V','PoleC_V','UtilityVA_V','UtilityVB_V','UtilityVC_V', ...
    'GridBreakerClosed','GateAH','GateAL','GateBH','GateBL','GateCH','GateCL', ...
    'LoadIA_A','LoadIB_A','LoadIC_A','RectifierDCCurrent_A','BatteryDCCurrent_A', ...
    'InverterDCCurrent_A'};
if isUtilityCommandDiagnostic
    names(19:21)={'UtilityCommandVA_V','UtilityCommandVB_V','UtilityCommandVC_V'};
end
if debugChannels
    names(19:24)={'DiagVdcFeedback_V','DiagMeasuredPower_W','DiagPowerDemand_W', ...
        'DiagRequiredDcPower_W','DiagGridPower_W','DiagBatteryBusPower_W'};
end
trace=array2table([t,y],'VariableNames',[{'Time_s'},names]);
trace.BatteryTerminal_V=deriveBatteryTerminalVoltage(t,trace.SOC,trace.Battery_A);
check=struct('Finite',all(isfinite([t;y(:)])),'Channels',size(y,2), ...
    'Start_s',t(1),'End_s',t(end),'Samples',numel(t));
end

function vbat=deriveBatteryTerminalVoltage(t,soc,ibat)
% Reconstruct the model's first-order polarization state from the logged
% terminal current. Battery terminal voltage is a derived signal, not a PLECS
% voltage sensor channel in the public 30-channel interface.
R0=0.020; R1=0.003; tau=0.1;
pol=zeros(size(t));
for k=2:numel(t)
    h=t(k)-t(k-1);
    a=exp(-h/tau);
    pol(k)=a*pol(k-1)+R1*(1-a)*ibat(k-1);
end
vbat=600+125*soc-R0*ibat-pol;
end

function m=calculateMetrics(x,soc0,faultMode,variant,dt,tStop)
t=x.Time_s;
v=x{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}};
i=x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}};
vg=x{:,{'UtilityVA_V','UtilityVB_V','UtilityVC_V'}};
ig=x{:,{'GridIA_A','GridIB_A','GridIC_A'}};
theta=2*pi*50*t;
ca=[cos(theta),cos(theta-2*pi/3),cos(theta+2*pi/3)];
sa=[sin(theta),sin(theta-2*pi/3),sin(theta+2*pi/3)];
vd=(2/3)*sum(v.*ca,2); vq=-(2/3)*sum(v.*sa,2);
pOut=sum(v.*i,2);
pGrid=sum(vg.*ig,2);
pLoadLoss=0.005*sum(i.^2,2);
vdc=x.DCLink_V;
eCap=0.5*0.020*vdc.^2;
iRect=x.RectifierDCCurrent_A;
iBatDC=x.BatteryDCCurrent_A;
iInv=x.InverterDCCurrent_A;
dcKclPower=vdc.*(iRect+iBatDC-iInv);
capDelta=eCap(end)-eCap(1);
dcResidual=trapz(t,dcKclPower)-capDelta;
dcTransferred=trapz(t,abs(vdc.*iRect)+abs(vdc.*iBatDC)+abs(vdc.*iInv));
gridWindow=t>=0.020 & t<0.040;
postFault=t>=0.060 & t<0.080;
postStep=t>=0.100 & t<=tStop;
faultWindow=t>=0.040 & t<0.055;
currentRms=sqrt(mean(sum(i.^2,2)/3));
gridCurrentRms=sqrt(mean(sum(ig.^2,2)/3));
loadPowerAvg=@(mask) mean(pOut(mask),'omitnan');
% Regulation is evaluated from the 50 Hz synchronous fundamental. Averaging
% vd and vq over one nominal cycle rejects the 16 kHz PWM carrier; averaging
% hypot(vd,vq) would incorrectly count switching ripple as fundamental voltage.
vFundRms=@(mask) hypot(mean(vd(mask),'omitnan'),mean(vq(mask),'omitnan'))/sqrt(2);
vTotalRms=@(mask) sqrt(mean(sum(v(mask,:).^2,2)/3,'omitnan'));
vThdPct=@(mask) 100*sqrt(max(vTotalRms(mask)^2-vFundRms(mask)^2,0))/max(vFundRms(mask),eps);
outPeak=max(abs(i),[],'all');
trip=max(x.ProtectionTrip);
openCount=sum(x.GridBreakerClosed<0.5);
soc=x.SOC;
battI=x.Battery_A;
battPower=x.BatteryTerminal_V.*battI;
m=table(soc0,string(variant),faultMode,tStop,dt,numel(t), ...
    vFundRms(gridWindow),vFundRms(postFault),vFundRms(postStep), ...
    vTotalRms(gridWindow),vTotalRms(postFault),vTotalRms(postStep), ...
    vThdPct(gridWindow),vThdPct(postFault),vThdPct(postStep), ...
    loadPowerAvg(gridWindow),loadPowerAvg(postStep), ...
    currentRms,gridCurrentRms,outPeak,max(abs(battI)),max(battI),min(battI), ...
    max(battPower),max(-battPower),trapz(t,battPower), ...
    min(vdc),max(vdc),min(soc),max(soc),trip,openCount, ...
    dcResidual,dcResidual/max(1,dcTransferred),capDelta, ...
    trapz(t,pGrid),trapz(t,pOut),trapz(t,pLoadLoss), ...
    mean(x.GridBreakerClosed(faultWindow),'omitnan'), ...
    'VariableNames',{'InitialSOC','Variant','FaultMode','StopTime_s','SampleTime_s','Samples', ...
    'OutputPhaseRMS_PreFault_V','OutputPhaseRMS_PostFault_V','OutputPhaseRMS_PostStep_V', ...
    'OutputPhaseTotalRMS_PreFault_V','OutputPhaseTotalRMS_PostFault_V','OutputPhaseTotalRMS_PostStep_V', ...
    'OutputVoltageTHD_PreFault_pct','OutputVoltageTHD_PostFault_pct','OutputVoltageTHD_PostStep_pct', ...
    'OutputPower_PreFault_W','OutputPower_PostStep_W','OutputCurrent_RMS_A','GridCurrent_RMS_A', ...
    'OutputCurrent_Peak_A','BatteryCurrent_AbsPeak_A','BatteryDischarge_Peak_A','BatteryCharge_Peak_A', ...
    'BatteryPower_DischargePeak_W','BatteryPower_ChargePeak_W','BatteryTerminalEnergy_J', ...
    'DCLink_Min_V','DCLink_Max_V','SOC_Min','SOC_Max','ProtectionTrip','GridOpenSamples', ...
    'DCEnergyResidual_J','DCEnergyResidualFraction','DCCapacitorEnergyChange_J', ...
    'GridEnergy_AC_J','LoadEnergy_AC_J','OutputFilterCopperLoss_J','GridClosedFraction_Fault'});
end

function checks=validateTrace(x,m,raw,soc0,faultMode,variant,tStop)
row={}; values=[]; limits=[]; passed=[]; notes=strings(0,1);
battPower=x.BatteryTerminal_V.*x.Battery_A;
ready=x.LoadPowerCommand_W>1.0;
readyIx=find(ready);
if isempty(readyIx)
    vdcReady=NaN;
    readyStart=NaN;
else
    vdcReady=x.DCLink_V(readyIx);
    readyStart=x.Time_s(readyIx(1));
end
add("Finite data and channels",double(raw.Finite),1,raw.Finite, ...
    "30 native channels finite; terminal voltage is reconstructed from the battery ECM equation");
add("Stop-time coverage",raw.End_s,tStop-1e-8,raw.End_s>=tStop-1e-8,"simulation reached requested end time");
add("SOC within configured limits",min(x.SOC),0.20,min(x.SOC)>=0.20-1e-9,"SOC minimum 0.20");
add("SOC does not exceed maximum",max(x.SOC),0.90,max(x.SOC)<=0.90+1e-9,"SOC maximum 0.90");
add("Battery discharge current ceiling",max(x.Battery_A),450,max(x.Battery_A)<=450+1e-6,"450 A assumed discharge limit");
add("Battery charging current ceiling",max(-x.Battery_A),60,max(-x.Battery_A)<=60+1e-6,"60 A assumed charging limit");
add("Battery terminal voltage physically bounded",max([max(x.BatteryTerminal_V)-750,600-min(x.BatteryTerminal_V),0]),0, ...
    min(x.BatteryTerminal_V)>=600-1e-6 && max(x.BatteryTerminal_V)<=750+1e-6, ...
    "Equivalent-circuit terminal voltage lies within assumed 600 to 750 V pack range");
add("Rectifier DC current limit",max(x.RectifierDCCurrent_A),380, ...
    max(x.RectifierDCCurrent_A)<=380+1e-6,"380 A averaged rectifier DC-port precharge limit");
add("Battery DC/DC current limit",max(abs(x.BatteryDCCurrent_A)),450, ...
    max(abs(x.BatteryDCCurrent_A))<=450+1e-6,"450 A DC-link port current limit");
add("Battery discharge power ceiling",max(battPower),300e3,max(battPower)<=300e3+1,"300 kW terminal discharge ceiling from Vbat × Ibat");
add("Battery charge power ceiling",max(-battPower),25e3,max(-battPower)<=25e3+1,"25 kW terminal charge ceiling from Vbat × Ibat");
if soc0>=0.90-1e-10
    add("High-SOC charge rejection",max(-x.Battery_A),1e-6,max(-x.Battery_A)<=1e-6, ...
        "charge command inhibited at SOC maximum");
end
add("DC-link precharge interlock",readyStart,0.010, ...
    any(ready) && readyStart<=0.010 && min(vdcReady)>=700-1e-6, ...
    "load command remains zero until DC link exceeds 700 V for 1 ms; output startup ramp then enables load");
add("DC-link operating window after ready",max([560-min(vdcReady),max(vdcReady)-880,0]),0, ...
    any(ready) && min(vdcReady)>=560-1e-6 && max(vdcReady)<=880+1e-6, ...
    "560 to 880 V supervisory window while inverter load is enabled");
add("No UPS protection latch",max(x.ProtectionTrip),0,max(x.ProtectionTrip)<0.5,"trip is latched at 1");
add("Output phase peak below trip threshold",max(abs(x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}}),[],'all'), ...
    1.55*sqrt(2)*250e3/(sqrt(3)*400), ...
    max(abs(x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}}),[],'all')<=1.55*sqrt(2)*250e3/(sqrt(3)*400), ...
    "1.55 times rated phase-current peak trip threshold");
add("Grid-current rms below 1.15 pu",m.GridCurrent_RMS_A(1),1.15*250e3/(sqrt(3)*400), ...
    m.GridCurrent_RMS_A(1)<=1.15*250e3/(sqrt(3)*400)*1.02,"assumed 1.15 pu input limit");
add("DC link integral current balance",abs(m.DCEnergyResidual_J(1)), ...
    max(0.02*abs(m.DCCapacitorEnergyChange_J(1)),0.01*trapz(x.Time_s, ...
    abs(x.DCLink_V.*x.InverterDCCurrent_A))), ...
    abs(m.DCEnergyResidualFraction(1))<=0.02,"integrated DC port current versus capacitor energy");
if faultMode>0
    add("Utility breaker opens during sag",m.GridClosedFraction_Fault(1),0.25, ...
        m.GridClosedFraction_Fault(1)<=0.25,"undervoltage debounce 2 ms; no automatic reclose");
else
    add("Utility remains connected without sag",min(x.GridBreakerClosed),1, ...
        min(x.GridBreakerClosed)>0.5,"normal-mode connection permissive");
end
add("Output voltage within 5% pre-fault",abs(m.OutputPhaseRMS_PreFault_V(1)-400/sqrt(3)), ...
    0.05*400/sqrt(3),abs(m.OutputPhaseRMS_PreFault_V(1)-400/sqrt(3))<=0.05*400/sqrt(3), ...
    "50 Hz positive-sequence fundamental RMS over one nominal cycle; switching ripple is reported separately");
add("Output voltage within 5% post-fault",abs(m.OutputPhaseRMS_PostFault_V(1)-400/sqrt(3)), ...
    0.05*400/sqrt(3),abs(m.OutputPhaseRMS_PostFault_V(1)-400/sqrt(3))<=0.05*400/sqrt(3), ...
    "50 Hz positive-sequence fundamental RMS over one nominal cycle after the fault clears");
add("Output voltage within 5% after GPU step",abs(m.OutputPhaseRMS_PostStep_V(1)-400/sqrt(3)), ...
    0.05*400/sqrt(3),abs(m.OutputPhaseRMS_PostStep_V(1)-400/sqrt(3))<=0.05*400/sqrt(3), ...
    "50 Hz positive-sequence fundamental RMS over one nominal cycle after the synthetic GPU load step");
if variant=="Switching"
    thdPeak=max([m.OutputVoltageTHD_PreFault_pct(1),m.OutputVoltageTHD_PostFault_pct(1), ...
        m.OutputVoltageTHD_PostStep_pct(1)]);
    add("Switching output voltage THD below 5% design target",thdPeak,5,thdPeak<=5, ...
        "project design target, not a claimed standards-compliance limit; calculated from total RMS and 50 Hz fundamental");
end
neutralResidual=max(abs(sum(x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}},2)));
add("Three-wire neutral current balance",neutralResidual,0.05,neutralResidual<=0.05, ...
    "phase-current sum remains below 50 mA with high-value numerical neutral references");
add("Base-load active power",abs(m.OutputPower_PreFault_W(1)-200e3),10e3, ...
    abs(m.OutputPower_PreFault_W(1)-200e3)<=10e3,"derived 200 kW, 0.99 pf RL load");
add("GPU-step active power",abs(m.OutputPower_PostStep_W(1)-247.5e3),12.5e3, ...
    abs(m.OutputPower_PostStep_W(1)-247.5e3)<=12.5e3,"derived 47.5 kW synthetic step");
checks=table(string(row(:)),values(:),limits(:),logical(passed(:)),notes(:), ...
    'VariableNames',{'Check','Value','Limit','Passed','Interpretation'});

    function add(name,value,limitValue,pass,note)
        row{end+1}=name; values(end+1)=value; limits(end+1)=limitValue;
        passed(end+1)=pass; notes(end+1,1)=string(note);
    end
end

function saveFigure(x,m,out,id)
tiled=tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
f=ancestor(tiled,'figure'); f.Color='w'; f.Position=[100 100 1500 920];
ax=nexttile; hold(ax,'on');
plot(ax,x.Time_s,x.LoadVA_V,'LineWidth',0.9); plot(ax,x.Time_s,x.LoadVB_V,'LineWidth',0.9);
plot(ax,x.Time_s,x.LoadVC_V,'LineWidth',0.9); xline(ax,0.04,'--'); xline(ax,0.055,'--'); xline(ax,0.08,':');
grid(ax,'on'); xlabel(ax,'Time (s)'); ylabel(ax,'Phase voltage (V)');
title(ax,'Critical-load voltage; dashed = utility sag, dotted = GPU step');
legend(ax,{'V_a','V_b','V_c'},'Location','best');
ax=nexttile; yyaxis(ax,'left'); plot(ax,x.Time_s,x.DCLink_V,'LineWidth',1.0); ylabel(ax,'DC link (V)');
yyaxis(ax,'right'); plot(ax,x.Time_s,100*x.SOC,'LineWidth',1.0); ylabel(ax,'SOC (%)');
grid(ax,'on'); xlabel(ax,'Time (s)'); title(ax,'DC link and battery state');
ax=nexttile; hold(ax,'on');
plot(ax,x.Time_s,x.LoadIA_A,'LineWidth',0.85); plot(ax,x.Time_s,x.Battery_A,'LineWidth',0.9);
plot(ax,x.Time_s,x.GridIA_A,'LineWidth',0.8); grid(ax,'on'); xlabel(ax,'Time (s)'); ylabel(ax,'Current (A)');
title(ax,'Load, battery and utility phase currents'); legend(ax,{'Load i_a','Battery','Grid i_a'},'Location','best');
ax=nexttile; hold(ax,'on');
pout=sum(x{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}}.*x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}},2)/1000;
plot(ax,x.Time_s,pout,'LineWidth',1.0); plot(ax,x.Time_s,x.LoadPowerCommand_W/1000,'--','LineWidth',1.0);
plot(ax,x.Time_s,x.DCLink_V.*x.InverterDCCurrent_A/1000,':','LineWidth',0.9);
grid(ax,'on'); xlabel(ax,'Time (s)'); ylabel(ax,'Power (kW)');
title(ax,sprintf('Power response | DC energy residual %.3g J',m.DCEnergyResidual_J(1)));
legend(ax,{'Measured load P','Load command','Inverter DC-port P'},'Location','best');
title(tiled,"PLECS UPS | "+id,'Interpreter','none');
exportgraphics(f,fullfile(out,id+"_validation.png"),'Resolution',300);
close(f);
end

function writeCampaignTables(records,out)
statusParts={}; metricParts={}; checkParts={};
for k=1:numel(records)
    r=records(k);
    statusParts{end+1}=table(string(r.CaseID),string(r.Status),string(r.Message), ...
        string(r.Variant),r.InitialSOC,r.FaultMode,r.SampleTime_s,r.StopTime_s,string(r.PLECSMode), ...
        'VariableNames',{'CaseID','Status','Message','Variant','InitialSOC','FaultMode', ...
        'SampleTime_s','StopTime_s','PLECSMode'}); %#ok<AGROW>
    if ~isempty(r.Metrics), metricParts{end+1}=r.Metrics; end %#ok<AGROW>
    if ~isempty(r.Checks)
        c=r.Checks; c.CaseID=repmat(string(r.CaseID),height(c),1);
        c=movevars(c,'CaseID','Before',1); checkParts{end+1}=c; %#ok<AGROW>
    end
end
if isempty(statusParts), status=table(); else, status=vertcat(statusParts{:}); end
if isempty(metricParts), metrics=table(); else, metrics=vertcat(metricParts{:}); end
if isempty(checkParts), checks=table(); else, checks=vertcat(checkParts{:}); end
writetable(status,fullfile(out,'UPS_Campaign_Status.csv'));
writetable(metrics,fullfile(out,'UPS_Campaign_Metrics.csv'));
writetable(checks,fullfile(out,'UPS_Campaign_Checks.csv'));
end
