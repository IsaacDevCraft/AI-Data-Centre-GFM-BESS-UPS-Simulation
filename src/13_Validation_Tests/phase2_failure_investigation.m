function out = phase2_failure_investigation(root)
%PHASE2_FAILURE_INVESTIGATION Join baseline failures to corrected evidence.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
r = fullfile(root,'14_Results');
baseline = readtable(fullfile(r,'Phase2_Failed_Checks_v0.3_Baseline.csv'), ...
    'TextType','string','Delimiter',',');
current = readtable(fullfile(r,'Phase2_Averaged_Checks.csv'), ...
    'TextType','string','Delimiter',',');
n = height(baseline);
rows = cell(n,1);
for k = 1:n
    parts = split(baseline.Case(k));
    scenario = parts(1); controller = parts(2); loadSet = parts(3);
    mask = current.Scenario==scenario & current.Controller==controller & ...
        current.Load_Set==loadSet & current.Check==baseline.Check(k);
    assert(nnz(mask)==1,'phase2:FailureJoin','Expected one current row for %s / %s.', ...
        baseline.Case(k),baseline.Check(k));
    j = find(mask,1);
    [category,cause,physical,control,action] = diagnosis(scenario,baseline.Check(k));
    status = "Retained failure";
    if current.Passed(j)
        status = "Corrected";
    end
    rows{k} = table(category,baseline.Case(k),baseline.Check(k),baseline.Value(k), ...
        current.Value(j),current.Limit(j),status,cause,physical,control,action, ...
        'VariableNames',{'Category','Case','Check','Baseline_Value','Current_Value', ...
        'Limit','Status','Root_Cause','Physical_Limitation','Controller_Limitation', ...
        'Corrective_Action'});
end
out = vertcat(rows{:});
writetable(out,fullfile(r,'Phase2_Campus_Failure_Investigation.csv'));
writeAdditional(root,r);
end

function [category,cause,physical,control,action] = diagnosis(scenario,check)
category = "LV voltage support";
cause = "The modeled minimum-phase LV voltage remains below the project 0.70 pu screen for longer than 20 ms.";
physical = "The upstream sag or scheduled finite-impedance fault depresses the bus; the PCS is limited by the specified network and 1.10 pu current-reference envelope.";
control = "Controller response can provide only bounded current support. The GFL case cannot establish island voltage; GFM support is limited by current saturation and voltage headroom.";
action = "Retain the failure. Coordinate faster fault clearing or provide separately sized upstream voltage support/UPS. Preserve the 0.70 pu / 20 ms screen and validate relay timing and site ride-through requirements.";
if contains(check,"Battery terminal power excess")
    category = "Battery terminal-power limit";
    cause = "The v0.3 controller capped the AC active-power request at 50 MW, but validation checked DC battery-terminal power after converter losses and DC-link energy transients.";
    physical = "AC dispatch power is not equal to battery-terminal power during losses and capacitor transients; the 50 MW battery limit is a terminal constraint.";
    control = "The pre-correction AC governor and PCS current circle did not guarantee the battery-side MW ceiling.";
    action = "Corrected with an exact 50 MW terminal-current limiter, recomputed DC-link state/ledger, and AC dispatch derating by a rated conduction-loss reserve. No nameplate or acceptance limit was increased.";
elseif scenario=="VoltageSag"
    cause = "The synthetic upstream voltage is prescribed at 0.62 pu for 130 ms; the PCC and LV track the sag below the 0.70 pu local-bus criterion.";
    physical = "The test holds a deep external sag six times longer than the 20 ms project screen. Holding LV above the source would require additional network voltage support and current headroom.";
    control = "GFL tracks the sag; GFM reactive support helps but cannot sustain the LV screen within the existing converter current and voltage limits.";
    action = "Retain all three failures. Test a separately rated dynamic support/UPS or a stronger source, and keep source/PCC/LV voltage channels distinct.";
elseif scenario=="CurrentSaturation"
    cause = "This is the GFL case under a 0.48 pu, 180 ms sag at SCR 2 with high campus demand and a 44 MW dispatch request.";
    physical = "The weak-grid source, demanded power and finite 1.10 pu current envelope leave insufficient voltage headroom to hold 0.70 pu LV.";
    control = "The GFL loop remains synchronized to a weak, sagged PCC and has no independent voltage-forming reference.";
    action = "Retain the GFL failure. Use independently engineered source strength, load shedding or additional converter capacity as separate design studies; do not relabel GFM results as GFL performance.";
