function out = phase2_island_sensitivity(root)
%PHASE2_ISLAND_SENSITIVITY Check GFM voltage-loop tuning vs discrete convergence.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
addpath(fullfile(root,'03_MATLAB'));
p = phase2_parameters();
base = phase2_control_settings(p);
cases = phase2_cases(p);
sat = cases(find(string({cases.name})=="CurrentSaturation",1));
island = cases(find(string({cases.name})=="IslandReclose",1));
bandwidths = [18,20,21,22];
controllers = ["Droop","VSM"];
steps = [250e-6,125e-6,62.5e-6];
rows = cell(numel(bandwidths)*numel(controllers)*numel(steps),1);
ix = 0;
for bw = bandwidths
    c = base;
    c.outerBandwidth_Hz = bw;
    wv = 2*pi*bw;
    c.Kpv = 2*c.voltageDamping*wv*c.voltageShaping_s;
    c.Kiv = wv^2*c.voltageShaping_s;
    for controller = controllers
        satTrace = phase2_run_case(p,c,sat,controller,"Recomputed",250e-6);
        below = satTrace.Time_s>=sat.event_s-1e-10 & satTrace.LV_Voltage_pu<0.70;
        satSag_ms = longestRun(below,250e-6)*1000;
        for dt = steps
            t = phase2_run_case(p,c,island,controller,"Recomputed",dt);
            valid = t.Time_s>=island.event_s-1e-10 & logical(t.PCC_Frequency_Valid);
            nadir = min(t.Frequency_Hz(valid),[],'omitnan');
            if isempty(nadir), nadir = NaN; end
            ix = ix+1;
            rows{ix} = table(controller,bw,dt*1e6,satSag_ms,nadir, ...
                max(t.PCS_Reference_Current_pu),max(abs(t.Battery_Power_MW)), ...
                max(abs(t.Power_Residual_MW)),max(abs(t.DC_Link_Residual_MW)), ...
                'VariableNames',{'Controller','OuterBandwidth_Hz','IslandStep_us', ...
                'CurrentSaturationSag_ms','IslandFrequencyNadir_Hz', ...
                'PeakCurrentReference_pu','PeakAbsBatteryPower_MW', ...
                'MaxAbsACResidual_MW','MaxAbsDCResidual_MW'});
            fprintf('BW %g Hz | %s | dt %.4g s | saturation %.3f ms | island nadir %.5f Hz\n', ...
                bw,controller,dt,satSag_ms,nadir);
        end
    end
end
out = vertcat(rows{:});
fine = out(out.IslandStep_us==min(out.IslandStep_us),:);
for k = 1:height(out)
    match = fine.Controller==out.Controller(k) & fine.OuterBandwidth_Hz==out.OuterBandwidth_Hz(k);
    out.DeltaNadirToFinest_Hz(k) = abs(out.IslandFrequencyNadir_Hz(k)-fine.IslandFrequencyNadir_Hz(match));
end
out.ConvergencePass = out.DeltaNadirToFinest_Hz<=0.15;
writetable(out,fullfile(root,'14_Results','Phase2_Campus_Bandwidth_Convergence_Sensitivity.csv'));
end

function d = longestRun(mask,dt)
edge = diff([false;logical(mask(:));false]);
starts = find(edge>0);
stops = find(edge<0);
d = max([0;stops-starts])*dt;
end
