# Resilient AI Data Centre Power Supply — Phase 3 v0.4.1

**Isaac Oguns · Electrical and Control Engineer · MATLAB R2024b / Simulink**

Phase 3 extends the 50 Hz grid-forming BESS campus study with an online double-conversion UPS service model, critical/noncritical load separation, enhanced GFM control, islanding and resynchronization logic, and a supervisory black-start envelope. This is a simulation study using synthetic load profiles and explicitly identified engineering assumptions.

> Phase 2 v0.3.1 is preserved. Its 792-row averaged-campus check file remains byte-identical in this branch and retains all 24 original failures. The Phase 2 release was not overwritten.

## Engineering purpose

AI computing campuses combine large, dynamic electrical demand with loads that cannot tolerate ordinary feeder disturbances. This study examines two distinct duties:

1. A campus battery inverter supports the campus AC network and can form an island when the utility breaker opens.
2. An online UPS rectifier/DC link/battery/inverter path supplies critical computing and essential control loads continuously, subject to finite power and stored-energy limits.

The supervisory interface keeps battery power/SOC limits, converter current limits, auxiliary load shedding, and reconnection permissives visible to a later energy-management layer. Phase 3 adds no AI dispatch, wind, or solar generation.

## System architecture

```mermaid
flowchart LR
  U[110 kV / 50 Hz utility] --> PCC[20 kV PCC and transformer]
  PCC --> BUS[0.4 kV campus AC bus]
  B[BESS 50 MW / 100 MWh] <--> C[60 MVA converter and GFM control]
  C --> PCC
  BUS --> AUX[Noncritical cooling and auxiliaries]
  BUS --> REC[UPS rectifier and current-limited input]
  REC --> DC[UPS DC link]
  UB[Dedicated 11 MWh UPS battery] <--> DC
  DC --> INV[Continuously operating UPS inverter]
  INV --> IT[Critical AI compute and essential controls]
  SUP[Droop / VSM / enhanced-GFM supervisor] --> C
  SYNC[Voltage, frequency, angle and dwell checks] --> PCC
  SHED[Selective auxiliary/GPU shedding] --> AUX
  subgraph AveragedStudy[Campus study · MATLAB and averaged Simulink]
    PCC
    BUS
    AUX
    REC
    DC
    UB
    INV
    IT
    B
    C
    SUP
    SYNC
    SHED
  end
  subgraph ModuleBench[Separate inherited PLECS module bench]
    PB[Switching bridge · DC link · current control · module protection]
  end
  C -. module-level comparison boundary only .- PB
```

The PLECS model is an inherited converter-module bench. It is not a switching-level whole-campus network or a switching UPS model. The campus and UPS service boundary is represented by averaged MATLAB and Simulink models.

## Phase 3 control and service models

### Grid-forming controls

The project compares grid-following control (GFL), P–f/Q–V droop, a virtual synchronous machine (VSM), and enhanced GFM. Enhanced GFM retains the Phase 2 VSM power-frequency oscillator and adds adaptive virtual impedance, reactive-current priority, and back-calculation anti-windup. The current-reference limit remains 1.10 pu; the averaged RMS protection trip remains 1.35 pu. No converter rating was increased.

Adaptive impedance uses a filtered current-dependent interpolation:

\[
\alpha=\operatorname{sat}_{[0,1]}\!\left(\frac{I/I_{max}-0.80}{0.20}\right),\qquad
Z_v=\operatorname{LPF}_{10\,ms}\{Z_0+\alpha(Z_{max}-Z_0)\}.
\]

Below the assumed 0.95 pu voltage threshold, the reactive-current request is prioritized and the active-current request is reduced to satisfy the same current circle:

\[
I_q^*=\max\{I_{q,raw},1.65(0.95-|V_{PCC}|)_+\},\qquad
|I_d^*|\le\sqrt{I_{max}^2-|I_q^*|^2}.
\]

The 0.95 pu threshold, slope, impedance interpolation, and 8 ms outer-loop anti-windup tracking time are study settings, not grid-code requirements. The Phase 2 synchronism thresholds remain unchanged: 0.10 pu voltage difference, 0.15 Hz frequency difference, 6° phase difference, and 80 ms dwell.

### Online double-conversion UPS

The UPS uses campus AC → rectifier → DC link → continuously operating inverter → critical bus, with a dedicated battery connected at the DC link. During an energized GFM island, the UPS rectifier remains connected to the campus AC bus. The battery supplies any shortfall between available rectifier power and inverter demand. If the campus AC bus is unavailable or outside the front-end envelope, the battery supplies the inverter directly. This corrects the earlier model topology that incorrectly tied rectifier availability to the utility breaker.

