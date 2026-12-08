% Analyze saved 15-case PLECS UPS module disturbance campaign.
% Voltage statistics are rolling one-cycle line-to-line RMS values at 50 Hz.
root=string(fileparts(fileparts(mfilename('fullpath'))));
campaignDir=fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development', ...
    'phase31_extended_sag_matrix_validated');
outDir=fullfile(root,'17_Phase3_1_Validation');
cfg=readtable(fullfile(campaignDir,'Campaign_Configuration.csv'),'TextType','string');
files=dir(fullfile(campaignDir,'EXT_*_trace.csv'));
assert(numel(files)==15,'phase31:MatrixCount','Expected 15 completed trace CSV files.');
durMs=[15 20 24 50 100]; residuals=[0.20 0.50 0.70];
targetSagStart_s=0.040; f0_Hz=50; vLLnom_V=400;
uvLimit_pu=0.70; campusUVLimit_s=0.020;
dcLow_V=560; dcHigh_V=880; batteryDischarge_A=450; batteryCharge_A=60;
batteryDischarge_W=300e3; batteryCharge_W=25e3;
iRatedRMS_A=250e3/(sqrt(3)*400);
iPhaseTrip_A=1.55*sqrt(2)*iRatedRMS_A;
metricCells=cell(numel(files),1); traceMap=struct();
caseChecks=cell(numel(files),1);
for k=1:numel(files)
    caseID=erase(string(files(k).name),"_trace.csv");
    row=cfg(cfg.SelectedCase==caseID,:);
    assert(height(row)==1,'phase31:ConfigJoin','Expected one config row for %s.',caseID);
    duration_s=row.SagDuration_s(1); residual_pu=row.SagResidual_pu(1);
    x=readtable(fullfile(files(k).folder,files(k).name));
    t=x.Time_s; dt=median(diff(t)); nCycle=max(1,round(1/(f0_Hz*dt)));
    vabc=x{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}};
    phaseMeanSquare=mean(vabc.^2,2);
    phaseRms1cy=sqrt(movmean(phaseMeanSquare,[nCycle-1 0],'Endpoints','shrink'));
    vLLRms1cy=sqrt(3)*phaseRms1cy;
    faultStart=targetSagStart_s; faultEnd=faultStart+duration_s;
    inSag=t>=faultStart & t<faultEnd;
    assert(any(inSag),'phase31:NoSagSamples','No samples in sag window for %s.',caseID);
    moduleUv=inSag & vLLRms1cy<uvLimit_pu*vLLnom_V;
    moduleUvDuration_s=nnz(moduleUv)*dt;
    faultMinV=min(vLLRms1cy(inSag));
    faultRmsV=sqrt(mean(vLLRms1cy(inSag).^2));
    faultMaxDeviationPu=max(abs(vLLRms1cy(inSag)-vLLnom_V))/vLLnom_V;
    post=find(t>=faultEnd);
    inTolerance=abs(vLLRms1cy-vLLnom_V)<=0.05*vLLnom_V;
    holdSamples=max(1,round(1/(f0_Hz*dt)));
    recovery_s=NaN;
    for q=post(1):numel(t)-holdSamples+1
        if all(inTolerance(q:q+holdSamples-1))
            recovery_s=t(q)-faultEnd;
            break
        end
    end
    iabc=x{:,{'LoadIA_A','LoadIB_A','LoadIC_A'}};
    phasePeak=max(abs(iabc(:)));
    ibat=x.Battery_A;
    pbat=x.BatteryTerminal_V.*ibat;
    battDisPeak=max(pbat); battChgPeak=max(-pbat);
    eDis_kWh=trapz(t,max(pbat,0))/3.6e6;
    eChg_kWh=trapz(t,max(-pbat,0))/3.6e6;
    trip=any(x.ProtectionTrip>0.5);
    metrics=table(caseID,duration_s*1000,residual_pu,dt,numel(t),t(end), ...
        faultMinV,faultRmsV,faultMinV/vLLnom_V,faultMaxDeviationPu, ...
        moduleUvDuration_s*1000,recovery_s*1000,max(ibat),max(-ibat), ...
        battDisPeak/1000,battChgPeak/1000,eDis_kWh,eChg_kWh, ...
        min(x.DCLink_V),max(x.DCLink_V),min(x.SOC),max(x.SOC),phasePeak,trip, ...
        sum(x.GridBreakerClosed<0.5)*dt*1000, ...
        'VariableNames',{'CaseID','SagDuration_ms','ResidualVoltage_pu', ...
        'TraceStep_s','Samples','StopTime_s','CriticalBusMinRollingVLLRMS_V', ...
        'CriticalBusSagRMS_VLLRMS_V','CriticalBusMin_pu','CriticalBusMaxDeviation_pu', ...
        'CriticalBusUndervoltageDuration_ms','PostSagRecoveryTime_ms', ...
        'BatteryDischargePeak_A','BatteryChargePeak_A','BatteryDischargePeak_kW', ...
        'BatteryChargePeak_kW','BatteryDischargeEnergy_kWh','BatteryChargeEnergy_kWh', ...
        'DCLinkMin_V','DCLinkMax_V','SOCMin','SOCMax','OutputPhaseCurrentPeak_A', ...
        'ProtectionTrip','GridDisconnectedDuration_ms'});
    metricCells{k}=metrics;
    traceMap.(matlab.lang.makeValidName(char(caseID)))=x;

    labels=["Finite raw trace";"Module critical bus below 0.70 pu < 20 ms"; ...
        "Battery discharge current <= 450 A";"Battery charging current <= 60 A"; ...
        "Battery discharge power <= 300 kW";"Battery charge power <= 25 kW"; ...
        "DC-link remains in 560-880 V window";"SOC remains in 0.20-0.90 range"; ...
        "Output phase current remains below protection threshold"; ...
        "No protection trip";"Continuous AC inverter current saturation state"; ...
        "Campus LV 0.70 pu / 20 ms screen"];
    actual=[double(all(isfinite(x{:,vartype('numeric')}),'all')); ...
        moduleUvDuration_s*1000;max(ibat);max(-ibat);battDisPeak;battChgPeak; ...
        max(dcLow_V-min(x.DCLink_V),max(x.DCLink_V)-dcHigh_V); ...
        max(0.20-min(x.SOC),max(x.SOC)-0.90);phasePeak;double(trip);NaN;NaN];
    limits=[1;campusUVLimit_s*1000;batteryDischarge_A;batteryCharge_A; ...
        batteryDischarge_W;batteryCharge_W;0;0;iPhaseTrip_A;0;NaN;NaN];
    pass=[actual(1)==1;actual(2)<limits(2);actual(3)<=limits(3)+1e-6; ...
        actual(4)<=limits(4)+1e-6;actual(5)<=limits(5)+1;actual(6)<=limits(6)+1; ...
        actual(7)<=0;actual(8)<=0;actual(9)<=limits(9)+1e-6;actual(10)==0;false;false];
    verdict=repmat("PASS",numel(labels),1);
    verdict(~pass & isfinite(actual))="FAIL";
    verdict(~isfinite(actual))="NOT_EVALUATED";
    scopeNote=repmat("UPS module output only; not a campus LV bus measurement",numel(labels),1);
    scopeNote(11)="No AC current saturation flag or continuous inverter current clamp is exposed; the measured phase current and hard trip are checked separately.";
    scopeNote(12)="No campus LV node exists in this module test; campus-level criterion cannot be evaluated.";
    checks=table(repmat(caseID,numel(labels),1),labels,actual,limits,verdict, ...
        scopeNote, ...
        'VariableNames',{'CaseID','Check','MeasuredValue','Limit','Verdict','ScopeNote'});
    caseChecks{k}=checks;
