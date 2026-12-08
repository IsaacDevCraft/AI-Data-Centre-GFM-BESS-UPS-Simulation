# Phase 3.2 prototype validation report

**Release:** Phase 3.2 PLECS Campus v0.1 (development prototype)  
**Environment:** MATLAB R2024b, Simulink, PLECS Blockset 5.0.10  
**Assessment:** limited smoke-test evidence; not an integrated campus model  
**Previous releases:** Phase 3 v0.4.1 and Phase 3.1 v0.1 are preserved separately.

## 1. Executive finding

The corrected embedded PLECS schematic and its short Simulink wrapper were exercised. The PLECS native Scope displayed a qualitative 50 Hz resistive branch-current waveform. On the final wrapper run, Simulink metadata reported ReachedStopTime at 0.06 s, an empty ErrorDiagnostic array and an empty WarningDiagnostics array. A prior wiring mistake was found and corrected: a Scope signal connection had been attached to an electrical node instead of the ammeter measurement port.

This evidence establishes only that the current one-branch circuit can execute and that its measurement signal reaches a PLECS Scope. It does **not** establish a working campus network, a balanced three-phase load, GFM/BESS operation, UPS continuity, fault ride-through, 20 ms campus-voltage compliance, or energy-management capability. The original, wider Phase 3 findings and retained failures remain as recorded in their own releases; this prototype does not resolve them.

## 2. Implemented topology and parameter audit

| Item | Present implementation | Provenance / classification |
|---|---|---|
| Source | PLECS three-phase AC source; 50 Hz; phase-peak setting 326.5986 V; neutral shown | Engineering smoke-test setpoint, chosen to correspond to 400 V L-L RMS ideal source; not a cited campus design |
| Load | One resistor from a single phase through ammeter to neutral; 0.16 Ω | Deliberately simple wiring/solver test; assumed and physically unsuitable as a campus load |
| Measurement | Ammeter measurement output wired to PLECS System Scope | Native PLECS schematic observation |
| Wrapper | One PLECS Circuit block in Simulink; variable-step ode23tb; 0.06 s test duration | Model setting/run observed; no top-level PLECS signal output ports are configured |
| Transformer, grid impedance, BESS, UPS, loads, breakers | Absent | Not implemented; no values inferred |

The value 326.5986 V is sqrt(2)*(400/sqrt(3)), corresponding to an ideal 400 V line-to-line RMS, 50 Hz source. This arithmetic explains the smoke-test setpoint; it is not evidence that a 400 V campus bus has been designed. The resistor is not selected from a data-centre rating or a research-paper load.

## 3. Analytical branch check

For an ideal resistive phase-to-neutral branch:

V_phase,rms = V_phase,peak/sqrt(2) = 230.9401 V,  
I_peak = V_phase,peak/R = 2041.24 A,  
I_rms = V_phase,rms/R = 1443.38 A,  
P = V_phase,rms I_rms = 333.33 kW, Q = 0.

These are analytical ideal-circuit values, not values extracted from a numerical PLECS data file. The visible waveform was qualitatively consistent with the very large calculated current. Such a branch is an intentionally harsh wiring test and is unsuitable to present as an engineered campus load. A measured numeric Scope export and numerical error calculation remain outstanding.

## 4. Executed tests and evidence status

| Check | Result | Evidence / limitation |
|---|---|---|
| Initial signal wiring | FAIL, retained | Scope branch was on an electrical node; PLECS diagnostic reported unconnected/overlapped terminal and ammeter was unused. |
| Corrected PLECS measurement wiring | PASS for smoke test | Ammeter measurement port connected to native PLECS System Scope; visible 50 Hz trace. Numeric waveform file not exported. |
| Simulink wrapper compile/run | PASS for smoke test | Rerun reached 0.06 s; ExecutionInfo ErrorDiagnostic and WarningDiagnostics are empty. 631 time points, 18 positive intervals below 1e-12 s (minimum 1.3878e-17 s), no nonpositive intervals; maximum interval 0.0001 s. The cause of the near-zero steps was not isolated. Only tout was logged, with no PLECS electrical signal. |
| Analytical RMS/peak consistency | PASS | Hand calculation recorded above and in data/analytical_smoke_test.csv; it is not a simulation result. |
| Balanced three-phase load/power | NOT TESTED | Only one phase branch exists. |
| Campus/BESS/UPS electrical coupling | NOT IMPLEMENTED | No integrated electrical topology to exercise. |
| Faults, reclosure, ride-through, continuity | NOT TESTED | Cannot be inferred from this smoke test. |
| Energy conservation and converter limits | NOT APPLICABLE / NOT TESTED | No storage, converter or DC link exists in this circuit. |
| MATLAB/Simulink vs standalone PLECS waveform agreement | NOT TESTED | Wrapper has no PLECS output ports and no numeric Scope trace export. |

The earlier wiring failure is intentionally documented and is not erased by the correction. A fresh wrapper checkpoint was saved under results/ on 2026-12-08. The MAT checkpoint contains the numeric tout vector and a sanitized manifest only. No quantitative pass rate is claimed beyond the two narrowly scoped smoke-test checks.

## 5. Signal export and next engineering gate

The current embedded schematic contains a native PLECS Scope, but it does not export its measurement signal to the top-level Simulink model. PLECS documents the Signal Outport component for this circuit-to-Simulink connection; its getting-started workflow then connects the PLECS Circuit output to a Simulink Scope ([component reference](https://docs.plexim.com/plecs/latest/components-by-category/signaloutput/), [tutorial](https://docs.plexim.com/plecs/latest/getting-started/)). This interface is not yet present in the delivered model, and therefore no Simulink Scope waveform or electrical-channel MAT trace is claimed.

## 6. Appropriate conclusion and next engineering gate

**No-go for describing this artifact as a campus solution or for claiming Phase 3 completion from this artifact alone.** It is a useful PLECS Blockset wiring/solver prototype. The next credible gate is to build a balanced three-phase feeder test with explicit voltage/current bases, source impedance, transformer, three-phase load and logged numeric signals. Before adding BESS/UPS controls, that network should pass steady-state RMS and power checks and timestep refinement. The broader campus model should then be integrated one validated subsystem at a time.

The exact missing elements are listed in the README. Do not copy any Phase 3.1 UPS-only result into a claim of campus-level mitigation: those are different model boundaries.

## 7. Reproducibility and traceability

- Runnable model: models/Phase32_Campus_PLECS_Prototype.slx.
- Re-run script: source/phase32_smoke_test.m.
- Parameters and provenance labels: data/parameters.csv.
- Evidence ledger: data/validation_ledger.csv.
- Archival prior UPS source snapshot remains in data/ for traceability, but is excluded from the Phase 3.2 ZIP and is not connected to this prototype.
- No separate .plecs file, raw PLECS waveform export, hardware data or site measurements are included.