The assumed UPS comprises sixteen 3 MVA modules (48 MVA installed; 45 MVA after one module loss) at 0.99 power factor, giving a calculated 44.55 MW N−1 active limit. The dedicated battery is 11 MWh, initial SOC 90%, with a 20% study floor. At 41.55 MW critical output, the idealized efficiency-adjusted energy estimate is 7.433 MWh, or about 10.74 minutes. These are engineering assumptions, not a selected product specification.

The critical-load profile is synthetic. It separates essential controls/network demand from GPU compute; GPU demand is curtailed first when the UPS envelope is exceeded. Cooling and other campus auxiliaries remain noncritical on the campus AC bus.

## Executed results

| Validation item | Result | Interpretation |
|---|---:|---|
| Phase 2 averaged campus checks | 768/792 pass; **24 failures retained** | Unchanged original baseline; see failure table and source CSV |
| Phase 3 comparison campaign | 105 runs (45 original architecture, 60 online UPS architecture) | Completed scenarios across controllers and load profiles |
| Phase 3 UPS checks | 540/540 pass | UPS energy, service, SOC, current, power, and balance checks in the Phase 3 model |
| Native Simulink UPS trace audit | 4/4 pass | MATLAB and Simulink SOC, battery power, served power, and unserved power traces agree within 1e-8 |
| Black-start envelope checks | 8/8 pass | Supervisory averaged-model checks only; not a site capability demonstration |
| Targeted island topology runs | 16 runs | Eight control/load combinations at 250 µs and 125 µs; convergence table supplied |

For the recomputed-load island event, the original campus model reports critical-load ENS of 16.477 kWh (GFL), 1.121 kWh (droop), and 1.131 kWh (VSM), with interruption durations of 2.600 s, 1.967 s, and 1.955 s. With the online UPS model, all four controller cases report zero interruption and only approximately 2.5e-19 kWh numerical-residual ENS over this short event. That is a model-boundary result; the UPS still has finite power and energy, and it does not imply indefinite continuity.

For the corrected recomputed-load island cases, droop, VSM, and enhanced GFM reclose at 3.1515 s, 3.12475 s, and 3.1235 s. Their measured reclose mismatches meet the unchanged limits. For the published Equation 19 load set, VSM and enhanced GFM reclose at 3.653 s and 3.652 s; published-load droop remains inhibited. The two original Phase 2 reclosure failures remain in the baseline failure record even where a Phase 3 topology/controller replay succeeds.

The GFL branch has no independent island-forming frequency. Its dead-bus close at the requested time uses a separate voltage-based dead-bus permissive (campus bus below 0.10 pu while the utility is above 0.90 pu); frequency and phase-angle mismatch are not defined for a verified dead bus. It is not counted as a GFM synchronization result.

### Figures and data

- [Architecture comparison](../../figures/phase3/Phase3_Architecture_Comparison.png)
- [Corrected online-UPS island continuity](../../figures/phase3/Phase3_UPS_Island_Continuity.png)
- [UPS autonomy sensitivity](../../figures/phase3/Phase3_UPS_Autonomy_Sensitivity.png)
- [Black-start envelope](../../figures/phase3/Phase3_BlackStart_Envelope.png)
- [Island topology before/after investigation](../../figures/phase3/Phase3_Island_Topology_Before_After.png)
- [Reconnection window and permissives](../../figures/phase3/Phase3_Island_Resynchronization_Before_After.png)

The complete Phase 2 copy audit found 199 common files: all matched exactly except the Phase 3 README; four missing items were regenerable Simulink/Python caches. The authoritative Phase 2 release remains untouched. Raw data, check tables, checkpoints, and MAT files are under `08_Phase3_Results/`; a SHA-256 file manifest is included there. The [technical report](Phase3_Technical_Report_v0.4.1.md) and parameter audit contain interpretation and assumption boundaries.

## Supplemental PLECS UPS module bench

A separate 250 kVA module-level UPS bench was added to investigate an LC output filter and complete a filtered fault-on check. It uses a 250 µH series inductor and a damped 22 µF / 0.5 Ω per-phase shunt capacitor. The synthetic 400 V, 50 Hz case has a 200 kW base load, a 47.5 kW step at 80 ms, and a 20% utility sag from 40 to 55 ms. This is separate from the 50 MW campus/BESS/UPS supervisory model.