end
metrics=sortrows(vertcat(metricCells{:}),{'SagDuration_ms','ResidualVoltage_pu'});
checks=vertcat(caseChecks{:});
writetable(metrics,fullfile(outDir,'Phase31_Extended_Disturbance_Metrics.csv'));
writetable(checks,fullfile(outDir,'Phase31_Extended_Disturbance_Checks.csv'));
save(fullfile(outDir,'Phase31_Extended_Disturbance_Analysis.mat'), ...
    'metrics','checks','traceMap','durMs','residuals','f0_Hz','uvLimit_pu', ...
    'campusUVLimit_s','iPhaseTrip_A','-v7.3');

% Publication-ready severity metrics versus sag duration.
fig=figure('Color','w','Position',[60 60 1300 900]);
tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
colors=lines(numel(residuals));
metricVars=["CriticalBusMin_pu","BatteryDischargePeak_A", ...
    "DCLinkMin_V","CriticalBusUndervoltageDuration_ms"];
ylabels=["Minimum rolling V_{LL,rms} (pu)";"Peak battery discharge (A)"; ...
    "Minimum DC-link voltage (V)";"Module output below 0.70 pu (ms)"];
titles=["Critical-load bus voltage";"Battery current stress"; ...
    "DC-link voltage margin";"Module output undervoltage duration"];
