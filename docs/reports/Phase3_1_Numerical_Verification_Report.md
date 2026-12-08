# Phase 3.1 — Numerical Verification and Extended Disturbance Validation

> **Post-release parameter-context correction (2026-12-08).** The executed Phase 3.1 UPS model uses 20 mF at a 750 V DC reference. The 60 mF value in the inherited register belongs to the separate Phase 2 BESS module, whose DC link is 1,250 V. The prior wording describing these as a direct same-module conflict was overbroad. Both are engineering assumptions; the UPS capacitor selection still lacks a vendor capacitor-bank specification. The saved Phase 3.1 results remain unchanged and apply to the executed 20 mF UPS model. See [the configuration reconciliation](../audit/DC_Link_Capacitance_Configuration_Reconciliation.md).


**Release:** Phase 3.1 v0.1 development validation  
**Software evidence:** MATLAB/Simulink R2024b and PLECS Blockset traces  
**Status:** Numerical and UPS-module checks completed; campus integration and 24 Phase 2 failures remain unresolved.

## 1. Executive conclusion

Phase 3.1 replaces the invalid 5 µs/2.5 µs comparison in the Phase 3 v0.4.1 baseline with a genuine refinement of the PLECS Discrete State-Space circuit update interval. The 10, 5 and 2.5 µs runs change the PLECS update interval while holding the 20 µs controller sample time, 16 kHz switching frequency, electrical values, fault timing and 2.5 µs Simulink fixed-step integration constant. The predeclared numerical screens pass: **53/53 comparison checks**.

The fresh Phase 3 five-case regression rerun passes **122/122 configured checks**. The extended UPS-module campaign contains 15 combinations (sag duration 15/20/24/50/100 ms; residual utility voltage 0.20/0.50/0.70 pu). Each case has a trace, MAT checkpoint and 24 per-case checks: **360/360 pass**. The independent analysis adds 150 module-level PASS results, 15 campus-level **NOT EVALUATED** results and 15 AC inverter current-saturation observability **NOT EVALUATED** results. The UPS critical-load output remains near nominal through the simulated module input sags, within the modeled battery current/power, SOC, DC-link and hard-trip bounds.

Those UPS results do **not** close any of the 24 retained Phase 2 campus failures: the model measures the UPS module output, not the campus LV bus, and no campus-to-UPS electrical integration has been validated. All 24 failures remain in their original CSV and are individually classified in [`Phase31_Phase2_Failure_Investigation_Matrix.csv`](../../data/validation/phase3_1/Phase31_Phase2_Failure_Investigation_Matrix.csv).

The reported 4.459% value was a time-domain broadband residual-RMS proxy, not a standards-based FFT THD measurement. A one-cycle 50 Hz FFT of the switching trace over 100–120 ms gives 2nd–50th harmonic THD of 2.871%, 2.943% and 2.824% for phases A/B/C. This is below the project's 5% design target for this one synthetic module case; it is not evidence of IEC compliance or a power-quality qualification test.

The 67.534 J switching DC-link energy residual reproduces. It is 0.135016% of the integrated absolute DC-port energy and 0.275241% of absolute grid-plus-battery terminal input energy. The averaged 10/5/2.5 µs runs give 5.093–5.099 J and 0.02051–0.02054% whole-system input-normalized residual. Converter losses are inferred from terminal-energy differences, not device-level loss measurements. The executed Phase 3.1 UPS C-script uses **20 mF at 750 V**. The **60 mF at 1,250 V** value belongs to the separate Phase 2 BESS module. These are different converter configurations, not a direct same-module conflict. The UPS capacitance remains an engineering assumption pending vendor capacitor-bank evidence; no value was substituted in the saved runs.

**Phase 4 recommendation: CONDITIONAL GO for requirements and interface design only.** Do not treat Phase 3.1 as approval for site deployment or as resolution of campus ride-through. Before system-level Phase 4 implementation, reconcile the DC-link capacitor basis, integrate and test the UPS at the campus LV boundary, preserve all original fault criteria, and resolve or explicitly carry the 24 campus failures.

## 2. Version preservation and evidence boundary

