% Reproducibly classify each of the 24 retained Phase 2 failed rows.
root = fileparts(fileparts(mfilename('fullpath')));
src = fullfile(root,'14_Results','Phase2_Failed_Checks.csv');
dst = fullfile(root,'17_Phase3_1_Validation','Phase31_Phase2_Failure_Investigation_Matrix.csv');
F = readtable(src,'TextType','string');
assert(height(F)==24,'phase31:FailureRows','Expected 24 preserved failure rows.');
n=height(F); cls=strings(n,1); cause=strings(n,1); location=strings(n,1);
physics=strings(n,1); control=strings(n,1); ups=strings(n,1); action=strings(n,1);
criterion=strings(n,1); source=strings(n,1);
for k=1:n
    c=F.Case(k);
    location(k)="Campus LV bus; PCC and LV were measured separately in Phase 2.";
    criterion(k)="Project acceptance benchmark: LV below 0.70 pu for no more than 20 ms; not a grid-code claim.";
    ups(k)="UPS module-only validation; no campus LV integration. Mitigation of this row is unverified.";
    action(k)="Preserve failure; rerun the same criterion after any separately justified design change.";
    if contains(c,"VoltageSag")
        cls(k)="Physical source disturbance and controller support limitation";
        cause(k)="Imposed 0.62 pu source sag lasts 130 ms; the LV threshold is violated during the sustained external disturbance.";
        physics(k)="PCC minimum 0.610 pu and LV minimum 0.604 pu; finite source and converter current envelope.";
        control(k)="GFL LV undervoltage lasts 130 ms; Droop 104.75 ms and VSM 104.50 ms improve response but still exceed 20 ms.";
        action(k)="Assess upstream support or separately sized ride-through and validate at PCC and campus LV; do not credit UPS without integrated site simulation.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; Phase2_Averaged_Checks.csv.";
    elseif contains(c,"ThreePhaseFault_24ms")
        cls(k)="Fault-clearing time exceeds project criterion";
        cause(k)="LV voltage is below threshold for the programmed 24 ms fault-on interval, 4 ms beyond the unchanged screen.";
        physics(k)="Fault shunt remains applied for 24 ms; clearing time exceeds the criterion before breaker/measurement margin.";
        control(k)="No controller restores the campus LV above threshold while this fault remains applied.";
        action(k)="Keep original 24 ms failure; separately coordinate clearing below 20 ms with margin or validate an independent ride-through path.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; row-specific Source_CSV.";
    elseif contains(c,"ThreePhaseFault")
        cls(k)="Fault-current and protection-coordination physical limitation";
        cause(k)="Three-phase fault remains applied for 100 ms; voltage is depressed throughout the fault-on interval.";
        physics(k)="Minimum LV/PCC: 0.6189/0.6253 pu recomputed, 0.6082/0.6179 pu published Eq.19; fault is sustained.";
        control(k)="GFM current limits prevent enforcing nominal voltage into the fault; GFL follows the depressed PCC.";
        action(k)="Investigate clearing/protection coordination and fault-current envelope; keep the baseline rating and 100 ms test unchanged.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; Phase2_Averaged_Checks.csv.";
    elseif contains(c,"LineToLineFault")
        cls(k)="Unbalanced-fault and converter-current limitation";
        cause(k)="Line-to-line fault remains applied for 100 ms and produces a persistent unbalanced LV voltage depression.";
        physics(k)="Minimum LV/PCC: 0.5061/0.5114 pu recomputed, 0.5046/0.5126 pu published Eq.19.";
        control(k)="Sequence current demand is bounded; GFM cannot maintain 0.70 pu at the faulted bus and GFL tracks the sagged PCC.";
        action(k)="Retain failure; assess fault isolation and sequence-current control with unchanged ratings, then validate each phase and LV bus.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; Phase2_Averaged_Checks.csv.";
    elseif contains(c,"CurrentSaturation")
        cls(k)="Grid-following limitation in weak-grid current saturation";
        cause(k)="A 0.48 pu, 180 ms sag at SCR 2, 94% load and 44 MW dispatch demand drives the GFL plant into its current envelope.";
        physics(k)="PCC/LV minima 0.4468/0.4417 pu; LV stays under 0.70 pu for 162.5 ms.";
        control(k)="GFL lacks an independent voltage reference during deep weak-grid saturation.";
        action(k)="Evaluate dispatch derating, selective shedding, upstream support or alternative rating as explicit sensitivities; do not modify baseline rating.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; Phase2_Averaged_Checks.csv.";
    elseif contains(c,"IslandReclose")
        cls(k)="Supervisory safe inhibit and island load-envelope mismatch";
        location(k)="Campus LV bus and reclose permissive; PCC and LV are separate measurement points.";
        criterion(k)="Reclose only when synchronization permissives are met; retain the 0.90 pu minimum-voltage permissive.";
        cause(k)="Published Eq.19 island case is only about 0.76–0.77 pu before close, below 0.90 pu; breaker is safely held open.";
        physics(k)="Published load exceeds the modeled 50 MW battery support envelope at the tested point.";
        control(k)="No completed supervised island voltage restoration/reclose sequence; synchronizer correctly inhibits unsafe closing.";
        ups(k)="UPS could supply its own isolated critical output, but does not restore campus LV or authorize reclosure; site integration is untested.";
        action(k)="Preserve safe inhibit; reconcile load, shed/curtail noncritical demand, restore voltage/frequency, then test synch-check close logic.";
        source(k)="Phase2_Campus_Failure_Correction_v0.3.1.md retained-failure section; Phase2_Averaged_Checks.csv.";
    else
        cls(k)="Unresolved"; cause(k)="Cause not established.";
        physics(k)="Not established."; control(k)="Not established.";
        action(k)="Keep as unresolved and investigate before claiming design acceptance.";
        source(k)=F.Source_CSV(k);
    end
    if contains(c,"ThreePhaseFault") || contains(c,"LineToLineFault")
        if contains(c,"Published_Eq19"), source(k)=source(k)+" Published_Eq19 configuration.";
        else, source(k)=source(k)+" Recomputed configuration."; end
    end
end
M=[F table(cls,cause,location,criterion,physics,control,ups,action,source)];
M.Properties.VariableNames(end-8:end)={'FailureClass','RootCause','MeasurementLocation', ...
    'AcceptanceCriterion','PhysicalLimitation','ControllerLimitation', ...
    'Phase3UPSMitigationEvidence','ProposedCorrectiveAction','SourceAndEvidence'};
writetable(M,dst);
fprintf('Wrote %d retained failure rows to %s\n',height(M),dst);
