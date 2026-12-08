# Phase 2.3 — Model Reconciliation, Failure Correction and Campus Validation

**Development evidence report | MATLAB R2024b, Simulink and PLECS Blockset**  
**Evidence snapshot: 7 December 2026**  
**Disposition: incomplete; NO-GO for Phase 4**

## 1. Executive result

Phase 2.3 reconciled the MATLAB and Simulink averaged implementations for selected cases and investigated the retained island-reclosure failure. The original Phase 2.2 archive, failed checks and raw results remain preserved. Two selected matched cases pass the predeclared waveform criteria, while the weak-grid case fails maximum pointwise-difference criteria because the two implementations switch an UPS input breaker one 250 µs sample apart near a threshold crossing. One focused MATLAB island-transfer candidate passes its nine scoped checks. It is not yet confirmed in Simulink or PLECS.

Phase 2.3 is **not complete**. There is no coupled campus-level PLECS model; the weak-grid cross-platform gate remains failed; the 76 expanded-campaign LV failures have not all been individually audited against their raw traces; the focused MATLAB island candidate is not confirmed in Simulink or PLECS; and broad regression was intentionally not run after the agreement gate failed. Recommendation: **NO-GO for Phase 4**.

## 2. Preservation and provenance

Phase 2.3 work is stored in this separate development directory. `11_Release/Phase2_2_v0.2_evidence_candidate.zip` has SHA-256 `ec0ca91fb8f7f2461c76f726691c2dd7ad9830ba56df35f37137813ea5035cf1`, matching `11_Release/SHA256SUMS.txt` and the Phase 2.2 manifest. No Phase 2.2 archive or raw result was overwritten.

The Phase 2.2 fresh campaign remains 190/190 simulations completed, 2,296/2,375 configured checks passed, and 79 failed checks retained. Those are 76 rows failing the expanded campaign’s campus LV 0.70 pu / 20 ms screen plus three checks in the coordinated Enhanced-GFM island-reclosure case. The 76 are expanded-campaign failed checks, not 76 distinct Phase 2.1 failures. The 24 Phase 2.1 failure records remain separately preserved.

## 3. Priority 1 — MATLAB and Simulink discrepancy

### 3.1 Preserved mismatch

For `VoltageSag / D_Coordinated / Droop / Recomputed`, the preserved Phase 2.2 peak BESS current was 1.1140595 pu in MATLAB and 0.5971031 pu in Simulink, a difference of 0.5169564 pu. Both use a 60 MVA / 20 kV line-to-line RMS base, giving

\[
I_{base}=\frac{S_{base}}{\sqrt{3}V_{LL,base}}=1.732\;\mathrm{kA\ RMS}.
\]

The logged current is the magnitude of a complex positive-sequence RMS phasor in both implementations. Peak-vs-RMS definitions and per-unit bases do not explain the discrepancy. The two peaks correspond to about 1.930 kA RMS and 1.034 kA RMS on that base.

### 3.2 Source-audit root cause

The dominant cause was non-equivalent control and state equations:

| Item | MATLAB Phase 2.2 | Simulink Phase 2.2 | Consequence |
|---|---|---|---|
| Current reference | Voltage-control PI, then current/power/SOC limiting | Algebraic dispatch/reactive-support reference | Different reference trajectories |
| Converter current response | Inner current PI, modulation saturation and filter/network state update | First-order current lag | Different plant dynamics and transient overshoot |
| Initial current | Settled initial network state | Real dispatch current, zero quadrature component | Different initial electrical state |
| DC-link state | Initialized from battery OCV/polarization/dispatch | Set to nominal voltage with zero polarization | Different battery-side state |
| Fault/network handling | Positive/negative sequence for asymmetrical faults; case-specific SCR | Scalar positive-sequence fault representation; fixed parameter SCR in earlier S-function | Not equivalent for weak-grid/asymmetric events |

