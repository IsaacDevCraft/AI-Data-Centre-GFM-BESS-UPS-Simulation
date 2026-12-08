function result = run_phase2_plecs(root, out, mode)
%RUN_PHASE2_PLECS Execute native 50 Hz averaged and switched module cases.
arguments
    root (1,1) string
    out (1,1) string
    mode (1,1) string {mustBeMember(mode,["all","averaged","switching","equivalent"])} = "all"
end
if isempty(which('plecslib'))
    path = string(getenv('GFM_PLECS_ROOT'));
    assert(strlength(path)>0 && isfile(fullfile(path,'plecslib.slx')), ...
        'phase2:PlecsPath','Add PLECS Blockset or set GFM_PLECS_ROOT.');
    addpath(path);
end
assert(plecs('checkout')==1,'phase2:PlecsLicense','PLECS license check failed.');
if ~isfolder(out), mkdir(out); end
if mode=="averaged"
    result = runOnlyAveraged(root,out);
    return
elseif mode=="equivalent"
    result = runPWMEquivalent(root,out);
    return
elseif mode=="switching"
    result = runOnlySwitching(root,out);
    return
elseif mode=="all"
    result.averaged = runOnlyAveraged(root,out);
    result.switching = runOnlySwitching(root,out);
    return
end
step = [12.5e-6,1.25e-6,0.625e-6,1.25e-6];
variant = ["Averaged","Switching","Switching","Switching"];
scenario = [1,1,1,2];
terminalTime = [0.38,0.38,0.38,0.24];
records = cell(1,numel(step));
metrics = cell(2,numel(step)-1);
for n = 1:numel(step)
    fprintf('Native PLECS %s, scenario %d, %.3f us.\n',variant(n),scenario(n),step(n)*1e6);
    try
        records{n} = runCircuit(root,variant(n),scenario(n),step(n),terminalTime(n));
    catch failure
        % An unavailable later case must leave the completed native records usable.
        completed = find(~cellfun(@isempty,records));
        if ~isempty(completed)
            partialRecords = records(completed);
            partialMetrics = vertcat(metrics{:});
            save(fullfile(out,'PLECS_Module_Partial.mat'),'completed','partialRecords','partialMetrics', ...
                'variant','step','scenario');
            if ~isempty(partialMetrics)
                writetable(partialMetrics,fullfile(out,'PLECS_Module_Partial_Metrics.csv'));
            end
        end
        rethrow(failure);
    end
    if n<4
        metrics{1,n} = measures(records{n},variant(n),step(n),"Discharge",[0.13,0.21]);
        metrics{2,n} = measures(records{n},variant(n),step(n),"Charge",[0.30,0.38]);
    end
end
result.metrics = vertcat(metrics{:});
result.raw = records;
result.protection = protectionMetrics(records{4});
result.crossChecks = compareCases(result.metrics,result.protection);
writetable(result.metrics,fullfile(out,'PLECS_Module_Metrics.csv'));
writetable(result.protection,fullfile(out,'PLECS_Module_Protection.csv'));
writetable(result.crossChecks,fullfile(out,'PLECS_Module_Checks.csv'));
save(fullfile(out,'PLECS_Module_Raw.mat'),'result','step','variant','scenario');
for n = 1:numel(records)
    csv = records{n}(1:8:end,:);
    if csv.Time_s(end) < records{n}.Time_s(end), csv = [csv;records{n}(end,:)]; end
    writetable(csv,fullfile(out,"PLECS_Module_Trace_"+n+".csv"));
end
plotNative(result,out);
disp(result.crossChecks);
end

function result = runOnlyAveraged(root,out)
rawFile = fullfile(out,'PLECS_Module_Averaged_Raw.mat');
checkFile = fullfile(out,'PLECS_Module_Averaged_Checks.csv');
if isfile(rawFile) && isfile(checkFile)
    saved = load(rawFile,'result');
    result = saved.result;
    fprintf('Reusing the completed averaged PLECS record and its validation table.\n');
    return
end
step = 12.5e-6;
trace = runCircuit(root,"Averaged",1,step,0.38);
metrics = [measures(trace,"Averaged",step,"Discharge",[0.13,0.21]); ...
    measures(trace,"Averaged",step,"Charge",[0.30,0.38])];
