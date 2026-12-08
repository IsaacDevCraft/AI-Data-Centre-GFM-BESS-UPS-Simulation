# DC-Link Capacitance Configuration Reconciliation

**Author:** Isaac Oguns  
**Date:** 8 December 2026  
**Purpose:** Publication-candidate correction to the Phase 3.1 parameter audit wording  
**Simulation data:** unchanged

## Finding

The Phase 3.1 report described the executed UPS-model value of 20 mF and the 60 mF value in the inherited parameter register as a direct, unresolved capacitance conflict. Source inspection shows that these values belong to two different converter configurations. The 60 mF register entry is associated with the Phase 2 grid-forming BESS module; the Phase 3.1 PLECS UPS bench is a separate 250 kVA converter with a 750 V DC reference and an executed 20 mF capacitor.

The two values must not be silently merged, substituted, or compared as if they were parameters of one machine. The Phase 3.1 run data use 20 mF. The Phase 2 module data use 60 mF. Both are engineering assumptions rather than vendor-confirmed component selections.

## Source audit

| Configuration | Primary source in package | Model value | Context and classification |
|---|---|---:|---|
| Phase 2 GFM BESS module | `src/03_MATLAB/phase2_parameters.m`, `Vdc_V` and `CdcModule_F`; `src/04_PLECS_Models/build_native_schematic.py`, DC-link capacitor component | 1,250 V; 0.060 F | 3.75 MVA / 660 V module configuration. The parameter register labels capacitance a transient-energy sizing assumption; it is not a vendor part specification. |
| Phase 3.1 online UPS module | `src/04_PLECS_Models/phase3_ups_control.cscript`, `VDC_REF` and `C_DC`; captured in `data/validation/phase3_1/Phase31_File_Inventory.csv` and the archived `Embedded_CScript_snapshot.txt` | 750 V; 0.020 F | Standalone 250 kVA / 400 V UPS bench. The C-script value is the executed simulation parameter, not a procurement-validated capacitor-bank rating. |

The Phase 2 source sets `p.Vdc_V = 1250` and `p.CdcModule_F = 0.06`. Its native schematic initializes the 60 mF capacitor at 1,250 V. The Phase 3.1 UPS controller sets `VDC_REF = 750.0`, `C_DC = 0.020`, and `P_RATED = 250e3`. Those separate model definitions are also reflected in the saved Phase 3.1 energy ledgers, which calculate capacitor-energy change using 0.020 F.

## Energy calculation

For a capacitor at voltage (V_{dc}),

\[
E_{dc}=\frac{1}{2}C_{dc}V_{dc}^{2}.
\]

Using each configuration's own nominal DC voltage gives

| Configuration | Calculation | Nominal stored energy |
|---|---:|---:|
| Phase 2 BESS module | \(0.5\times0.060\times1250^2\) | 46.875 kJ |
| Phase 3.1 UPS module | \(0.5\times0.020\times750^2\) | 5.625 kJ |

The 3:1 capacitance ratio does not imply a 3:1 stored-energy ratio across these systems because the DC-link voltages differ. A calculation of 60 mF at 750 V would be a hypothetical UPS alternative; no Phase 3.1 result in this package was simulated with that alternative. Likewise, these nominal stored-energy values do not qualify transient ride-through, capacitor ripple-current rating, ESR, thermal life, or semiconductor margins.

## Correction and effect on published results

The original Phase 3.1 source-audit row and report remain preserved as historical records. This erratum corrects their interpretation: the 60 mF value is not evidence that the executed 20 mF UPS parameter was changed or omitted from the Phase 3.1 design database. It is a Phase 2 BESS configuration value. Accordingly:

1. Reproduction of the Phase 3.1 UPS results must continue to use the executed 20 mF C-script value.
2. The Phase 2 BESS model must retain its separate 60 mF value and 1,250 V initialization.
3. No saved simulation, raw trace, controller value, acceptance criterion, or reported result was modified by this correction.
4. The UPS capacitance remains an unverified engineering assumption. A vendor capacitor-bank specification or an approved design calculation is required before making an equipment-sizing claim.
5. Any alternative-capacitance study must be separately versioned and rerun with the remaining model settings held constant; it cannot be inferred from the existing 20 mF traces.

The correction changes documentation only. It does not resolve the retained campus failures, the weak-grid MATLAB–Simulink agreement failure, the lack of campus-coupled PLECS BESS–UPS validation, or the absence of hardware and grid-code testing.

## Traceability

- `data/parameters/European_Parameter_Register.csv` — 60 mF BESS assumption and its stated transient-energy-sizing basis.
- `src/03_MATLAB/phase2_parameters.m` — Phase 2 DC voltage and per-module capacitance.
- `src/04_PLECS_Models/build_native_schematic.py` and `src/04_PLECS_Models/Native_Module_Design.md` — native 60 mF Phase 2 module implementation and configuration.
- `src/04_PLECS_Models/phase3_ups_control.cscript` — Phase 3.1 UPS DC reference, capacitance, and apparent-power rating.
- `data/validation/phase3_1/Phase31_Parameter_Source_Audit.csv` — historical wording, superseded only in interpretation by this erratum.
- `data/validation/phase3_1/Phase31_Parameter_Source_Audit_Reconciled.csv` and `Phase31_Validation_Summary_Reconciled.csv` — companion tables preserving the historical files while reporting the corrected configuration boundary.
- `data/validation/phase3_1/Phase31_Energy_Ledger.csv` and `Phase31_Switching_Energy_Ledger.csv` — retained trace-derived energy calculations for the executed UPS model.
