# Phase 3.2 Integrated Campus PLECS Development

**Owner:** Isaac Oguns  
**Status:** development design; simulation evidence not yet established  
**Parent baseline:** Phase 3.2 PLECS campus v0.2, preserved unchanged

This version is a separate development line for an electrically coupled, three-phase campus-equivalent PLECS Blockset model. It is not a replacement for the one-branch v0.2 smoke test, the standalone 250 kVA UPS bench, or the Phase 3.1 validated results.

The design uses a 1/16 power-scaled equivalent of the 50 MW campus and its 16-module BESS/UPS architecture. Voltage bases and per-unit impedance are preserved. The UPS DC-link and output-filter values are explicitly derived from the separate 250 kVA bench by power scaling; this is a study assumption, not a vendor specification. The 250 kVA switching bench remains a separate converter-level model.

![Phase 3.2 integrated-campus design boundary](figures/phase32_integrated_campus_design.svg)

The parameter derivation and fault-impedance initialization are in [Design Basis and Parameter Reconciliation](docs/Design_Basis_and_Parameter_Reconciliation.md), [Parameter Reconciliation CSV](data/Parameter_Reconciliation.csv), and [Fault Impedance Initial Guesses CSV](data/Fault_Impedance_Initial_Guesses.csv).

## Planned electrical boundary

20 kV utility source and Thevenin impedance → campus PCC and finite-impedance fault branch → 20 kV/0.4 kV service transformer → 0.4 kV campus LV bus → noncritical load and online UPS rectifier. The UPS DC link and battery supply a separate inverter output bus and critical load. A 660 V/20 kV averaged BESS converter, battery, DC link, and transformer connect to the campus PCC.

The rectifier current is an electrical load on the campus LV bus. Its current therefore changes with the simulated bus voltage and controller limits. The critical load is connected to the UPS inverter output; no prescribed critical-load voltage waveform is used.

## Evidence boundary

The required result is not established by writing a model file. The PLECS Blockset model must open, compile, execute, export measured electrical signals, and pass the predeclared power, current, battery, voltage, and energy checks before it can support campus-performance claims. Fault-on LV voltage and critical-load continuity are separate measurements.

## Planned run instructions

MATLAB R2024b and PLECS Blockset 5.0.10 are required for model execution. The final instructions will name the exact model and runner after those assets have been built and executed. The existing MATLAB/Simulink plant and the separate PLECS switching UPS bench remain available for independent comparisons.

## Current release state

No integrated campus PLECS simulation, time-step convergence result, or MATLAB/Simulink waveform agreement is claimed in this development directory yet. Original Phase 3.2 v0.2 failures and limitations remain in their preserved files.
