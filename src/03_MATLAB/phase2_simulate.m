function result = phase2_simulate(p,outputFolder,checkpointFolder)
%PHASE2_SIMULATE Execute system scenarios, numerical checks and controller comparisons.
arguments
    p struct
    outputFolder (1,1) string
    checkpointFolder (1,1) string = ""
end
if ~isfolder(outputFolder)
    mkdir(outputFolder);
end
c = phase2_control_settings(p);
cases = phase2_cases(p);
controllers = ["GFL","Droop","VSM"];
comparisonNames = ["Steady","WeakGrid","LoadStepUp","ThreePhaseFault", ...
    "LineToLineFault","IslandReclose","ThreePhaseFault_16ms", ...
    "ThreePhaseFault_20ms","ThreePhaseFault_24ms"];
refinementNames = ["LoadStepUp","WeakGrid","ThreePhaseFault", ...
    "LineToLineFault","IslandReclose","CurrentSaturation","ThreePhaseFault_20ms"];
dt = 0.00025;
source = strings(0,1);
if strlength(checkpointFolder)>0
    if ~isfolder(checkpointFolder)
        mkdir(checkpointFolder);
    end
    dependencies = ["phase2_simulate","phase2_run_case","phase2_cases","phase2_control_settings"];
    source = strings(size(dependencies));
    for k = 1:numel(dependencies)
        source(k) = string(fileread(which(dependencies(k))));
    end
end
runCount = numel(controllers)*(numel(cases)+numel(comparisonNames));
metrics = cell(runCount,1);
traces = cell(runCount,1);
checks = cell(runCount,1);
convergence = cell(numel(controllers)*numel(refinementNames),1);
index = 0;
fineIndex = 0;
for k = 1:numel(cases)
    a = cases(k);
    loadSets = "Recomputed";
    if ismember(a.name,comparisonNames)
        loadSets(end+1) = "Published_Eq19";
    end
    for loadSet = loadSets
        for controller = controllers
            index = index+1;
            refine = loadSet=="Recomputed" && ismember(a.name,refinementNames);
            caseDt = dt;
            % The 22 Hz GFM outer loop is intentionally re-evaluated at half
            % the nominal step during the hybrid island/reclose event. Its
            % 250/125 us comparison showed an event-sensitive nadir error;
            % the 125/62.5 us pair is the local accuracy check.
            if a.name=="IslandReclose" && loadSet=="Recomputed" && ...
                    ismember(controller,["Droop","VSM"])
                caseDt = dt/2;
            end
            [run,resumed] = getCase(p,c,a,controller,loadSet,caseDt,refine,checkpointFolder,source);
            metrics{index} = run.metrics;
            checks{index} = run.checks;
            traces{index} = run.trace;
            if refine
                fineIndex = fineIndex+1;
                convergence{fineIndex} = run.convergence;
            end
            fprintf('Campus %d/%d: %s %s %s, refinement %d, restored %d.\n', ...
                index,runCount,a.name,loadSet,controller,refine,resumed);
        end
    end
end
assert(index==runCount && fineIndex==numel(convergence),'phase2:Coverage','Scenario coverage changed.');
result = struct('traces',vertcat(traces{:}),'metrics',vertcat(metrics{:}), ...
    'checks',vertcat(checks{:}),'convergence',vertcat(convergence{:}), ...
    'scenarios',caseRegister(cases),'controlSettings',c,'timeStep_s',dt);
write(outputFolder,'Phase2_Averaged_Metrics',result.metrics);
write(outputFolder,'Phase2_Averaged_Checks',result.checks);
write(outputFolder,'Phase2_Averaged_Convergence',result.convergence);
write(outputFolder,'Phase2_Averaged_Scenarios',result.scenarios);
write(outputFolder,'Phase2_Controller_Settings',settingsTable(c));
% MAT retains every computed point. The review CSV is sampled each 5 ms.
trace = result.traces;
write(outputFolder,'Phase2_Averaged_Traces_5ms',trace(abs(trace.Time_s/0.005-round(trace.Time_s/0.005))<1e-8,:));
save(fullfile(outputFolder,'Phase2_Averaged_Raw.mat'),'result','-v7.3');
fprintf('Averaged evidence: %d principal cases, %d refinements, %d of %d checks passed.\n', ...
    index,fineIndex,nnz(result.checks.Passed),height(result.checks));