The Phase 3 v0.4.1 release, ZIP, model files, source, failed attempts, raw traces, reports and checkpoints are retained. Phase 3.1 is a separate working/release directory. Phase 3.1 did not change converter nameplate ratings, battery limits, project acceptance thresholds, load-profile values, the 20 ms screen or fault durations. The native PLECS and Simulink model diagrams are unchanged; the development changes are MATLAB analysis/runners, in-memory sag-parameter patching during execution, reproducibility outputs and documentation.

Three evidence classes are distinguished:

1. **Executed PLECS/Simulink results:** saved per-case traces, MAT checkpoints and check CSVs.
2. **Trace-derived analysis:** RMS, FFT, energy ledger and convergence comparisons recomputed in MATLAB from saved traces.
3. **Unverified engineering interpretation:** cause classification and proposed actions for retained Phase 2 failures. These are not new campus simulations.

No laboratory, hardware, grid-operator or data-centre-site test was performed. Load profiles are deterministic synthetic model inputs, not measured AI workload data.

## 3. Model and simulation configuration

### 3.1 Validated UPS-module model

The refined runs use the native model variant `float_neutral_lc22uF_rd0p5_currentlimit125pu`, with an averaged unity-power-factor rectifier, DC link, battery DC/DC equivalent, three-phase inverter, LC output filter, synthetic 200-to-247.5 kW critical-load profile, breaker logic and module protection. The switching comparison includes six inverter switches; the upstream rectifier and battery converter remain averaged. This is a **250 kVA module bench**, not a whole-campus switching model.

| Quantity | Value held for Phase 3.1 runs | Evidence / qualification |
|---|---:|---|
| Grid frequency | 50 Hz | Native embedded C-script |
| Inverter switching frequency | 16 kHz | Native embedded C-script |
| PLECS circuit update refinement | 10, 5, 2.5 µs | Actual `CircuitSampleTime_us` in saved traces |
| Supervisory/controller sample | 20 µs | Campaign configuration; fixed in all refinement cases |
| Simulink integrator | Fixed-step ode4, 2.5 µs | Run configuration; fixed in refinement |
| Module apparent-power rating | 250 kVA | C-script assumption `P_RATED=250e3` |
| Critical load | 200 kW, step to 247.5 kW at 80 ms | Synthetic C-script demand; not site telemetry |
| Battery current limits | +450 A discharge, −60 A charge | Assumed controller bounds |
| Battery power limits | 300 kW discharge, 25 kW charge | Assumed controller bounds |
| DC-link operating band | 560–880 V | Project protection band; modeled operating range |
| Output phase protection threshold | 790.981 A peak | 1.55 × rated phase-current peak, using 250 kVA/400 V |
| Native C-script DC-link capacitance | 0.020 F | `Embedded_CScript_snapshot.txt`, `C_DC=0.020` |
| Separate Phase 2 BESS value | 0.060 F at 1,250 V | `European_Parameter_Register.csv`; not the Phase 3.1 UPS model |

For the executed Phase 3.1 UPS model, 20 mF at 750 V corresponds to 5.625 kJ nominal stored energy. The separate Phase 2 BESS module has 60 mF at 1,250 V, corresponding to 46.875 kJ. The earlier comparison of both values at 750 V (16.875 kJ for a hypothetical 60 mF UPS link) is a hypothetical calculation, not a simulated Phase 3.1 case. See the [configuration reconciliation](../audit/DC_Link_Capacitance_Configuration_Reconciliation.md).

### 3.2 Fault setup

Each extended sag starts at 40 ms. The residual utility voltage is 0.20, 0.50 or 0.70 pu, and the fault ends after 15, 20, 24, 50 or 100 ms. The load steps from 200 to 247.5 kW at 80 ms. Simulation stop time is selected to retain at least 40 ms after the longest sag. The PLECS circuit update is 10 µs and the supervisory sample is 20 µs. The output RMS is a trailing one-cycle, 50 Hz phase-equivalent line-to-line RMS derived from the three output phase channels; the output is balanced in this module test. It is not a direct campus-bus line-to-line measurement.

## 4. Numerical convergence

### 4.1 Why the old results were identical