target = [1.50;-1.25];
test = [max(100*abs(metrics.PCC_Converter_Active_MW-target)./abs(target)); ...
    sum(sign(metrics.Battery_Terminal_Active_MW)~=sign(target)); ...
    max(metrics.Trip);max(metrics.DC_Ledger_Residual_pct)];
ceiling = [3;0;0;3];
name = ["Average dispatch tracking";"Bidirectional battery power";"Normal trip inhibit";"DC power and capacitor ledger"];
checks = table(name,test,ceiling,isfinite(test)&test<=ceiling, ...
    'VariableNames',{'Check','Value','Ceiling','Passed'});
result = struct('metrics',metrics,'raw',trace,'crossChecks',checks);
writetable(metrics,fullfile(out,'PLECS_Module_Averaged_Metrics.csv'));
writetable(checks,fullfile(out,'PLECS_Module_Averaged_Checks.csv'));
writetable(trace(1:4:end,:),fullfile(out,'PLECS_Module_Averaged_Trace.csv'));
save(fullfile(out,'PLECS_Module_Averaged_Raw.mat'),'result');
disp(metrics);
disp(checks);
end

function result = runOnlySwitching(root,out)
% Retain every completed high-cost switching run and resume from its checkpoint.
% New protection logic gets a separate checkpoint; the initial failed fault
% response remains preserved in PLECS_Module_Switching_Pre_UV.
checkpointFile = fullfile(out,'PLECS_Module_Switching_Checkpoint_UV_v2.mat');
step = [5e-6,2.5e-6,5e-6];
scenario = [3,3,2];
terminalTime = [0.08,0.08,0.11];
records = cell(1,3);
if isfile(checkpointFile)
    saved = load(checkpointFile,'records','step','scenario','terminalTime');
    assert(isequal(saved.step,step) && isequal(saved.scenario,scenario) && ...
        isequal(saved.terminalTime,terminalTime),'phase2:PlecsCheckpoint', ...
        'Switching checkpoint settings differ from this run.');
    records = saved.records;
end
for k = 1:numel(step)
    if ~isempty(records{k}), continue; end
    fprintf('Native PLECS switched bridge, scenario %d, %.2f us.\n', ...
        scenario(k),step(k)*1e6);
    records{k} = runCircuit(root,"Switching",scenario(k),step(k),terminalTime(k));
    save(checkpointFile,'records','step','scenario','terminalTime','-v7.3');
end

% Matched 80 ms averaged reference: same short command profile and windows.
averageFile = fullfile(out,'PLECS_Module_Switching_Averaged_Reference_Raw.mat');
if isfile(averageFile)
    storedAverage = load(averageFile,'average');
    average = storedAverage.average;
else
    average = runCircuit(root,"Averaged",3,12.5e-6,0.08);
    save(averageFile,'average','-v7.3');
end
windows = {[0.02,0.04],[0.06,0.08]};
rows = cell(3,2);
rows{1,1} = measures(average,"Averaged",12.5e-6,"Discharge",windows{1});
rows{1,2} = measures(average,"Averaged",12.5e-6,"Charge",windows{2});
rows{2,1} = measures(records{1},"Switching coarse",step(1),"Discharge",windows{1});
rows{2,2} = measures(records{1},"Switching coarse",step(1),"Charge",windows{2});
rows{3,1} = measures(records{2},"Switching fine",step(2),"Discharge",windows{1});
rows{3,2} = measures(records{2},"Switching fine",step(2),"Charge",windows{2});
metrics = sortrows(vertcat(rows{:}),{'Operation','Step_us'},{'descend','descend'});
averageMetrics = vertcat(rows{1,:});
coarseMetrics = vertcat(rows{2,:});
fineMetrics = vertcat(rows{3,:});
expected = [1;-1];
directionErrors = sum((sign(fineMetrics.PCC_Converter_Active_MW)~=expected) | ...
    (sign(fineMetrics.Battery_Terminal_Active_MW)~=expected));
fundamentalDelta = max(100*abs(fineMetrics.I_Fundamental_RMS_A- ...
    averageMetrics.I_Fundamental_RMS_A)./averageMetrics.I_Fundamental_RMS_A);
stepDelta = max(100*abs(coarseMetrics.I_Fundamental_RMS_A- ...
    fineMetrics.I_Fundamental_RMS_A)./fineMetrics.I_Fundamental_RMS_A);
