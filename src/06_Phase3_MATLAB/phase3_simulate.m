function result = phase3_simulate(root,dt)
%PHASE3_SIMULATE Re-evaluate the retained failures with an online UPS layer.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
    dt (1,1) double {mustBePositive} = 0.00025
end
addpath(fullfile(root,'03_MATLAB'),fullfile(root,'06_Phase3_MATLAB'));
out=fullfile(root,'08_Phase3_Results');
checkpoints=fullfile(out,'Checkpoints');
if ~isfolder(out),mkdir(out);end
if ~isfolder(checkpoints),mkdir(checkpoints);end
p=phase2_parameters();
cBase=phase2_control_settings(p);
c3=phase3_control_settings(p);
allCases=phase2_cases(p);
names=["VoltageSag","ThreePhaseFault","LineToLineFault","IslandReclose", ...
    "CurrentSaturation","ThreePhaseFault_24ms","LoadStepUp","LoadStepDown", ...
    "FrequencyDip","LowSOC","HighSOC"];
cases=allCases(ismember(string({allCases.name}),names));
publishedNames=["ThreePhaseFault","LineToLineFault","IslandReclose","ThreePhaseFault_24ms"];
controllers=["GFL","Droop","VSM"];
upsControllers=[controllers,"EnhancedGFM"];
runCount=0;
for k=1:numel(cases)
    runCount=runCount+numel(controllers)*(1+double(ismember(cases(k).name,publishedNames)));
    runCount=runCount+numel(upsControllers)*(1+double(ismember(cases(k).name,publishedNames)));
end
baseTraces=cell(0,1); upsTraces=cell(0,1); baseMetrics=cell(0,1); upsMetrics=cell(0,1);
checks=cell(0,1); index=0;
for k=1:numel(cases)
    a=cases(k); loadSets="Recomputed";
    if ismember(a.name,publishedNames),loadSets(end+1)="Published_Eq19";end
    for loadSet=loadSets
        for controller=controllers
            index=index+1;
            tr=checkpointRun("Original",p,cBase,a,controller,loadSet,dt,checkpoints);
            baseTraces{end+1,1}=tagArchitecture(tr,"Original_v0.3.1");
            baseMetrics{end+1,1}=phase3_metrics("Original_v0.3.1",a,controller,loadSet,tr,dt,false);
            fprintf('Phase 3 %d/%d: original %s %s %s\n',index,runCount,a.name,loadSet,controller);
        end
        for controller=upsControllers
            index=index+1;
            tr=checkpointRun("UPS",p,c3,a,controller,loadSet,dt,checkpoints);
            upsTraces{end+1,1}=tagArchitecture(tr,"Online_UPS");
            upsMetrics{end+1,1}=phase3_metrics("Online_UPS",a,controller,loadSet,tr,dt,true);
            checks{end+1,1}=phase3_assess(a,controller,loadSet,tr,p,c3,dt);
            fprintf('Phase 3 %d/%d: UPS %s %s %s\n',index,runCount,a.name,loadSet,controller);
        end
    end
end
result=struct();
result.parameters=p; result.control=c3; result.dt_s=dt;
result.originalTraces=vertcat(baseTraces{:});
result.upsTraces=vertcat(upsTraces{:});
result.originalMetrics=vertcat(baseMetrics{:});
result.upsMetrics=vertcat(upsMetrics{:});
result.checks=vertcat(checks{:});
writetable(result.originalMetrics,fullfile(out,'Phase3_Original_Architecture_Metrics.csv'));
writetable(result.upsMetrics,fullfile(out,'Phase3_UPS_Enhanced_Metrics.csv'));
writetable(result.checks,fullfile(out,'Phase3_UPS_Enhanced_Checks.csv'));
comparison=[result.originalMetrics;result.upsMetrics];
writetable(comparison,fullfile(out,'Phase3_Architecture_Comparison.csv'));
sampledOrig=result.originalTraces(mod(round(result.originalTraces.Time_s/dt),20)==0,:);
sampledUps=result.upsTraces(mod(round(result.upsTraces.Time_s/dt),20)==0,:);
writetable(sampledOrig,fullfile(out,'Phase3_Original_Traces_5ms.csv'));
writetable(sampledUps,fullfile(out,'Phase3_UPS_Traces_5ms.csv'));
save(fullfile(out,'Phase3_Raw_Results.mat'),'result','-v7.3');
fprintf('Phase 3 complete: %d campus architecture/control runs; %d UPS checks passed of %d.\n', ...
    index,nnz(result.checks.Passed),height(result.checks));
end

function tr=checkpointRun(architecture,p,c,a,controller,loadSet,dt,folder)
safe=regexprep(char(architecture+"_"+a.name+"_"+loadSet+"_"+controller), ...
    '[^A-Za-z0-9_]','_');