In v0.4.1 the 5 µs and 2.5 µs values changed a Simulink-side setting but the PLECS Discrete State-Space electrical model still updated at 10 µs. Both traces therefore contained 12,001 samples at 10 µs spacing and were byte-identical. That was not numerical refinement. Phase 3.1 instead changes the PLECS circuit update itself and verifies the saved trace spacing and sample counts: 12,001, 24,001 and 48,001 points over 120 ms for 10, 5 and 2.5 µs.

### 4.2 Predeclared criteria and results

Criteria were set before the comparison in [`Phase31_Convergence_Criteria.csv`](../../data/validation/phase3_1/Phase31_Convergence_Criteria.csv). Adjacent-step limits are 0.5% for fundamental and total voltage RMS, DC-link extrema, active power and integrated energy; 1.0% for battery peak/RMS current; 0.1 percentage point for the time-domain voltage residual metric; and 0.05 percentage point adjacent change / 0.20% absolute for normalized DC-link KCL residual. These are project numerical screens, not physical standards.

| Comparison | Key outcome | Result |
|---|---|---|
| 10 → 5 µs | 25 metric comparisons; fundamental voltage, current, power, DC-link and integrated energy | 25/25 pass |
| 5 → 2.5 µs | Same criteria and physical configuration | 25/25 pass |
| Energy-residual screens | Absolute and adjacent normalized residual checks | 3/3 pass |
| **Total** | **53 configured comparisons** | **53 pass, 0 fail** |

The critical-load post-fault fundamental phase RMS changes from 230.939750 V at 10 µs to 230.939662 V at 5 µs and 230.939640 V at 2.5 µs. Maximum output phase-current peak is 513.988 A for all three within the reported precision. The DC-link extrema remain approximately 748.838–757.531 V. Normalized DC-link KCL energy residuals are 0.0100538%, 0.0100612% and 0.0100649%; all are below the 0.20% absolute screen. Detailed values are in [`Phase31_Convergence_Metrics.csv`](../../data/validation/phase3_1/Phase31_Convergence_Metrics.csv) and [`Phase31_Convergence_Comparison.csv`](../../data/validation/phase3_1/Phase31_Convergence_Comparison.csv).

The result establishes stability for these recorded model outputs under this specific short 120 ms test and discrete-state implementation. It does not establish convergence for continuous-state PLECS models, long-duration campus dynamics, all switching events, unbalanced faults or other topologies.