normalTrip = max([averageMetrics.Trip;coarseMetrics.Trip;fineMetrics.Trip]);
energyResidual = max([averageMetrics.DC_Ledger_Residual_pct; ...
    coarseMetrics.DC_Ledger_Residual_pct;fineMetrics.DC_Ledger_Residual_pct]);
protection = protectionMetrics(records{3},0.05);
names = ["Bidirectional converter and battery power"; ...
    "Averaged versus switched fundamental current"; ...
    "5 us versus 2.5 us switching refinement"; ...
    "Normal dispatch remains untripped"; ...
    "Battery and DC-link energy ledger"; ...
    "Hard sag latches protection"; ...
    "Trip inhibits all six gates"; ...
    "Trip opens the module breaker"; ...
    "Deep-sag trip delay matches the 2 ms setting"; ...
    "Deep-sag current remains below the instantaneous trip"];
phaseTripSetting = 1.55*sqrt(2)*3.75e6/(sqrt(3)*660);
test = [directionErrors;fundamentalDelta;stepDelta;normalTrip;energyResidual; ...
    double(~protection.Latched_To_End); ...
    protection.Maximum_Gate_While_Tripped; ...
    protection.Maximum_Breaker_Close_Command_While_Tripped; ...
    abs(protection.Time_From_Sag_To_Trip_ms-2.0); ...
    protection.Peak_Phase_Current_A];
ceiling = [0;3;2;0;3;0;0;0;0.05;phaseTripSetting];
checks = table(names,test,ceiling,isfinite(test)&test<=ceiling, ...
    'VariableNames',{'Check','Value','Ceiling','Passed'});
result = struct('metrics',metrics,'checks',checks,'protection',protection, ...
    'raw',{{average,records{1},records{2},records{3}}}, ...
    'step_s',step,'scenario',scenario,'terminalTime_s',terminalTime);
writetable(metrics,fullfile(out,'PLECS_Module_Switching_Metrics.csv'));
writetable(checks,fullfile(out,'PLECS_Module_Switching_Checks.csv'));
writetable(protection,fullfile(out,'PLECS_Module_Switching_Protection.csv'));
save(fullfile(out,'PLECS_Module_Switching_Raw.mat'),'result','-v7.3');
for k = 1:numel(records)
    csv = records{k}(1:8:end,:);
    if csv.Time_s(end) < records{k}.Time_s(end), csv = [csv;records{k}(end,:)]; end
    writetable(csv,fullfile(out,"PLECS_Module_Switching_Trace_"+k+".csv"));
end
plotsSwitching(average,records{2},out);
plotNative(result,out);
disp(metrics);
disp(protection);
disp(checks);
end

function result = runPWMEquivalent(root,out)
averagedFile = fullfile(out,'PLECS_Module_Averaged_Raw.mat');
if isfile(averagedFile)
    stored = load(averagedFile,'result');
    baseline = stored.result.raw;
else
    stored = runOnlyAveraged(root,out);
    baseline = stored.raw;
end
pwm = runCircuit(root,"PWM_Equivalent",1,1.25e-6,0.33);
pwmFine = runCircuit(root,"PWM_Equivalent",1,0.625e-6,0.33);
variants = ["Averaged","PWM equivalent","PWM equivalent"];
steps = [12.5e-6,1.25e-6,0.625e-6];
traces = {baseline,pwm,pwmFine};
rows = cell(3,2);
for k = 1:numel(traces)
    rows{k,1} = measures(traces{k},variants(k),steps(k),"Discharge",[0.13,0.19]);
    rows{k,2} = measures(traces{k},variants(k),steps(k),"Charge",[0.29,0.33]);
end
metrics = sortrows(vertcat(rows{:}),{'Operation','Step_us'},{'descend','descend'});
coarse=metrics(metrics.Step_us==1.25,:);
fine=metrics(metrics.Step_us==0.625,:);
average=metrics(metrics.Step_us==12.5,:);
test = [max(100*abs(fine.I_Fundamental_RMS_A-average.I_Fundamental_RMS_A)./average.I_Fundamental_RMS_A); ...
    max(100*abs(fine.I_Fundamental_RMS_A-coarse.I_Fundamental_RMS_A)./fine.I_Fundamental_RMS_A); ...
    sum(sign(fine.Battery_Terminal_Active_MW)~=sign(average.Battery_Terminal_Active_MW)); ...
    max(metrics.Trip);max(metrics.DC_Ledger_Residual_pct)];