file=fullfile(folder,[safe '.mat']);
if architecture=="Original"
    p2file=fullfile(fileparts(fileparts(folder)),'14_Results','CampusCorrectionCheckpoints', ...
        [char(a.name+"_"+loadSet+"_"+controller) '.mat']);
    if isfile(p2file)
        d2=load(p2file,'signature','run');s2=d2.signature;
        if isequaln(s2.p,p) && isequaln(s2.control,c) && isequaln(s2.scenario,a) && ...
                s2.controller==controller && s2.loadSet==loadSet && abs(s2.step-dt)<1e-12
            tr=d2.run.trace;
            return
        end
    end
end
if architecture=="Original"
    sourceFingerprint=fileread(which('phase2_run_case'));
else
    sourceFingerprint=[fileread(which('phase3_run_case')),fileread(which('phase3_ups_support')), ...
        fileread(which('phase3_control_settings'))];
end
signature=struct('architecture',architecture,'p',p,'c',c,'a',a,'controller',controller, ...
    'loadSet',loadSet,'dt',dt,'sourceFingerprint',sourceFingerprint,'matlab',version);
if isfile(file)
    d=load(file,'signature','tr');
    if isfield(d,'signature') && isfield(d,'tr') && isequaln(signature,d.signature)
        tr=d.tr;
        return;
    end
end
if architecture=="Original"
    tr=phase2_run_case(p,c,a,controller,loadSet,dt);
else
    tr=phase3_run_case(p,c,a,controller,loadSet,dt);
end
staged=[tempname(folder) '.mat'];
save(staged,'signature','tr','-v7.3');
[moved,message]=movefile(staged,file,'f');
if ~moved,error('phase3:CheckpointMove','Checkpoint move failed: %s',message);end
end

function t=tagArchitecture(t,name)
t.Architecture=repmat(name,height(t),1);
t=movevars(t,'Architecture','Before','Scenario');
end

function m=phase3_metrics(architecture,a,controller,loadSet,t,dt,hasUPS)
tm=t.Time_s; inEvent=tm>=a.event_s-1e-10;
disturbance=max(a.faultDuration_s,a.voltageSagDuration_s);
faultLV=NaN;faultPCC=NaN;faultUV=NaN;recovery=NaN;
if disturbance>0
    fm=tm>=a.event_s-1e-10 & tm<a.event_s+disturbance-1e-10;
    faultLV=min(t.LV_Voltage_pu(fm));faultPCC=min(t.PCC_Voltage_pu(fm));
    faultUV=runDuration(t.LV_Voltage_pu(fm)<0.70,dt)*1000;
    post=find(tm>=a.event_s+disturbance-1e-10 & t.LV_Voltage_pu>=0.90,1);
    if ~isempty(post) && all(t.LV_Voltage_pu(post:min(height(t),post+max(1,round(.05/dt))-1))>=0.90)
        recovery=max(0,(tm(post)-a.event_s-disturbance)*1000);
    end
end
if hasUPS
    served=t.UPS_Critical_Served_MW; uns=t.UPS_Critical_Unserved_MW;
    socUPS=t.UPS_SOC; battUPS=t.UPS_Battery_Power_MW;
    ens=trapz(tm,uns)/3.6;
    inter=runDuration(uns>max(0.01,1e-4*max(t.Critical_Demand_MW)),dt);
    upsMinSoc=min(socUPS);upsEndSoc=socUPS(end);
    upsPeak=max(abs(battUPS));upsPeakI=max(t.UPS_Inverter_Current_pu);
    dcResidual=max(abs(t.UPS_DC_Power_Residual_MW));
    essentialENS=trapz(tm,t.UPS_Essential_Unserved_MW)/3.6;
    gpuENS=trapz(tm,t.UPS_GPU_Load_Shed_MW)/3.6;
    essentialGap=runDuration(t.UPS_Essential_Unserved_MW>0.01,dt);
else
    served=t.Critical_Served_MW;uns=max(0,t.Critical_Demand_MW-served);
    ens=trapz(tm,uns)/3.6;
    inter=runDuration(uns>max(0.01,1e-4*max(t.Critical_Demand_MW)),dt);
    upsMinSoc=NaN;upsEndSoc=NaN;upsPeak=NaN;upsPeakI=NaN;dcResidual=NaN;
    essentialENS=NaN;gpuENS=NaN;essentialGap=NaN;
end
recIdx=find(t.Circuit_Closed_This_Step,1);reclose=NaN;
if ~isempty(recIdx),reclose=tm(recIdx);end
% In an island the PCC PLL estimate can be undefined during deep voltage
% collapse or phase reconnection. Report the GFM internal oscillator here;
% retain raw PCC Frequency_Hz and PCC_Frequency_Valid in the trace for audit.
if controller=="GFL" && a.name=="IslandReclose"
    freq=[]; % No island frequency exists while the GFL PCC is de-energized.
else
    fvalid=inEvent & isfinite(t.Controller_Frequency_Hz);
    freq=t.Controller_Frequency_Hz(fvalid);