The MATLAB reference reached its 1.10 pu ceiling; the Simulink reference peaked at 0.821698 pu. MATLAB measured current exceeded its reference ceiling by 0.01406 pu, so a separate transient-limit check remains relevant. Source audit: `07_Validation/Model_Reconciliation/Current_Mismatch_Root_Cause.md`; preserved waveform evidence is in the same folder and the Phase 2.2 campaign results.

### 3.3 Predeclared agreement criteria

The criteria were declared before corrected matched tests. They are project reproducibility tolerances, not grid-code or equipment limits. Preconditions require identical event timestamps, controller equations, loads, grid/fault configuration, parameter revision, initial SOC and electrical states, per-unit/RMS conventions, discrete and controller sampling intervals, and aligned output samples.

For full aligned traces: max absolute error ≤0.02 pu; RMSE ≤0.01 pu; event-window peak difference ≤2%; final SOC difference ≤0.001 pu; integrated energy difference ≤1% with a nonzero floor for near-zero cases; and event/protection transitions within one common sample. Missing or nonfinite values fail. Full definition: `07_Validation/Model_Reconciliation/Cross_Platform_Agreement_Criteria.md`.

### 3.4 Corrected matched-case results

The updated shared parameter source is `03_MATLAB/phase23_shared_parameters.m`; corrected Simulink S-function/build scripts and full-waveform evidence are in `03_MATLAB/` and `07_Validation/Model_Reconciliation/`.

| Matched case | Result | Selected metrics |
|---|---|---|
| Balanced sag, reconciled, r3 | Pass | Current RMSE 0.000681 pu; max difference 0.002004 pu; relative peak difference 3.79×10⁻⁶; PCC/LV max errors <0.00008 pu; final SOC max error 1.92×10⁻⁸ pu; DC-link max error 2.54 V |
| Line-to-line fault, reconciled | Pass | Current RMSE 0.001496 pu; max 0.005691 pu; reference max 0.005628 pu; PCC/LV max error <0.00031 pu; SOC max error 5.91×10⁻⁸ pu; DC-link max error 6.96 V |
| Weak grid, SCR 2, reconciled, r3 | **Fail** | Current RMSE 0.001619 pu but max 0.048461 pu; reference RMSE 0.004585 pu but max 0.117972 pu; PCC max 0.033275 pu; LV max 0.036097 pu. SOC and DC link meet tolerance. Four channels exceed the 0.02 pu maximum-error criterion. |

### 3.5 Weak-grid residual root cause

An instrumented comparison logged filtered RMS UPS-input voltage and its undervoltage timer. At approximately 0.15925 s, the two filtered values straddle the 0.90 pu transfer threshold by only about 0.00006 pu. With 250 µs sampling and a 2 ms debounce, the Simulink input breaker opens at approximately 0.16125 s and the MATLAB breaker at 0.16150 s: a one-sample difference. Once one model removes UPS rectifier load before the other, the load/network state differs and later BESS/PCC waveform errors exceed the maximum tolerance.

This is a discrete threshold-grazing and event-order sensitivity, not a remaining RMS/peak conversion issue. No transfer threshold or acceptance tolerance was changed to obtain a pass. The weak-grid comparison remains failed, so broad cross-platform regression was not launched.

## 4. Priority 2 — Integrated PLECS campus model

This requirement is **not implemented**. Native PLECS Blockset averaged and switching UPS module models exist in `04_PLECS_Models/UPS_Module/`. They are converter-module tests, not an electrically coupled campus containing the utility, transformer/distribution impedances, BESS, battery/DC link, UPS rectifier/inverter/storage, IT and auxiliary loads, breakers and protection. A save-as exploration produced `Phase23_PLECS_UPS_Module_Exploration.slx`, which remains an unchanged module-level circuit. Its temporary campus-sounding filename was corrected and the retained placeholder is explicitly labelled `Phase23_Campus_Coupled_Averaged_NOT_INTEGRATED.slx`; neither file is evidence of campus coupling. See `04_PLECS_Models/Campus_Coupled/README.md`.