names = ["Average versus PWM-equivalent RMS current";"PWM-equivalent step refinement"; ...
    "Bidirectional battery power";"Normal trip inhibit";"DC power and capacitor ledger"];
ceiling=[3;2;0;0;3];
checks=table(names,test,ceiling,isfinite(test)&test<=ceiling,'VariableNames',{'Check','Value','Ceiling','Passed'});
result=struct('metrics',metrics,'raw',{traces},'crossChecks',checks);
writetable(metrics,fullfile(out,'PLECS_Module_Equivalent_Metrics.csv'));
writetable(checks,fullfile(out,'PLECS_Module_Equivalent_Checks.csv'));
writetable(pwmFine(1:8:end,:),fullfile(out,'PLECS_Module_Equivalent_Trace.csv'));
save(fullfile(out,'PLECS_Module_Equivalent_Raw.mat'),'result');
plotsEquivalent(baseline,pwmFine,out);
disp(metrics);
disp(checks);
end

function tab = runCircuit(root,variant,scenario,step,tend)
mdl = "Phase2_PLECS_"+variant;
assert(~bdIsLoaded(mdl),'phase2:PlecsOpen','Close the native electrical bench before the batch run.');
modelFile = fullfile(root,'04_PLECS_Models',mdl+".slx");
if variant=="Switching" && abs(step-5e-6)<eps(5e-6)
    modelFile = fullfile(root,'04_PLECS_Models','switching_discrete_5us',mdl+".slx");
elseif variant=="Switching" && abs(step-2.5e-6)<eps(2.5e-6)
    modelFile = fullfile(root,'04_PLECS_Models','switching_discrete_2p5us',mdl+".slx");
end
assert(isfile(modelFile),'phase2:PlecsModelFile','Missing model file: %s',modelFile);
modelSearchFolder = fullfile(root,'04_PLECS_Models');
pathEntries = strsplit(path,pathsep);
restoreSearchPath = any(strcmpi(pathEntries,modelSearchFolder));
if restoreSearchPath, rmpath(modelSearchFolder); end
pathCleanup = onCleanup(@()restoreProjectModelPath(modelSearchFolder,restoreSearchPath));
load_system(modelFile);
closeModel = onCleanup(@()close_system(mdl,0));
cs = mdl+"/Electrical module circuit/Module controller and protection";
plecs('set',char(cs),'Ts',sprintf('%.17g',step));
switchingMode = double(variant=="Switching") + 2*double(variant=="PWM_Equivalent");
plecs('set',char(cs),'Parameters',sprintf('%.17g, %d, %d',step,switchingMode,scenario));
input = Simulink.SimulationInput(mdl);
if variant=="Switching"
    circuit = mdl+"/Electrical module circuit";
    assert(strcmpi(string(plecs('get',char(circuit),'CircuitModel')),"DiscStateSpace"), ...
        'phase2:PlecsDiscreteMode','Switching validation requires the discrete-state PLECS model.');
    controllerTs = str2double(plecs('get',char(cs),'Ts'));
    assert(abs(controllerTs-step)<=max(1e-15,step*1e-12), ...
        'phase2:PlecsSampleTime','Controller sample time does not match the switching step.');
    % The PLECS physical model, controller and Simulink fixed grid are aligned.
    input = input.setModelParameter('StopTime',num2str(tend,17), ...
        'SolverType','Fixed-step','Solver','ode4','FixedStep',sprintf('%.17g',step), ...
        'MaxStep',sprintf('%.17g',step),'ReturnWorkspaceOutputs','on');
else
    input = input.setModelParameter('StopTime',num2str(tend,17), ...
        'SolverType','Variable-step','Solver','ode45','MaxStep',sprintf('%.17g',step), ...
        'RelTol','1e-6','AbsTol','1e-7','ReturnWorkspaceOutputs','on');
end
simOut = sim(input);
raw = simOut.Phase2NativeRaw;
[time,idx] = unique(raw.Time(:),'last');
signals = squeeze(raw.Data);
if size(signals,1)~=numel(raw.Time), signals = signals.'; end
assert(all(isfinite(signals),'all') && size(signals,2)==28 && time(end)>=tend-1e-10, ...
    'phase2:NativeSignals','PLECS module output is incomplete.');