end

function [run,resumed] = getCase(p,c,a,controller,loadSet,dt,refine,folder,source)
resumed = false;
signature = struct('p',p,'control',c,'scenario',a,'controller',controller, ...
    'loadSet',loadSet,'step',dt,'refine',refine,'source',source,'matlab',version);
if strlength(folder)>0
    checkpoint = fullfile(folder,a.name+"_"+loadSet+"_"+controller+".mat");
    if isfile(checkpoint)
        cached = load(checkpoint,'signature','run');
        sameSignature = isequaln(signature,cached.signature);
        % A change to this orchestration function must not invalidate costly
        % case checkpoints when the numerical case solver is unchanged.
        % Source entries 2:end are the case definition, controller and
        % plant integrator functions; entry 1 is this run coordinator.
        if ~sameSignature && isequaln(rmfield(signature,'source'),rmfield(cached.signature,'source')) && ...
                isequaln(signature.source(2:end),cached.signature.source(2:end))
            sameSignature = true;
        end
        if sameSignature
            run = cached.run;
            if istable(run.convergence) && ...
                    all(ismember({'Scenario','Controller','Metric','Difference','Limit','Passed'}, ...
                    run.convergence.Properties.VariableNames))
                run.convergence = run.convergence(:, ...
                    {'Scenario','Controller','Metric','Difference','Limit','Passed'});
            end
            resumed = true;
            return
        end
    end
end
run.trace = phase2_run_case(p,c,a,controller,loadSet,dt);
run.metrics = summarize(run.trace,a,dt);
run.checks = assess(run.trace,p,c,a,dt);
run.convergence = table();
if refine
    fine = phase2_run_case(p,c,a,controller,loadSet,dt/2);
    run.convergence = checkResolution(run.metrics,summarize(fine,a,dt/2));
end
if strlength(folder)>0
    staged = string(tempname(folder))+".mat";
    save(staged,'signature','run','-v7');
    movefile(staged,checkpoint,'f');
end
end

function m = summarize(t,a,dt)
afterEvent = t.Time_s>=a.event_s-1e-10;
prefault = t.Time_s>=max(0,a.event_s-0.25) & t.Time_s<a.event_s-1e-10;
finalWindow = t.Time_s>=t.Time_s(end)-0.20;
couldMeasure = afterEvent & logical(t.PCC_Frequency_Valid);
frequency = t.Frequency_Hz;
frequencyNadir = min(frequency(couldMeasure),[],'omitnan');
if isempty(frequencyNadir)
    frequencyNadir = NaN;
end
n = round(0.100/dt);
rocof = (frequency(1+n:end)-frequency(1:end-n))/(n*dt);
preInvalid = [0;cumsum(~t.PCC_Frequency_Valid)];
windowValid = preInvalid(2+n:end)-preInvalid(1:end-n-1)==0;
usable = afterEvent(1+n:end) & windowValid;
peakRoCoF = max(abs(rocof(usable)),[],'omitnan');
if isempty(peakRoCoF)
    peakRoCoF = NaN;
end
vPre = mean(t.LV_Voltage_pu(prefault));
fFinal = mean(frequency(finalWindow),'omitnan');
vFinal = mean(t.LV_Voltage_pu(finalWindow));
% Settling is to each run's final operating point. The time from a known
% exogenous disturbance clear/last dispatch is used where available.
lastEvent = eventReference(a);
settling = NaN;
valid = logical(t.PCC_Frequency_Valid) & abs(t.LV_Voltage_pu-vFinal)<=0.02 & ...
    abs(frequency-fFinal)<=0.10 & t.Time_s>=lastEvent-1e-10;
lastInvalid = find(~valid,1,'last');
if isempty(lastInvalid)
    lastInvalid = 1;
end
if lastInvalid<numel(valid) && t.Time_s(end)-t.Time_s(lastInvalid+1)>=0.20-1e-10
    settling = t.Time_s(lastInvalid+1)-lastEvent;