The MATLAB campaign contains a coupled averaged campus representation. The selected Simulink model is a matched averaged implementation for selected cases. Neither is a native PLECS campus model. There is therefore no Phase 2.3 PLECS campus result. Module tests do not prove campus-level voltage recovery or BESS–UPS interaction.

## 5. Priority 3 — Retained LV undervoltage failures

### 5.1 Counts and classification

`07_Validation/Phase23_Failure_Investigation_Matrix.csv` retains the 79 failed Phase 2.2 check rows and does not change any threshold. The 76 LV rows are classified by scenario, architecture/controller and measurement point, but their trace attribution is marked group-level only / individual waveform attribution pending for most cases. This matrix is a triage register, not proof that all 76 root causes are resolved.

| Scenario | Failed LV-screen rows |
|---|---:|
| VoltageSag | 7 |
| ThreePhaseFault | 18 |
| LineToLineFault | 18 |
| ThreePhaseFault_24ms | 18 |
| IslandReclose | 9 |
| CurrentSaturation | 6 |
| **Total** | **76** |

The three other failures belong to `IslandReclose / D_Coordinated / EnhancedGFM / Recomputed`: BESS RMS hard trip 1.60039476 pu vs 1.35 pu; UPS DC-link minimum 0 V vs 560 V; and critical unserved energy 34.2882141 kWh vs 0.001 kWh.

### 5.2 Measurement points and requirements

The project’s original **campus LV bus** screen remains V <0.70 pu for no more than 20 ms. It is separate from PCC voltage and UPS output/IT equipment terminals.