names = {'Time_s','IA_A','IB_A','IC_A','DC_Link_V','Battery_A','PCC_A_V','PCC_B_V','PCC_C_V', ...
    'SOC','Protection_Trip','P_Command_W','Pole_A_V','Pole_B_V','Pole_C_V', ...
    'Grid_A_V','Grid_B_V','Grid_C_V','Breaker_Close_Command', ...
    'Gate_A_H','Gate_A_L','Gate_B_H','Gate_B_L','Gate_C_H','Gate_C_L', ...
    'Ideal_Average_A_V','Ideal_Average_B_V','Ideal_Average_C_V','Ideal_Average_DC_A'};
tab = array2table([time,signals(idx,:)],'VariableNames',names);
clear closeModel
clear pathCleanup
end

function restoreProjectModelPath(folder,wasPresent)
if wasPresent && ~any(strcmpi(strsplit(path,pathsep),folder))
    addpath(folder);
end
end

function plotsEquivalent(average,pwm,out)
t = tiledlayout(2,1,'Padding','loose','TileSpacing','compact');
f = ancestor(t,'figure');
set(f,'Color','w','Position',[0 0 1050 700],'Visible','off');
title(t,'PLECS electrical module | Ideal PWM-pole equation versus averaged bridge');
a = average(average.Time_s>=0.134 & average.Time_s<=0.140,:);
b = pwm(pwm.Time_s>=0.134 & pwm.Time_s<=0.140,:);
x=nexttile(t); hold(x,'on');
plot(x,1000*a.Time_s,a.IA_A/1000,'Color',[0.07 0.25 0.42],'LineWidth',1.65);
plot(x,1000*b.Time_s,b.IA_A/1000,'Color',[0.04 0.52 0.45],'LineWidth',1.2);
legend(x,'Averaged','PWM pole equivalent','Location','best');
label(x,'Phase A coupling current','Time (ms)','Current (kA)');
x=nexttile(t); hold(x,'on');
plot(x,1000*a.Time_s,a.Pole_A_V,'Color',[0.07 0.25 0.42],'LineWidth',1.65);
stairs(x,1000*b.Time_s,b.Pole_A_V,'Color',[0.04 0.52 0.45],'LineWidth',0.95);
label(x,'Phase A bridge command voltage','Time (ms)','Voltage (V)');
exportgraphics(f,fullfile(out,'PLECS_Module_Equivalent_Comparison.pdf'),'ContentType','vector');
exportgraphics(f,fullfile(out,'PLECS_Module_Equivalent_Comparison.png'),'Resolution',300);
close(f);
end

function plotsSwitching(average,switching,out)
t = tiledlayout(2,1,'Padding','loose','TileSpacing','compact');
f = ancestor(t,'figure');
set(f,'Color','w','Position',[0 0 1050 700],'Visible','off');
title(t,'PLECS module | Native switched MOSFET bridge versus averaged bridge');
a = average(average.Time_s>=0.020 & average.Time_s<=0.040,:);
b = switching(switching.Time_s>=0.020 & switching.Time_s<=0.040,:);
ax=nexttile(t); hold(ax,'on');
plot(ax,1000*a.Time_s,a.IA_A/1000,'Color',[0.07 0.25 0.42],'LineWidth',1.65);
plot(ax,1000*b.Time_s,b.IA_A/1000,'Color',[0.04 0.52 0.45],'LineWidth',1.0);
legend(ax,'Averaged bridge','Six-device switched bridge','Location','best');
label(ax,'Phase-A current during regulated discharge','Time (ms)','Current (kA)');
ax=nexttile(t); hold(ax,'on');
plot(ax,1000*a.Time_s,a.Pole_A_V,'Color',[0.07 0.25 0.42],'LineWidth',1.65);
stairs(ax,1000*b.Time_s,b.Pole_A_V,'Color',[0.04 0.52 0.45],'LineWidth',0.85);
legend(ax,'Averaged pole command','Switched pole voltage','Location','best');
label(ax,'Phase-A bridge voltage','Time (ms)','Pole voltage (V)');
exportgraphics(f,fullfile(out,'PLECS_Module_Switching_Comparison.pdf'),'ContentType','vector');
exportgraphics(f,fullfile(out,'PLECS_Module_Switching_Comparison.png'),'Resolution',300);
close(f);
end