end
fault = logical(t.Fault_On);
faultLV = NaN;
faultPCC = NaN;
recover = NaN;
faultSag = NaN;
if any(fault) || a.voltageSagDuration_s>0
    disturbanceDuration = max(a.faultDuration_s,a.voltageSagDuration_s);
    fault = fault | (afterEvent & t.Time_s<a.event_s+disturbanceDuration-1e-10);
    faultLV = min(t.LV_Voltage_pu(fault));
    faultPCC = min(t.PCC_Voltage_pu(fault));
    faultSag = longestRun(fault & t.LV_Voltage_pu<0.70,dt)*1000;
    post = t.Time_s>=a.event_s+disturbanceDuration-1e-10;
    recover = firstDwell(t.Time_s,post & t.LV_Voltage_pu>=0.90,0.05,dt) ...
        - a.event_s-disturbanceDuration;
    if isfinite(recover)
        recover = max(0,recover*1000);
    end
end
sag = longestRun(afterEvent & t.LV_Voltage_pu<0.70,dt)*1000;
criticalGap = max(0,t.Critical_Demand_MW-t.Critical_Served_MW);
recloseIndex = find(t.Circuit_Closed_This_Step,1);
reclose = NaN;
if ~isempty(recloseIndex)
    reclose = t.Time_s(recloseIndex);
end
m = table(t.Scenario(1),t.Controller(1),t.Load_Set(1),dt,frequencyNadir,peakRoCoF, ...
    min(t.LV_Voltage_pu(afterEvent)),min(t.PCC_Voltage_pu(afterEvent)), ...
    max(abs(t.LV_Voltage_pu(afterEvent)-vPre)),settling,max(0,max(t.LV_Voltage_pu(afterEvent))-vFinal), ...
    max(t.PCS_Current_pu),max(t.Fault_Current_pu),max(t.PCC_V2_pu), ...
    min(t.P_MW),max(t.P_MW),min(t.Q_MVAr),max(t.Q_MVAr),t.SOC(end), ...
    trapz(t.Time_s,criticalGap)/3.6,trapz(t.Time_s(afterEvent),criticalGap(afterEvent))/3.6, ...
    sag,faultSag,faultLV,faultPCC,recover, ...
    min(t.DC_Link_V),max(t.DC_Link_V),nnz(t.Current_Limited)*dt*1000, ...
    nnz(t.SOC_Limited)*dt*1000,nnz(t.Gate_Blocked)*dt*1000,reclose, ...
    max(abs(t.Power_Residual_MW)),max(abs(t.DC_Link_Residual_MW)),NaN,NaN, ...
    'VariableNames',{'Scenario','Controller','Load_Set','SampleTime_s','Nadir_Hz', ...
    'MaxAbsRoCoF_Hz_s','Min_LV_pu','Min_PCC_pu','Max_LV_Deviation_pu','Settling_s', ...
    'Overshoot_LV_pu','Peak_Current_pu','Peak_Fault_Current_pu','Peak_PCC_V2_pu', ...
    'Min_P_MW','Max_P_MW','Min_Q_MVAr','Max_Q_MVAr','Final_SOC', ...
    'Critical_ENS_kWh','Event_Critical_ENS_kWh','Longest_LV_Sag_ms','Fault_On_LV_Sag_ms', ...
    'Fault_On_Min_LV_pu','Fault_On_Min_PCC_pu','Recovered_LV090_ms','Min_DC_Link_V', ...
    'Max_DC_Link_V','Current_Limit_ms','SOC_Limit_ms','Gate_Blocked_ms','Reclose_Time_s', ...
    'Max_AC_Residual_MW','Max_DC_Residual_MW','Voltage_THD_pct','Current_THD_pct'});
end

function out = assess(t,p,c,a,dt)
names = ["Finite electrical channels";"AC nodal active power balance (MW)"; ...
    "DC capacitor power balance (MW)";"Battery SOC ampere-hour ledger"; ...
    "SOC below minimum";"SOC above maximum";"Current-reference excess (pu RMS)"; ...
    "Unblocked step following an RMS current trip";"Unblocked step following a DC-link trip"; ...
    "Battery terminal power excess (MW)"];