for q=1:4
    ax=nexttile; hold(ax,'on');
    for j=1:numel(residuals)
        sub=metrics(metrics.ResidualVoltage_pu==residuals(j),:);
        sub=sortrows(sub,'SagDuration_ms');
        plot(ax,sub.SagDuration_ms,sub.(metricVars(q)),'o-','LineWidth',1.8, ...
            'Color',colors(j,:),'MarkerFaceColor',colors(j,:));
    end
    grid(ax,'on'); xlabel(ax,'Utility sag duration (ms)'); ylabel(ax,ylabels(q));
    title(ax,titles(q)); legend(ax,compose('Residual %.1f pu',residuals),'Location','best');
end
sgtitle(fig,'Validated 250 kVA UPS module sag matrix | 20 us control, 10 us PLECS update');
exportgraphics(fig,fullfile(outDir,'Phase31_Extended_Disturbance_Sensitivity.png'),'Resolution',300);
exportgraphics(fig,fullfile(outDir,'Phase31_Extended_Disturbance_Sensitivity.pdf'),'ContentType','vector');

% Representative time histories: 15 ms and 100 ms at the baseline 0.20 pu.
fig2=figure('Color','w','Position',[60 60 1300 850]);
tiledlayout(fig2,2,2,'TileSpacing','compact','Padding','compact');
selected=["EXT_015ms_20pct","EXT_100ms_20pct"];
styles={'-','--'}; colors2=[0.08 0.34 0.67;0.85 0.32 0.12];
for j=1:2
    nm=matlab.lang.makeValidName(char(selected(j)));
    x=traceMap.(nm); t=x.Time_s; dt=median(diff(t));
    nCycle=max(1,round(1/(f0_Hz*dt)));
    vabc=x{:,{'LoadVA_V','LoadVB_V','LoadVC_V'}};
    vll=sqrt(3)*sqrt(movmean(mean(vabc.^2,2),[nCycle-1 0],'Endpoints','shrink'));
    mask=t<=0.040+0.100+0.020;
    ax=nexttile(1); plot(ax,t(mask)*1000,vll(mask),styles{j},'Color',colors2(j,:), ...
        'LineWidth',1.5); hold(ax,'on');
    ax=nexttile(2); plot(ax,t*1000,x.Battery_A,styles{j},'Color',colors2(j,:), ...
        'LineWidth',1.5); hold(ax,'on');
    ax=nexttile(3); plot(ax,t*1000,x.DCLink_V,styles{j},'Color',colors2(j,:), ...
        'LineWidth',1.5); hold(ax,'on');
    ax=nexttile(4); plot(ax,t*1000,100*x.SOC,styles{j},'Color',colors2(j,:), ...
        'LineWidth',1.5); hold(ax,'on');
end
for q=1:4
    ax=nexttile(q); grid(ax,'on'); xline(ax,40,':k','Sag start');
    if q==1, ylabel(ax,'Rolling one-cycle V_{LL,rms} (V)'); yline(ax,0.70*vLLnom_V,'--k','0.70 pu'); end
    if q==2, ylabel(ax,'Battery terminal current (A)'); end
    if q==3, ylabel(ax,'DC-link voltage (V)'); end
    if q==4, ylabel(ax,'Battery SOC (%)'); end
    xlabel(ax,'Time (ms)'); xline(ax,55,'--','15 ms end'); xline(ax,140,'--','100 ms end');
    legend(ax,{'15 ms, 0.20 pu','100 ms, 0.20 pu'},'Location','best');
end
sgtitle(fig2,'Extended utility sag response at the UPS critical-load terminals');
exportgraphics(fig2,fullfile(outDir,'Phase31_Extended_Disturbance_Timeseries.png'),'Resolution',300);
exportgraphics(fig2,fullfile(outDir,'Phase31_Extended_Disturbance_Timeseries.pdf'),'ContentType','vector');

fprintf('Extended matrix: %d cases; module checks PASS=%d, FAIL=%d, NOT_EVALUATED=%d.\n', ...
    height(metrics),nnz(checks.Verdict=="PASS"),nnz(checks.Verdict=="FAIL"), ...
    nnz(checks.Verdict=="NOT_EVALUATED"));
disp(metrics(:,{'CaseID','CriticalBusMin_pu','CriticalBusUndervoltageDuration_ms', ...
    'BatteryDischargePeak_A','DCLinkMin_V','DCLinkMax_V','ProtectionTrip'}));