function m = measures(trace,variant,step,operation,bounds)
t = (bounds(1):2.5e-6:bounds(2)-1e-8)';
values = interp1(trace.Time_s,trace{:,2:end},t,'linear');
i = values(:,1:3);
vdc = values(:,4);
ib = values(:,5);
v = values(:,6:8);
pole = values(:,12:14);
ac = sum(i.*v,2)*660/20000;
bridge = sum(pole.*i,2);
bat = vdc.*ib;
[irms,ithd,ripple] = harmonic(t,i);
[vrms,vthd] = harmonic(t,v);
e = (bounds(2)-bounds(1))*mean(bat-bridge);
ce = 0.5*0.060*(vdc(end)^2-vdc(1)^2);
relative = 100*abs(e-ce)/max(10,abs((bounds(2)-bounds(1))*mean(bat)));
m = table(variant,step*1e6,operation,mean(irms),max(ithd),max(ripple), ...
    mean(vrms)*sqrt(3),max(vthd),mean(ac)/1e6,mean(bat)/1e6,mean(vdc), ...
    max(abs(i),[],'all'),trace.SOC(end),relative, max(trace.Protection_Trip), ...
    'VariableNames',{'Variant','Step_us','Operation','I_Fundamental_RMS_A', ...
    'I_THD_Harmonics_2_To_50_pct','I_Residual_With_PWM_pct','PCC_LL_Fundamental_RMS_V', ...
    'PCC_THD_Harmonics_2_To_50_pct','PCC_Converter_Active_MW','Battery_Terminal_Active_MW', ...
    'Mean_DC_V','Peak_I_A','Final_SOC','DC_Ledger_Residual_pct','Trip'});
end

function [rmsFund,thd,residual] = harmonic(t,x)
% Rectangular integer-cycle windows, uniform time grid, explicit harmonic band.
theta = 2*pi*50*t;
origin = [ones(size(t)),sin(theta),cos(theta)];
fund = origin\x;
rmsFund = hypot(fund(2,:),fund(3,:))/sqrt(2);
residual = 100*sqrt(mean((x-origin*fund).^2,1))./max(rmsFund,1e-9);
squared = zeros(1,size(x,2));
for order = 2:50
    w = [sin(order*theta),cos(order*theta)]\x;
    squared = squared+(w(1,:).^2+w(2,:).^2)/2;
end
thd = 100*sqrt(squared)./max(rmsFund,1e-9);
end

function p = protectionMetrics(x,sagStart)
if nargin < 2, sagStart = 0.15; end
index = find(x.Protection_Trip>0.5,1);
time = NaN;
gateWhileTripped = NaN;
breakerWhileTripped = NaN;
latched = false;
if ~isempty(index)
    time = x.Time_s(index);
    gateWhileTripped = max(x{index:end,{'Gate_A_H','Gate_A_L','Gate_B_H','Gate_B_L','Gate_C_H','Gate_C_L'}},[],'all');
    breakerWhileTripped = max(x.Breaker_Close_Command(index:end));
    latched = all(x.Protection_Trip(index:end)>0.5);
end
p = table(time,1000*(time-sagStart),max(abs(x{:,2:4}),[],'all'),min(x.DC_Link_V), ...
    max(x.DC_Link_V),gateWhileTripped,breakerWhileTripped,latched, ...
    'VariableNames',{'Trip_Time_s','Time_From_Sag_To_Trip_ms','Peak_Phase_Current_A', ...
    'Minimum_DC_V','Maximum_DC_V','Maximum_Gate_While_Tripped', ...
    'Maximum_Breaker_Close_Command_While_Tripped','Latched_To_End'});
end

function checks = compareCases(m,p)
avg = m(m.Variant=="Averaged",:);
coarse = m(m.Variant=="Switching" & m.Step_us>1,:);
fine = m(m.Variant=="Switching" & m.Step_us<1,:);
names = ["Bidirectional current at converter and battery terminals";"Average and switch fundamental RMS current"; ...
    "Coarse and fine switching fundamental RMS current";"Normal cases remain enabled"; ...
    "DC capacitor and power ledger";"Hard sag triggers a latched trip"; ...
    "Latched trip inhibits all six gates";"Latched trip commands MV breakers open"];