The [NERC Data Center Load Modeling Technical Reference](https://www.nerc.com/globalassets/who-we-are/standing-committees/rstc/data_center_load_modeling_technical_reference_r3_clean.pdf), final 30 July 2026, describes an ITIC ride-through curve for IT equipment input on printed page 6 and offers a possible UPS transfer assumption where facility protection settings are unknown on printed page 59. This is modeling guidance about equipment/input behavior; neither turns this project’s campus LV screen into a universal campus-voltage requirement. Facility-specific UPS settings and measurement-point transformation must be confirmed. See `07_Validation/Phase23_Separately_Versioned_Requirements_Matrix.csv`.

### 5.3 Corrective measures and feasibility

The one focused island candidate used noncritical auxiliary load shedding at utility-tie opening and the existing immediate GFM transfer behavior. It did not raise BESS/UPS ratings or relax current, voltage, or synchronism limits. This demonstrates that the particular MATLAB transition collapse is sensitive to transition loading and sequencing, not that every retained sag/fault case can be corrected by load shedding. No broad sizing sweep, case-by-case feasibility envelope, or campus-integrated PLECS test was completed. Physical correctability of the remaining 76 cases is unresolved.

## 6. Priority 4 — Island transfer and reclosure

### 6.1 Retained baseline failure

The original checkpoint remains unchanged. On opening the utility tie at 1.000 s, BESS measured current reached 1.600395 pu at 1.021 s against a 1.35 pu hard-trip threshold, despite a 1.10 pu reference ceiling. The modeled PCC/LV state then became nonphysical/nonfinite; the UPS DC link fell to zero and modeled critical ENS reached 34.288214 kWh. At the 2.600 s close request, the original checkpoint angle error was 45°, so reclosure was correctly inhibited. This is a controller/network transition instability with consequent supply collapse, not simply evidence of insufficient steady-state converter rating.

### 6.2 Focused MATLAB correction candidate

The tested candidate retains the 50 MW / 60 MVA BESS, 1.10 pu reference and 1.35 pu trip settings, UPS rating/DC limit, and synchronism thresholds. It uses inherited immediate GFM compensation transfer and sheds modeled noncritical auxiliary load at island entry. This specific MATLAB averaged case produces:

| Metric | Retained baseline | Candidate |
|---|---:|---:|
| Peak measured BESS current | 1.600395 pu at 1.021 s | 0.831105 pu |
| Campus LV minimum | Numerical collapse toward zero | 0.33793 pu transient minimum |
| LV below 0.70 pu duration | 101.5 ms | 1.0 ms |
| UPS DC-link minimum | 0 V | 750 V (project minimum: 560 V) |
| Modeled critical ENS | 34.288214 kWh | 2.47×10⁻¹⁹ kWh (numerically zero) |
| finite PCC/LV/current trace | No | Yes |

At t=2.600 s the close request had −8.495835° angle error, outside the ±6° project permissive; no close occurred. After the configured 80 ms qualified dwell and once voltage/frequency/angle/fault permissives were satisfied, the model closed at 2.84375 s with −4.723664° angle error, 0.039044 Hz frequency difference, and 0.015296 pu voltage difference. The separate active-fault request at 2.600 s was inhibited; no breaker closure occurred while `Fault_On=1`.

The corrected check generator now applies a lower-bound comparison to the 560 V minimum. An earlier generated table incorrectly used 600 V and compared every row as value≤limit. That preliminary table is superseded by the regenerated CSV in `06_Results/Phase23_Corrected_Island_Reclosure/`. The underlying simulation trace did not change; the criterion logic and exported evidence were corrected and rerun.

All nine *focused candidate* checks pass. That does not clear the three original failed rows or establish general reclosure performance. Rejected smoothing/PI variants and nonfinite traces remain in `06_Results/Phase23_Island_Transition_Variants/` rather than being hidden.

## 7. Evidence class and limits

| Evidence class | Available result | Limit |
|---|---|---|
| Analytical/source audit | Per-unit bases, RMS convention, controller equations and threshold-event timing reviewed | Does not establish equipment performance |
| MATLAB averaged campus | Phase 2.2 campaign; Phase 2.3 matched cases; one focused corrected island case; faulted-reclose inhibition | Reduced-order, modeled assumptions; one corrected island case only |
| Simulink | Selected matched balanced-sag, line-to-line and weak-grid comparisons | Weak-grid max-error gate fails; no corrected island confirmation |
| PLECS | Existing averaged and switching UPS module simulations | No electrically integrated campus model |
| Hardware | None | No hardware commissioning, test bench or measured data |
| Grid code | None | No claim of European/utility grid-code compliance |

## 8. Reproduction and evidence paths

- Corrected island runner: `03_MATLAB/phase23_finalize_island_reclosure.m`
- Island candidate: `03_MATLAB/phase23_run_integrated_case.m`
- Shared comparison parameters: `03_MATLAB/phase23_shared_parameters.m`
- Failure register: `07_Validation/Phase23_Failure_Investigation_Matrix.csv`
- Requirements: `07_Validation/Phase23_Separately_Versioned_Requirements_Matrix.csv`
- Waveforms, checks and plot: `06_Results/Phase23_Corrected_Island_Reclosure/`
- Model reconciliation evidence: `07_Validation/Model_Reconciliation/`
- Preserved Phase 2.2 README snapshot: `README_Phase2_2_Baseline.md`

In MATLAB R2024b, from the Phase 2.3 folder, run `run('03_MATLAB/phase23_finalize_island_reclosure.m')`. This executes only the focused MATLAB island/reclose run; it does not execute the 190-case campaign, all cross-platform comparisons, or a campus PLECS simulation.

## 9. Remaining work before Phase 4

1. Resolve the weak-grid 250 µs event-time divergence without modifying thresholds; rerun full aligned traces against the predeclared criteria.
2. Implement and validate an actual coupled campus PLECS model while retaining the existing switching UPS module model.
3. Trace all 76 LV failure rows individually, separating PCC, campus LV, UPS input and critical UPS output; document physical/control feasibility and required ratings where relevant.
4. Confirm the corrected island candidate in Simulink and PLECS where the topology supports it; test safe and faulted reclose transitions with breaker/protection state verification.
5. Only after the matched-model gate passes, run the agreed broad regression and refresh the full report/package.

### Recommendation

**NO-GO for Phase 4.** The remaining open gates are material and current evidence does not justify calling the campus design validated.