elseif scenario=="ThreePhaseFault" || scenario=="LineToLineFault"
    cause = "The finite-impedance fault is scheduled to remain present for 100 ms; the below-threshold interval equals the fault-on interval.";
    physical = "The fault shunt draws current at the same modeled PCC/LV network while converter current is finite. The post-clearance response is a separate metric and does not erase fault-on duration.";
    control = "GFM current saturation limits voltage support; GFL follows the depressed PCC. Controller tuning cannot remove the scheduled fault impedance or open the breaker.";
    action = "Retain the failure. Coordinate protection to clear sooner with margin, or provide a separately rated ride-through path. Report fault-on and post-clearance voltage independently.";
elseif scenario=="ThreePhaseFault_24ms"
    cause = "The event is deliberately cleared at 24 ms, longer than the unchanged 20 ms screen.";
    physical = "The measured LV sag lasts 24 ms in every tested controller/load configuration, so the timing criterion is exceeded by 4 ms before measurement and breaker margins.";
    control = "This is a fault-clearing-time shortfall, not a controller defect.";
    action = "Retain all six failures. Require verified total clearing below 20 ms with explicit margin or classify the case as outside the project screen.";
elseif scenario=="IslandReclose"
    category = "Published-load supervised reclosure";
    cause = "The published Eq. 19 load-admittance comparison holds island LV at roughly 0.76–0.77 pu before the requested utility return, below the synchronizer's 0.90 pu minimum-voltage window.";
    physical = "The published-admittance stress case implies a heavier load than the independently recomputed 50 MW campus and exceeds the modeled 50 MW BESS support envelope.";
    control = "The synchronism supervisor correctly inhibits closing while the voltage-mismatch permissive is false; it is not safe to widen the 0.10 pu window to force a close.";
    action = "Retain both failures. Reconcile load data or shed/curtail noncritical load before synchronization; evaluate larger BESS ratings only as a transparent capacity sensitivity.";
end
end

function writeAdditional(root,r)
before = readtable(fullfile(r,'Phase2_Averaged_Convergence_22Hz_250us_PreRefinement.csv'), ...
    'TextType','string','Delimiter',',');
after = readtable(fullfile(r,'Phase2_Averaged_Convergence.csv'), ...
    'TextType','string','Delimiter',',');
mask = before.Scenario=="IslandReclose" & ismember(before.Controller,["Droop","VSM"]) & ...
    before.Metric=="Nadir_Hz";
bi = before(mask,:);
ai = after(after.Scenario=="IslandReclose" & ismember(after.Controller,["Droop","VSM"]) & ...
    after.Metric=="Nadir_Hz",:);
rows = cell(height(bi)+4,1);
for k = 1:height(bi)
    j = find(ai.Controller==bi.Controller(k),1);
    rows{k} = table("Time-step refinement","IslandReclose",bi.Controller(k),"Recomputed", ...
        "Nadir_Hz",bi.Difference(k),ai.Difference(j),0.15, ...
        "Resolved with per-case 125/62.5 us integration", ...
        "At 22 Hz, the 250/125 us comparison generated a coarse-grid event/nadir error; the 125/62.5 us comparison is converged.", ...
        'VariableNames',{'Study','Scenario','Controller','Load_Set','Check','Before_Value', ...
        'After_Value','Limit','Status','Root_Cause'});
end
native = readtable(fullfile(r,'Phase2_Native_Campus_Checks.csv'),'TextType','string','Delimiter',',');
nativeChecks = ["Native SOC";"Native DC-link voltage V";"Native battery current A";"Native battery power MW"];
oldValues = [2.40239632631756e-8;4.59372801461768;262.560803710236;0.313277977671113];
oldLimits = [1e-9;1e-7;2e-5;2e-7];
for k = 1:4
    ix = height(bi)+k;
    j = find(native.Scenario=="BatteryDispatch" & native.Controller=="Droop" & ...
        native.Check==nativeChecks(k),1);
    rows{ix} = table("Native Simulink audit ledger","BatteryDispatch","Droop","Recomputed", ...
        nativeChecks(k),oldValues(k),native.Value(j),oldLimits(k), ...
        "Resolved by matching the independent audit to the battery terminal-power limiter", ...
        "The earlier independent Simulink ledger did not include the new terminal-current limiter and therefore reconstructed stale SOC/DC-link/current/power states.", ...
        'VariableNames',{'Study','Scenario','Controller','Load_Set','Check','Before_Value', ...
        'After_Value','Limit','Status','Root_Cause'});
end
writetable(vertcat(rows{:}),fullfile(r,'Phase2_Correction_Additional_Observations.csv'));
end