expected = [1;-1];
test = [sum((sign(fine.PCC_Converter_Active_MW)~=expected) | (sign(fine.Battery_Terminal_Active_MW)~=expected)); ...
    max(100*abs(avg.I_Fundamental_RMS_A-fine.I_Fundamental_RMS_A)./fine.I_Fundamental_RMS_A); ...
    max(100*abs(coarse.I_Fundamental_RMS_A-fine.I_Fundamental_RMS_A)./fine.I_Fundamental_RMS_A); ...
    max(m.Trip);max(m.DC_Ledger_Residual_pct);double(~p.Latched_To_End); ...
    p.Maximum_Gate_While_Tripped;p.Maximum_Breaker_Close_Command_While_Tripped];
lim = [0;3;2;0;3;0;0;0];
checks = table(names,test,lim,isfinite(test)&test<=lim, ...
    'VariableNames',{'Check','Value','Ceiling','Passed'});
end

function plotNative(result,out)
c = [0.10,0.24,0.43;0.04,0.51,0.55;0.74,0.27,0.12];
a = result.raw{1}; b = result.raw{3}; fault = result.raw{4};
fig = figure('Visible','off','Color','w','Position',[0 0 1140 750]);
l = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','loose');
title(l,'Native PLECS electrical module | 50 Hz, 660 V / 20 kV, 3.75 MVA');
ax=nexttile(l); hold(ax,'on');
for n=1:2
    if n==1, q=a; else, q=b; end
    ok=q.Time_s>=0.020 & q.Time_s<=0.040;
    plot(ax,1000*q.Time_s(ok),q.IA_A(ok)/1000,'Color',c(n,:),'LineWidth',1.1);
end
legend(ax,'Averaged','Switching','Location','best');
label(ax,'Phase-A ripple on the native coupling inductor','Time (ms)','Phase current (kA)');
ax=nexttile(l); hold(ax,'on');
plot(ax,1000*a.Time_s,a.DC_Link_V,'Color',c(1,:),'LineWidth',1.35);
plot(ax,1000*b.Time_s,b.DC_Link_V,'Color',c(2,:),'LineWidth',1.1);
legend(ax,'Averaged','Switching','Location','best');
label(ax,'DC link during dispatch reversal','Time (ms)','DC link (V)'); xlim(ax,[0 80]);
ax=nexttile(l); hold(ax,'on');
plot(ax,1000*b.Time_s,b.P_Command_W/1e6,'--','Color',c(3,:),'LineWidth',1.15);
power = b{:,2:4}.*b{:,7:9}*660/20000;
plot(ax,1000*b.Time_s,sum(power,2)/1e6,'Color',c(2,:),'LineWidth',1);
legend(ax,'Current regulator command','Instantaneous PCC converter power','Location','best');
label(ax,'Discharge and charging at the AC terminal','Time (ms)','Three-phase active power (MW)'); xlim(ax,[0 80]);
ax=nexttile(l); hold(ax,'on');
fault = fault(fault.Time_s>=0.04 & fault.Time_s<=0.11,:);
maxI = max(abs(fault{:,2:4}),[],2)/1000;
yyaxis(ax,'left'); plot(ax,1000*fault.Time_s,maxI,'Color',c(1,:),'LineWidth',1.1);
yline(ax,1.55*sqrt(2)*3.75e6/(sqrt(3)*660)/1000,'--','Phase trip setting','Color',c(1,:));
ylabel(ax,'Largest instantaneous phase current (kA)');
yyaxis(ax,'right'); stairs(ax,1000*fault.Time_s,fault.Protection_Trip,'Color',c(3,:),'LineWidth',1.35);
ylabel(ax,'Trip latch'); ylim(ax,[-0.05 1.15]);
title(ax,'40 ms hard-sag protection test'); xlabel(ax,'Time (ms)'); xlim(ax,[40 110]); grid(ax,'on');
exportgraphics(fig,fullfile(out,'PLECS_Module_Comparison.pdf'),'ContentType','vector');
exportgraphics(fig,fullfile(out,'PLECS_Module_Comparison.png'),'Resolution',300);
close(fig);
end

function label(ax,h,x,y)
title(ax,h); xlabel(ax,x); ylabel(ax,y); grid(ax,'on');
end
