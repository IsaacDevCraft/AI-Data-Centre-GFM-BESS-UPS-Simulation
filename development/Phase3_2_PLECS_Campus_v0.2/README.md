# Phase 3.2 — PLECS campus-network development prototype

**Status: development prototype; not a validated campus design.** This package preserves a runnable PLECS Blockset smoke-test model and its observed waveforms. It is a transparent starting point for the integrated campus network, not evidence that the campus, BESS, UPS or grid-forming controls have been implemented.

## What's included

- models/Phase32_Campus_PLECS_Prototype.slx — MATLAB R2024b model containing one embedded PLECS Circuit block.
- source/phase32_smoke_test.m — reruns the short Simulink/PLECS wrapper simulation and saves a MAT checkpoint plus run manifest.
- data/parameters.csv — exact smoke-test inputs with units, status and provenance.
- data/validation_ledger.csv — separates observations, analytical checks, failures and untested requirements.
- data/executed_smoke_test.csv — run metadata from the final MATLAB R2024b execution.
- docs/Phase32_Prototype_Validation_Report.md — executed evidence, circuit boundary, limitations and next engineering steps.
- figures/phase32_architecture.svg — an accurate diagram of the present prototype and the missing campus interfaces.
- docs/Project_Evidence_Status_Phases2to3.md — cross-phase evidence boundaries and the current engineering gate.

The legacy text snapshot in data/existing_ups_plecs_embedded_snapshot.txt is retained as an archival investigation artifact and is **not part of the runnable model or release ZIP**. It is not a substitute for an integrated UPS.

Supplemental files in this development appendix retain four short wrapper checkpoints and the `results/phase22_revalidation_20261208/` MATLAB replay (metrics, raw CSV, MAT, and saved figures) for a preserved Phase 2.2 reference case. These are not new PLECS campus results. `release_manifest.csv` identifies the curated core smoke-test file set; the repository-level SHA-256 inventory covers the full staged candidate.

## Current circuit

The embedded circuit has a 50 Hz three-phase source (V=326.5986 V phase-peak setting), one phase-to-neutral 0.16 Ω resistor, an ammeter and a native PLECS System Scope. The measured ammeter signal is connected to that Scope. The other phases do not have corresponding load branches. The source and resistor are a wiring and solver smoke test only.

An earlier wiring attempt connected the Scope signal branch to the electrical node. PLECS reported an unconnected/overlapped terminal and the ammeter was not used. That error was corrected by wiring the ammeter measurement output to the Scope signal input. The corrected schematic produced a 50 Hz current waveform. The Simulink wrapper was rerun for 0.06 s. Simulation metadata reported stop time reached, no error diagnostics and no warning diagnostics; only tout was logged. The 631-point time vector contains 18 positive intervals below 1e-12 s (minimum 1.39e-17 s), with no nonpositive increments. This unresolved time-grid artifact means the smoke test is not a timestep-convergence study.

## Reproduce

Requirements: MATLAB R2024b, Simulink and the installed PLECS Blockset compatible with the model. No Parallel Computing Toolbox is needed.

1. Open models/Phase32_Campus_PLECS_Prototype.slx in MATLAB.
2. Set MATLAB's current folder to this package root.
3. Run:

   addpath(fullfile(pwd,'source'))
   phase32_smoke_test

4. The script runs the model for 0.06 s and writes results/phase32_smoke_test_*.mat plus a text manifest with actual stop event, time-vector sampling, logged channels and diagnostic counts. It restores the model's original stop time afterward and does not save modifications to the model.
5. To inspect the circuit-level waveform, open the embedded PLECS Circuit and run its native Scope. The model currently exposes no PLECS output signals to Simulink, so no top-level Simulink Scope trace is claimed. PLECS documents its Signal Outport component as the interface for exporting circuit measurements to Simulink; adding that port and a top-level Scope remains a next-step item ([Signal Outport documentation](https://docs.plexim.com/plecs/latest/components-by-category/signaloutput/), [Getting Started example](https://docs.plexim.com/plecs/latest/getting-started/)).

The MAT checkpoint contains only the numeric Simulink time vector and sanitized run metadata (not the SimOutput object). The run logged no electrical PLECS channels. A numeric PLECS Scope export was not captured; do not treat a plotted trace as a CSV dataset.

## Analytical cross-check (not a measured simulation result)

For the single resistive branch, V_peak = 326.5986 V, V_RMS = V_peak/sqrt(2) = 230.9401 V, and R = 0.16 Ω. Thus I_peak = V_peak/R = 2041.24 A, I_RMS = V_RMS/R = 1443.38 A, and single-phase real power is approximately 333.33 kW; ideal reactive power is zero. These very high currents expose why the smoke-test resistor must not be interpreted as a credible campus load. They are analytical values, not logged PLECS measurements.

## Scope and engineering boundary

This package does not yet contain a balanced three-phase campus network, transformer, distribution feeders, BESS battery/DC link, GFM controller, UPS rectifier/inverter/storage, IT/cooling load partition, protection coordination, fault studies, published-data matching, validation campaigns, or campus voltage compliance results. It has no standalone .plecs file; the runnable schematic is embedded in the .slx model. Earlier Phase 3 and Phase 3.1 releases remain untouched in sibling directories.

No hardware, real-time, grid-code or industrial validation is claimed. Synthetic/assumed values are marked as such in the parameter register.
