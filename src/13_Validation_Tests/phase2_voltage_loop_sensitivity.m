function out = phase2_voltage_loop_sensitivity(root)
%PHASE2_VOLTAGE_LOOP_SENSITIVITY Test a physically motivated GFM bandwidth refinement.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
addpath(fullfile(root,'03_MATLAB'));
p = phase2_parameters();
base = phase2_control_settings(p);
cases = phase2_cases(p);
a = cases(find([cases.name]=="CurrentSaturation",1));
bandwidths = [18,22,26];
controllers = ["Droop","VSM"];
rows = cell(numel(bandwidths)*numel(controllers),1);
ix = 0;
for bw = bandwidths
    c = base;
    c.outerBandwidth_Hz = bw;
    wv = 2*pi*bw;
    c.Kpv = 2*c.voltageDamping*wv*c.voltageShaping_s;
    c.Kiv = wv^2*c.voltageShaping_s;
    for controller = controllers
        ix = ix+1;
        t = phase2_run_case(p,c,a,controller,"Recomputed",250e-6);
        below = t.Time_s>=a.event_s-1e-10 & t.LV_Voltage_pu<0.70;
        dSag = longestRun(below,250e-6)*1000;
        rows{ix} = table(controller,bw,dSag,min(t.LV_Voltage_pu), ...
            max(t.PCS_Current_pu),max(t.PCS_Reference_Current_pu), ...
            max(abs(t.Battery_Power_MW)),max(abs(t.DC_Link_Residual_MW)), ...
            'VariableNames',{'Controller','OuterBandwidth_Hz','LV_SagDuration_ms', ...
            'Min_LV_pu','Peak_Current_pu','Peak_CurrentReference_pu', ...
            'PeakAbs_BatteryPower_MW','MaxAbs_DCResidual_MW'});
        fprintf('Voltage-loop sensitivity: %s %g Hz | sag %.3f ms | LV minimum %.4f pu\n', ...
            controller,bw,dSag,min(t.LV_Voltage_pu));
    end
end
out = vertcat(rows{:});
writetable(out,fullfile(root,'14_Results','Phase2_Voltage_Loop_Sensitivity.csv'));
end

function d = longestRun(mask,dt)
edge = diff([false;logical(mask(:));false]);
starts = find(edge>0);
stops = find(edge<0);
d = max([0;stops-starts])*dt;
end
