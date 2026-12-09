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

No integrated campus-with-UPS PLECS simulation, time-step convergence result, or MATLAB/Simulink waveform agreement is claimed in this development directory. Revisions r6–r10 fail before time stepping at the PLECS Blockset StartFcn check with “Unconnected terminals overlapped by other elements.” The exact offending terminal remains unidentified, so those models provide no campus electrical-performance evidence. The grouped result-signal routing change in r10 did not clear the error. A separate r11 diagnostic with the UPS omitted did execute (126,003 samples, 37 channels); it only shows the BESS/service-transformer/LV subset can start and time-step, and does not validate UPS operation or campus critical-load continuity. See the [r6–r10 failure review and r11 isolation result](results/integrated_campus_v0_4/r6_r10_failure_review.md) and each revision's execution log and failure files.

Original Phase 3.2 v0.2 failures and limitations remain in their preserved files. r10 is a diagnostic development model and is not a validated release. Later r12/r13 static review found a UPS source-node mapping defect; r14 corrected that path but its separate-source diagnostic failed the PLECS StartFcn overlap check. r15 places the UPS rectifier input on the campus LV bus, but both Normal and source-sag attempts also failed at StartFcn before time stepping. No r14/r15 raw traces exist, and the exact overlap cause remains unresolved. See the [failure review](results/integrated_campus_v0_4/r6_r10_failure_review.md) and [r12–r15 static audit](results/integrated_campus_v0_4/r13_layout/Geometry_Audit_r12_r15.md).