required = {'PCC_Voltage_pu','LV_Voltage_pu','P_MW','Q_MVAr','DC_Link_V','PCS_Current_pu','SOC'};
allVoltage = t.DC_Link_V;
current = t.Battery_Current_A(1:end-1);
effective = max(current,0)/p.etaDischarge+min(current,0)*p.etaCharge;
expected = -sum(effective)*dt/(p.batt_Ah*3600);
trip = t.PCS_Current_pu(1:end-1)>c.currentTripRMS_pu;
dcTrip = allVoltage(1:end-1)<c.dcUnder_V | allVoltage(1:end-1)>c.dcOver_V;
limits = [0;1e-8;1e-7;1e-9;1e-10;1e-10;1e-9;0;0;0.01];
value = [nnz(~isfinite(t{:,required}));max(abs(t.Power_Residual_MW)); ...
    max(abs(t.DC_Link_Residual_MW));abs(t.SOC(end)-t.SOC(1)-expected); ...
    max(0,p.socMin-min(t.SOC));max(0,max(t.SOC)-p.socMax); ...
    max(0,max(t.PCS_Reference_Current_pu)-p.Imax_pu); ...
    nnz(trip & ~t.Gate_Blocked(2:end));nnz(dcTrip & ~t.Gate_Blocked(2:end)); ...
    max(0,max(abs(t.Battery_Power_MW))-p.Pbatt_MW)];
if a.faultDuration_s>0 || a.voltageSagDuration_s>0
    mask = t.Time_s>=a.event_s-1e-10 & t.LV_Voltage_pu<0.70;
    names(end+1) = "LV sag duration beneath 0.70 pu (ms)";
    limits(end+1) = 20;
    value(end+1) = longestRun(mask,dt)*1000;
end
if isfinite(a.island_s)
    names(end+1) = "Supervised reconnection missing";
    limits(end+1) = 0;
    value(end+1) = double(~any(t.Circuit_Closed_This_Step));
end
n = numel(names);
out = table(repmat(t.Scenario(1),n,1),repmat(t.Controller(1),n,1), ...
    repmat(t.Load_Set(1),n,1),names,value,limits,value<=limits+1e-10, ...
    'VariableNames',{'Scenario','Controller','Load_Set','Check','Value','Limit','Passed'});
end

function out = checkResolution(coarse,fine)
names = ["Min_LV_pu";"Nadir_Hz";"Peak_Current_pu"; ...
    "Event_Critical_ENS_kWh";"Longest_LV_Sag_ms";"Final_SOC"];
limits = [0.015;0.15;0.04;0.6;1;0.00001];
delta = zeros(size(names));
for k = 1:numel(names)
    delta(k) = abs(fine.(names(k))-coarse.(names(k)));
end
n = numel(names);
out = table(repmat(coarse.Scenario,n,1),repmat(coarse.Controller,n,1),names,delta,limits, ...
    isfinite(delta) & delta<=limits, ...
    'VariableNames',{'Scenario','Controller','Metric','Difference','Limit','Passed'});
end

function t = eventReference(a)
t = a.event_s+max(a.faultDuration_s,a.voltageSagDuration_s);
if a.frequencyDip_Hz~=0
    t = a.event_s+0.90;
end
if a.dispatchSecond_MW~=a.dispatchEvent_MW
    t = a.secondEvent_s;
end
if isfinite(a.reclose_s)
    t = a.reclose_s;
end
end

function d = longestRun(mask,dt)
edge = diff([false;mask;false]);
d = max([0;find(edge<0)-find(edge>0)])*dt;
end

function t = firstDwell(time,mask,duration,dt)
edge = diff([false;mask;false]);
start = find(edge>0);
stop = find(edge<0);
valid = find((stop-start)*dt>=duration-1e-10,1);
t = NaN;
if ~isempty(valid)
    t = time(start(valid));
end
end

function t = caseRegister(cases)
t = struct2table(cases);
t.Fault_R_pu = real(t.faultZ_pu);
t.Fault_X_pu = imag(t.faultZ_pu);
t = removevars(t,'faultZ_pu');
end

function t = settingsTable(c)
keys = string(fieldnames(c));
values = strings(size(keys));
for k = 1:numel(keys)
    values(k) = mat2str(c.(keys(k)),14);
end
t = table(keys,values,'VariableNames',{'Controller_parameter','Value'});
end

function write(folder,name,t)
writetable(t,fullfile(folder,name+".csv"));
end