![Convergence comparison](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

## 5. Extended UPS disturbance campaign

### 5.1 Execution and result counts

The 15-case grid was executed with the validated model folder and saved as raw CSV traces and MAT checkpoints. Each case passed its 24 native runner checks. The manifest [`Phase31_Extended_Campaign_Status.csv`](../../data/validation/phase3_1/Phase31_Extended_Campaign_Status.csv) was rebuilt from the 15 per-case check files because the legacy aggregate status file records only the last case. The legacy file remains preserved. The analysis-level results are:

| Measure | Result |
|---|---:|
| Completed sag scenarios | 15/15 |
| Native runner checks | 360/360 pass |
| Additional UPS-module analysis checks | 150 pass, 0 fail, 30 not evaluated |
| Campus LV criterion rows | 15 not evaluated |
| Continuous inverter current-saturation state rows | 15 not evaluated: no continuous AC current clamp or saturation flag is modeled/logged |
| Phase 2 campus failures resolved by this module-only study | 0 verified |

### 5.2 Measured module performance

| Metric across the 15 runs | Observed range | Assumed/model limit |
|---|---:|---:|
| Critical output minimum rolling one-cycle (V_{LL}) | 0.998253–0.999999 pu (about 399.30–400.00 V) | 0.70 pu undervoltage threshold |
| Critical output below 0.70 pu during sag | 0 ms in all cases | <20 ms screen |
| Post-sag recovery to ±5% with one-cycle dwell | 0 ms reported; already in tolerance at the first post-sag sample | ±5% project control band |
| Battery discharge current peak | 373.727–373.759 A | 450 A |
| Battery charge current peak | 35.678 A | 60 A |
| Battery discharge power peak | 258.608–258.612 kW | 300 kW |
| Battery charge power peak | 25.000 kW | 25 kW |
| Battery discharge energy over each run | 0.005072–0.009461 kWh | Run duration depends on sag length |
| Battery charge energy | 0.000271 kWh | Run duration 120–180 ms |
| Minimum SOC | 0.799838 (79.9838%) | 0.20–0.90 |
| Output phase-current peak | 513.988 A | 790.981 A phase peak protection threshold |
| Continuous AC inverter current-saturation status | Not evaluated | Model has an instantaneous hard trip, not a continuous phase-current clamp/status output |
| DC-link voltage | 748.838–757.531 V | 560–880 V |
| Protection trips | 0 in all cases | No trip in these cases |

The 25 kW charge-power guard is active during charging portions. Battery discharge and output regulation continue through the 100 ms module-input sag, but the result is limited to the tested module, event duration, initial 80% SOC, synthetic 200-to-247.5 kW load and parameter set. The measured phase-current peak is below the hard trip threshold and no trip occurs; the model has no continuous AC inverter-current saturation state or current clamp, so the campaign cannot verify a continuous current-limiter behavior. The module output is isolated by its double-conversion architecture; this result cannot be transferred directly to campus LV voltage.

![Extended UPS sag metrics](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

![Extended sag time histories](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

### 5.3 Campus voltage and the retained 20 ms requirement

The 0.70 pu/20 ms criterion is the project’s LV-bus acceptance benchmark. It is not asserted as a European grid code. Phase 2’s LV measurements remain distinct from PCC measurements. The Phase 3.1 UPS traces have no campus LV node, transformer or campus BESS interaction, so the campus screen is marked **NOT EVALUATED**, never PASS. The UPS module may be a credible architecture for critical-load continuity, but its effect on any of the 24 Phase 2 failures is **unverified** until connected to and simulated with the campus model.

## 6. Power quality and energy balance

### 6.1 FFT methodology and 4.459% correction

The earlier 4.459% value was calculated from the difference between total time-domain RMS and a synchronous fundamental RMS. That is a broadband residual-RMS distortion proxy, not harmonic FFT THD. It is retained as a historical reported result but is no longer labeled FFT THD.

The corrected FFT uses the switching trace `SW_Sag_SOC80_trace.csv`, sampled at 2.5 µs ((F_s\approx400\) kHz). The analysis interval is 100.000–120.000 ms, one nominal 50 Hz cycle after the 80 ms synthetic load step; (N=8000), frequency spacing 50 Hz. The record is coherently sampled, its DC mean is removed, a rectangular window is used, and the phase-voltage RMS harmonics 2 through 50 are combined by

\[
\mathrm{THD}_{2:50}=100\,\frac{\sqrt{\sum_{h=2}^{50} V_{h,\mathrm{rms}}^2}}{V_{1,\mathrm{rms}}}.
\]

| Phase | Fundamental RMS | Total RMS | FFT THD, harmonics 2–50 | Broadband residual-RMS proxy |
|---|---:|---:|---:|---:|
| A | 230.812 V | 231.021 V | 2.871% | 4.260% |
| B | 230.906 V | 231.120 V | 2.943% | 4.304% |
| C | 230.911 V | 231.105 V | 2.824% | 4.097% |

Exact phase values, sample metadata and proxy values are in [`Phase31_FFT_THD_Results.csv`](../../data/validation/phase3_1/Phase31_FFT_THD_Results.csv). The 5% value is a project design target only. The FFT uses one synthetic switching-model window with the upstream rectifier/battery DC/DC averaged; it is not an IEC measurement, a compliance test, or a full-grid harmonic study.

![Switching FFT power quality](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

### 6.2 Energy accounting

For a DC link with capacitance (C_{dc}),

\[
\Delta E_{dc}=\tfrac12 C_{dc}\left(V_{dc,f}^2-V_{dc,i}^2\right),\qquad
E_{dc,res}=\int_0^T V_{dc}(I_{rect}+I_{bat}-I_{inv})\,dt-\Delta E_{dc}.
\]

Battery terminal exchange uses (E_{bat,term}=\int V_{bat,term}I_{bat}\,dt), where positive current is discharge. The whole-system ledger includes measured grid AC, battery terminal, rectifier DC, battery DC, inverter DC and load AC energies; the DC-link capacitor change; estimated output LC energy change; and modeled 5 mΩ-per-phase filter copper loss. Rectifier, battery DC/DC and inverter/unmetered-filter losses are the residual differences across their measured ports, not directly measured switch/conduction losses.

The switching replay gives 67.534462 J DC-link KCL residual; 50,019.578 J integrated absolute DC-port transfer makes the ratio 0.135016%. The whole-system residual is also 67.534462 J after the port ledger closes algebraically, which is 0.275241% of 24,536.525 J absolute external input. The denominator must be stated: the two normalized percentages answer different questions.

The averaged refinement ledger reports residuals of 5.09348, 5.09711 and 5.09892 J for 10, 5 and 2.5 µs. Their whole-system residuals are 0.020514%, 0.020529% and 0.020537% of absolute grid-plus-battery input. A previous 67.53 J residual was therefore not silently “fixed”; it was reproduced for the switching trace and correctly normalized, while the separate averaged-model residual is reported separately.

## 7. Phase 2 retained failures and UPS mitigation

The original 24 rows in `14_Results/Phase2_Failed_Checks.csv` remain unchanged. The new 24-row investigation matrix preserves the original evidence and adds classification, measurement boundary, root cause, controller/physical limits, UPS evidence and proposed corrective action.

| Failure family | Rows | Retained observation | Phase 3 UPS conclusion |
|---|---:|---|---|
| 130 ms external sag, GFL/Droop/VSM | 3 | LV below 0.70 pu for 130/104.75/104.50 ms; PCC/LV minima 0.610/0.604 pu | Module output held during its own sag tests; campus mitigation unverified |
| 100 ms three-phase fault, both load sets × 3 controls | 6 | LV under-threshold for the full fault; recomputed minima LV/PCC 0.6189/0.6253 pu, published 0.6082/0.6179 pu | No campus/UPS integrated run |
| 100 ms line-to-line fault, both load sets × 3 controls | 6 | LV/PCC minima 0.5061/0.5114 pu recomputed and 0.5046/0.5126 pu published | No campus/UPS integrated run |
| Published Eq.19 island reclose, Droop/VSM | 2 | Island LV about 0.76–0.77 pu, below 0.90 pu synchronizer voltage permissive; close inhibited | UPS cannot restore the campus bus or authorize unsafe reclose |
| Weak-grid GFL current saturation | 1 | SCR 2, 0.48 pu sag, 94% load, 44 MW dispatch; 162.5 ms LV under-voltage | Local module output does not demonstrate campus BESS ride-through |
| 24 ms three-phase fault, two load sets × 3 controls | 6 | Fault-on undervoltage is exactly 24 ms, 4 ms beyond the unchanged 20 ms screen | No shortening of criterion or test; UPS mitigation at campus level unverified |
| **Total retained** | **24** | **0 rows reclassified as passed** | **0 campus mitigations verified** |

For the reclose rows, an inhibit is the safe outcome when the voltage permissive is false. The proper corrective path is load reconciliation/shedding, island voltage/frequency restoration and then synchronism checking; bypassing the 0.90 pu permissive would not be a valid fix.

## 8. Regression, failed experiments and limitations

### Successful campaigns

- Fresh original five-case module campaign: 122/122 configured checks passed; raw files are under `08_Phase3_Results/Phase3_PLECS_UPS_Development/phase31_regression_base_rerun`.
- Numerical refinement: 53/53 comparison screens passed.
- Extended sag: 15/15 cases; 360/360 native per-case checks passed; 150 analysis checks passed; 15 campus measurements not evaluated.
- Switching FFT and energy ledger were recomputed from saved switching trace in MATLAB R2024b.

### Failed or incomplete attempts kept on record

- The Phase 3 v0.4.1 5 µs/2.5 µs identical-trace attempt remains preserved as a failed numerical-refinement method.
- Two exploratory Phase 3.1 control-check runs return `REVIEW` with 17/24 checks passing and 7/24 flagged in each run. Preserved flags include a missing precharge/readiness event and comparisons that report absolute voltage/power magnitudes against deviation/tolerance limits (for example 230.94 V against an 11.55 V deviation limit, and 200 kW against a 10 kW tolerance). These runs are not treated as physical failures or accepted validation results; their setup and metric mismatch require correction before reuse. The runs remain under `phase31_control_check` and `phase31_control_check_restore`.
- The first extended-sag campaign path contains a single exploratory run. It is retained separately from the completed, correct-model 15-case campaign.
- The 24 Phase 2 campus failures remain unresolved; the extended UPS module study has no campus LV measurement.
- The UPS model logs phase current and a hard trip threshold but no continuous AC inverter current clamp/saturation status. The measured phase peak remains below the trip threshold; current saturation behavior is not established.
- No integrated campus UPS study, multi-hour autonomy test, electrothermal semiconductor model, measured data-centre load, utility-code assessment or hardware protection test was conducted.
- The UPS capacitor selection remains an engineering assumption without vendor capacitor-bank evidence; the Phase 2 BESS value belongs to a different configuration.

## 9. Reproduction instructions

Use MATLAB R2024b with Simulink and a working PLECS Blockset license. Parallel Computing Toolbox is not needed. Keep Phase 3 v0.4.1 untouched. Open the Phase 3.1 root, add `06_Phase3_MATLAB` to the MATLAB path, and run in order:

1. `phase31_run_convergence.m` — executes 10/5/2.5 µs comparisons.
2. `phase31_compare_convergence.m` — computes comparison table and figures.
3. `phase31_run_extended_sag_matrix.m` — resumes or executes 15 cases using per-case checkpoints.
4. `phase31_analyze_extended_sag_matrix.m` — creates module metrics, checks, figures and MAT analysis.
5. `phase31_summarize_extended_sag_campaign.m` — verifies and consolidates all 15 case artifacts.
6. `phase31_fft_power_quality.m`, `phase31_switching_energy_ledger.m`, and `phase31_build_phase2_failure_matrix.m` — reproduce trace analysis and matrix.

Scripts write to the versioned Phase 3.1 results/validation paths. Before intentionally overwriting a Phase 3.1 development campaign, make a copy of the full development folder. `phase31_run_extended_sag_matrix.m` uses checkpoints, but rerun time still depends on PLECS/Simulink performance and license availability.

## 10. Decision for Phase 4

**CONDITIONAL GO — scope limited to requirements, architecture and interface definition.** Numerical stability and module-level ride-through are adequate to continue engineering planning. Full Phase 4 implementation or any public claim of campus resilience should wait until (a) a vendor-supported UPS capacitor-bank sizing basis is established, (b) an electrically integrated campus LV + UPS simulation logs PCC, campus LV and UPS critical-bus voltage simultaneously, (c) the 24 original campus failures are treated using unchanged criteria, and (d) an autonomy/critical-load duration envelope is declared. No Phase 4 work is started by this report.

## Appendix A — Reproducible evidence files

- `17_Phase3_1_Validation/Phase31_Convergence_Criteria.csv`
- `17_Phase3_1_Validation/Phase31_Convergence_Comparison.csv`
- `17_Phase3_1_Validation/Phase31_Convergence_Metrics.csv`
- `17_Phase3_1_Validation/Phase31_Energy_Ledger.csv`
- `17_Phase3_1_Validation/Phase31_Switching_Energy_Ledger.csv`
- `17_Phase3_1_Validation/Phase31_Extended_Disturbance_Metrics.csv`
- `17_Phase3_1_Validation/Phase31_Extended_Disturbance_Checks.csv`
- `17_Phase3_1_Validation/Phase31_Extended_Campaign_Status.csv`
- `17_Phase3_1_Validation/Phase31_Extended_Campaign_Summary.csv`
- `17_Phase3_1_Validation/Phase31_FFT_THD_Results.csv`
- `17_Phase3_1_Validation/Phase31_Phase2_Failure_Investigation_Matrix.csv`
- `17_Phase3_1_Validation/Phase31_Parameter_Source_Audit.csv`

See the preserved [`Phase3 v0.4.1 technical report`](Phase3_Technical_Report_v0.4.1.md), [`Phase2 v0.3.1 failure correction report`](Phase2_Campus_Failure_Correction_v0.3.1.md) and [`LC filter solver investigation`](Phase3_LC_Filter_Solver_Investigation.md) for prior design context and source references.

