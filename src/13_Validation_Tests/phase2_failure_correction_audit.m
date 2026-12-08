function audit = phase2_failure_correction_audit(root)
%PHASE2_FAILURE_CORRECTION_AUDIT Re-run only the retained v0.3 campus failures.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
addpath(fullfile(root,'03_MATLAB'));
p = phase2_parameters();
c = phase2_control_settings(p);
cases = phase2_cases(p);
baselineFile = fullfile(root,'14_Results','Phase2_Failed_Checks_v0.3_Baseline.csv');
failed = readtable(baselineFile,'TextType','string','Delimiter',',');
caseKeys = unique(failed.Case,'stable');
dt = 250e-6;
rows = cell(numel(caseKeys),1);
for k = 1:numel(caseKeys)
    parts = split(caseKeys(k));
    assert(numel(parts)==3,'phase2:AuditCase','Unexpected failure case label: %s.',caseKeys(k));
    a = cases(find([cases.name]==parts(1),1));
    trace = phase2_run_case(p,c,a,parts(2),parts(3),dt);
    peakBatteryMW = max(abs(trace.Battery_Power_MW));
    batteryExcessMW = max(0,peakBatteryMW-p.Pbatt_MW);
    sagMask = trace.Time_s>=a.event_s-1e-10 & trace.LV_Voltage_pu<0.70;
    sagDuration_ms = longestRun(sagMask,dt)*1000;
    recloseAt = NaN;
    closeIndex = find(trace.Circuit_Closed_This_Step,1);
    if ~isempty(closeIndex)
        recloseAt = trace.Time_s(closeIndex);
    end
    ens_kWh = trapz(trace.Time_s,max(0,trace.Critical_Demand_MW-trace.Critical_Served_MW))/3.6;
    rows{k} = table(caseKeys(k),peakBatteryMW,batteryExcessMW, ...
        max(trace.Inverter_DC_Power_MW),max(abs(trace.DC_Link_Residual_MW)), ...
        sagDuration_ms,min(trace.PCC_Voltage_pu),min(trace.LV_Voltage_pu), ...
        recloseAt,ens_kWh,nnz(trace.Battery_Power_Limited), ...
        'VariableNames',{'Case','MaxAbsBatteryPower_MW','BatteryPowerExcess_MW', ...
        'Max_Inverter_DC_Power_MW','MaxAbs_DC_Residual_MW','LV_SagDuration_ms', ...
        'Min_PCC_pu','Min_LV_pu','Reclose_Time_s','Critical_ENS_kWh', ...
        'BatteryPowerLimit_Samples'});
    fprintf('Correction audit %d/%d: %s | battery %.6f MW | sag %.3f ms | reclose %.3f s\n', ...
        k,numel(caseKeys),caseKeys(k),peakBatteryMW,sagDuration_ms,recloseAt);
end
audit = vertcat(rows{:});
outFile = fullfile(root,'14_Results','Phase2_Campus_Failure_Correction_Audit.csv');
writetable(audit,outFile);
save(fullfile(root,'14_Results','Phase2_Campus_Failure_Correction_Audit.mat'), ...
    'audit','p','c','dt','-v7.3');
end

function d = longestRun(mask,dt)
edge = diff([false;logical(mask(:));false]);
starts = find(edge>0);
stops = find(edge<0);
d = max([0;stops-starts])*dt;
end