The averaged and switching runs completed five cases with 122/122 configured checks passing. During the 15 ms sag, utility phase-equivalent RMS fell to 46.188 V (0.20 pu), while the mean critical output remained 230.940 V in the averaged cases and 231.257 V in the switching case. Post-clearance means were 230.940 V and 231.186 V. At 25% initial SOC, battery discharge peaked at 415.56 A against the project's assumed 450 A ceiling. At 90% SOC, battery charging was rejected. The switching run recorded 4.459% voltage THD against a 5% project design target and a 67.53 J DC-link balance residual (0.135%). The switching sag envelope ranged from 0.944 to 1.073 pu, including PWM ripple and transient response.

The 15 ms module event is shorter than one 50 Hz cycle; it does not demonstrate the unchanged 20 ms campus undervoltage screen, whole-campus three-phase fault ride-through, hardware performance, or grid-code compliance. A 5 µs versus 2.5 µs Simulink solver-step comparison produced byte-identical PLECS discrete-state traces because the PLECS electrical state updates at a 10 µs base. That result does not establish solver convergence.

The [fault-on ride-through figure](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate), [fault-on audit CSV](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate), five per-case trace CSVs/plots, checkpoints, and campaign check tables are in the same folder. Recompute the trace audit without rerunning the power model with `06_Phase3_MATLAB/phase3_audit_lc_filter_fault_on.m`. See the [LC filter and solver investigation](Phase3_LC_Filter_Solver_Investigation.md) for solver failures, exact settings, calculations, and limits.

## Retained Phase 2 failures

| Failure group | Count | Observed result | Status in Phase 3 |
|---|---:|---|---|
| LV sag screen: voltage sag | 3 | 104.5–130 ms below 0.70 pu vs 20 ms screen | Retained; campus voltage performance not corrected by UPS service |
| LV sag screen: three-phase fault | 6 | 100 ms below screen | Retained |
| LV sag screen: line-to-line fault | 6 | 100 ms below screen | Retained |
| LV sag screen: current saturation | 1 | 162.5 ms below screen | Retained |
| LV sag screen: 24 ms three-phase event | 6 | 24 ms below screen | Retained |
| Supervised reconnection: published Eq. 19 load | 2 | Droop and VSM reclosure absent in original Phase 2 model | Retained in original; Phase 3 replay resolves VSM but published-load droop is still inhibited |

The 0.70 pu / 20 ms criterion is the project’s unchanged engineering screen. It is not presented as a verified European grid-code requirement. UPS critical-load continuity and campus LV-voltage compliance are different quantities.

## Reproducibility

Use MATLAB R2024b with Simulink. Add the Phase 2 and Phase 3 MATLAB folders to the path, then run from the project root:

```matlab
root = pwd;
addpath(fullfile(root,'03_MATLAB'), fullfile(root,'06_Phase3_MATLAB'));
phase3_simulate(root, 2.5e-4);
phase3_island_topology_validation(root);
phase3_ups_sensitivity(root, 2.5e-4);
phase3_blackstart_test(root);
phase3_build_ups_simulink(root, "IslandReclose", "EnhancedGFM", "Recomputed");
phase3_make_publication_figures(root);
phase3_plot_island_topology(root);
```

The campaign uses checkpoints and source/parameter fingerprints. Existing checkpoints are reused only when signatures match. PLECS is needed only for the separate inherited switching-module bench, not for the averaged Phase 3 campus campaign.

## Limitations

- No hardware, HIL, site telemetry, vendor product model, or grid-code compliance validation.
- The campus electrical network and UPS service model are averaged; the UPS DC/DC stage and inverter are not switching EMT models.
- The PLECS switching model is module-level only, not a campus/UPS switching model.
- Synthetic AI load steps are not measured facility data.
- Battery ageing, temperature, detailed electrochemistry, transformer inrush/residual flux, breaker arcing, relay coordination, neutral/grounding transients, and facility protection selectivity are not modeled.
- The 4–5 s transient studies do not establish minutes-long service. Autonomy sensitivities show about 643.9 s at 11 MWh / 90% SOC for a 41.55 MW critical demand before first shortfall; at 21% initial SOC, only about 9.1 s. The power-limit study shows immediate total-load shortfall if N−1 active capacity is set to 40 MW, even though essential load can continue while GPU demand is shed.

## References and audit trail

UPS topology and control concepts are cited in [the technical report](Phase3_Technical_Report_v0.4.1.md). Parameter classification is in [the Phase 3 parameter audit](../../data/parameters/Phase3_UPS_GFM_Parameter_Audit.csv). The preserved Phase 2 README is stored at `08_Phase3_Results/Phase2_v0.3.1_README.md`.