end
fNadir=NaN;fMaxDev=NaN;if ~isempty(freq),fNadir=min(freq);fMaxDev=max(abs(freq-50));end
m=table(architecture,a.name,controller,loadSet,dt,faultPCC,faultLV,faultUV,recovery, ...
    ens,inter,essentialENS,gpuENS,essentialGap,min(served),max(uns),fNadir,fMaxDev,max(t.PCS_Current_pu), ...
    max(t.PCS_Reference_Current_pu),max(abs(t.Battery_Power_MW)),min(t.SOC),max(t.SOC), ...
    upsMinSoc,upsEndSoc,upsPeak,upsPeakI,dcResidual,reclose,nnz(t.Aux_Connected==0), ...
    'VariableNames',{'Architecture','Scenario','Controller','Load_Set','SampleTime_s', ...
    'FaultOn_Min_PCC_pu','FaultOn_Min_LV_pu','FaultOn_LV_Under070_ms','LV_RecoveryTo090_ms', ...
    'Critical_ENS_kWh','Critical_Interruption_s','Essential_ENS_kWh','GPU_Shed_Energy_kWh', ...
    'Essential_Interruption_s','Min_Critical_Served_MW', ...
    'Peak_Critical_Unserved_MW','Controller_Frequency_Nadir_Hz', ...
    'Max_Controller_Frequency_Deviation_Hz', ...
    'BESS_Peak_Current_pu','BESS_Peak_Current_Reference_pu','BESS_Peak_Power_MW', ...
    'BESS_Min_SOC','BESS_Max_SOC','UPS_Min_SOC','UPS_Final_SOC','UPS_Peak_Battery_Power_MW', ...
    'UPS_Peak_Inverter_Current_pu','UPS_Max_DC_Power_Residual_MW','Reclose_Time_s', ...
    'Aux_Shed_Samples'});
end

function c=phase3_assess(a,controller,loadSet,t,p,settings,dt)
names=strings(0,1);values=[];limits=[];pass=false(0,1);
add("BESS battery power within 50 MW",max(abs(t.Battery_Power_MW)),p.Pbatt_MW, ...
    max(abs(t.Battery_Power_MW))<=p.Pbatt_MW+1e-6);
add("BESS current reference within 1.10 pu",max(t.PCS_Reference_Current_pu),p.Imax_pu, ...
    max(t.PCS_Reference_Current_pu)<=p.Imax_pu+1e-6);
add("BESS RMS current below 1.35 pu trip",max(t.PCS_Current_pu),p.tripAveraged_RMS_pu, ...
    max(t.PCS_Current_pu)<=p.tripAveraged_RMS_pu+1e-6);
add("UPS battery power within N-1 MW limit",max(abs(t.UPS_Battery_Power_MW)),settings.upsBatteryPower_MW, ...
    max(abs(t.UPS_Battery_Power_MW))<=settings.upsBatteryPower_MW+1e-6);
add("UPS SOC within limits",max([settings.upsSOCMin-min(t.UPS_SOC),max(t.UPS_SOC)-settings.upsSOCMax]),0, ...
    min(t.UPS_SOC)>=settings.upsSOCMin-1e-9 && max(t.UPS_SOC)<=settings.upsSOCMax+1e-9);
add("UPS inverter within N-1 MW limit",max(t.UPS_Critical_Served_MW),settings.upsNminus1_MW, ...
    max(t.UPS_Critical_Served_MW)<=settings.upsNminus1_MW+1e-6);
add("UPS DC power balance",max(abs(t.UPS_DC_Power_Residual_MW)),1e-6, ...
    max(abs(t.UPS_DC_Power_Residual_MW))<=1e-6);
add("UPS energy ledger balance per step",max(abs(t.UPS_Energy_Ledger_Residual_MWh)),1e-9, ...
    max(abs(t.UPS_Energy_Ledger_Residual_MWh))<=1e-9);
add("UPS critical load not shed while within reserve",max(t.UPS_Critical_Unserved_MW),0.01, ...
    max(t.UPS_Critical_Unserved_MW)<=0.01);
checks=table(repmat("Online_UPS",numel(names),1),repmat(a.name,numel(names),1), ...
    repmat(controller,numel(names),1),repmat(loadSet,numel(names),1),names,values,limits,pass, ...
    'VariableNames',{'Architecture','Scenario','Controller','Load_Set','Check','Value','Limit','Passed'});
c=checks;
    function add(label,value,limit,passed)
        names(end+1,1)=label;values(end+1,1)=value;limits(end+1,1)=limit;pass(end+1,1)=passed;
    end
end

function d=runDuration(mask,dt)
if isempty(mask)||~any(mask),d=0;return;end
edges=diff([false;mask(:);false]); starts=find(edges==1); ends=find(edges==-1)-1;
d=max(ends-starts+1)*dt;
end
