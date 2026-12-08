# Project evidence status: Phases 2–3

**Author:** Isaac Oguns  
**Snapshot:** 8 December 2026  
**Purpose:** Consolidate evidence boundaries for portfolio and publication use. This document does not replace any release report, raw result, or retained failure record.

## Engineering disposition

The project contains useful, reproducible simulation studies of an averaged campus model and a detailed UPS converter module. It does **not** yet contain a validated, electrically integrated campus model in PLECS. The current Phase 3.2 PLECS circuit is a wiring/solver smoke test. Describe the work as a multi-model simulation study; do not describe it as a validated campus design, grid-code-compliant system, or hardware-tested product.

Phase 2.3's report retains a **NO-GO for Phase 4** because the weak-grid cross-platform waveform gate remains failed, retained campus undervoltage/reclosure checks remain unresolved, and the campus-level PLECS model is absent. The subsequent Phase 3.1 UPS-module work does not close those campus-level gaps.

## Evidence by model boundary

| Evidence set | Model boundary | Executed evidence | Remaining limit |
|---|---|---|---|
| Phase 2.2 / 2.3 | MATLAB averaged campus; selected matched Simulink averaged cases | 190/190 cases executed in the archived campaign; 2,296/2,375 configured checks passed; 79 failures retained. Two corrected matched cases passed their waveform gate. | The weak-grid matched waveform gate failed; 76 LV-screen rows and three island-reclosure rows remain failed. No coupled campus PLECS case. |
| Phase 3.1 | Native PLECS UPS converter module | The five-case regression passed 122/122 configured checks. The extended UPS-module runner covered 15 disturbance cases; module-level analysis recorded 150 passes and 30 checks not evaluated. | The module has no campus LV measurement point. The 20 ms campus criterion and campus mitigation are not demonstrated by module-only results. Twenty-four Phase 2 campus failures remain retained. |
| Phase 3.2 v0.1/v0.2 | PLECS Blockset source-and-resistor smoke test embedded in Simulink | The wrapper reached 0.06 s with no reported execution errors or warnings; only `tout` was logged. The current branch-current Scope trace was qualitative, not exported numerically. | One phase-to-neutral resistor branch only; no balanced feeder, transformer, campus load, BESS, UPS, GFM, breaker, or fault model. The near-zero time increments are unresolved and are not convergence evidence. |

The numerical results above are specific to their stated boundaries. A module pass is not a campus pass; a MATLAB averaged-campus run is not a native PLECS campus run; and no available result is experimental validation.

## MATLAB–Simulink current discrepancy

The original selected Phase 2.2 voltage-sag case reported 1.1140595 pu peak BESS current in MATLAB and 0.5971031 pu in Simulink. Both used the same 60 MVA, 20 kV line-to-line RMS base:

\[
I_{\mathrm{base}}=\frac{S_{\mathrm{base}}}{\sqrt{3}V_{\mathrm{LL,base}}}=1.732\;\mathrm{kA\ RMS}.
\]

The reported quantities were positive-sequence RMS current magnitudes. RMS/peak and base conversion therefore do not explain the mismatch. The source audit attributes it primarily to non-equivalent current-reference equations, plant/current-loop dynamics, initial electrical states, and DC-link/battery initialization. On the common base, the two magnitudes are approximately 1.930 kA and 1.034 kA RMS.

The later reconciled implementations substantially reduce the discrepancy in selected cases. The balanced-sag and line-to-line cases passed their predeclared waveform criteria. The weak-grid case still failed: its RMS current RMSE was 0.001619 pu, but maximum current error was 0.048461 pu; the current-reference maximum error was 0.117972 pu, while PCC and LV maximum errors were 0.033275 pu and 0.036097 pu. Instrumentation identified a threshold-grazing event: filtered UPS-input voltage differed by about 0.00006 pu around the 0.90 pu transfer threshold, and the input breaker opened one 250 µs sample apart. The resulting topology/load timing divergence persists in the record; no threshold or tolerance was relaxed.

## Retained failures and power-quality caveats

- The archived Phase 2.2 campaign contains 76 failures against the original campus-LV 0.70 pu/20 ms design screen and three coordinated island-reclosure failures. These are failure rows, not necessarily 79 unique operating scenarios.
- Phase 3.1 records 24 retained Phase 2 failures. Its UPS-only runs do not establish whether those campus failures are mitigated.
- The switching UPS-module energy ledger reports a 67.534462 J residual, equal to 0.135016% of integrated absolute DC-port energy and 0.275241% of external input energy under the documented ledger definitions. The result is a scoped module balance, not a whole-campus energy balance.
- The Phase 3.1 UPS bench uses 20 mF at a 750 V reference. The 60 mF, 1,250 V value belongs to the separate Phase 2 BESS module; an earlier report incorrectly framed the two as a direct same-module discrepancy. The UPS capacitor sizing remains an engineering assumption pending vendor/design evidence. See the package-level [configuration reconciliation](../../../docs/audit/DC_Link_Capacitance_Configuration_Reconciliation.md).
- The reported 4.459% switching THD is below the project's 5% comparison target for its specified FFT window and harmonics. It is not a compliance certificate or an independently measured site result.

## Phase 3.2 smoke-test calculation

The PLECS branch uses a 50 Hz source with a 326.5986 V phase-peak setting, equivalent to 230.9401 V phase RMS, and a single 0.16 Ω phase-to-neutral resistor. The ideal analytical branch values are

\[
I_{\mathrm{peak}}=\frac{326.5986}{0.16}=2.041\;\mathrm{kA},\qquad
I_{\mathrm{RMS}}=\frac{230.9401}{0.16}=1.443\;\mathrm{kA},
\]

\[
P=\frac{V_{\mathrm{phase,RMS}}^2}{R}=333.3\;\mathrm{kW},\qquad Q=0.
\]

These are analytical values, not PLECS measurements. They show that the resistor is a deliberately extreme wiring test and is unsuitable as a data-centre/campus load representation.

## Publication wording

Accurate: “I developed and compared MATLAB/Simulink averaged-campus and PLECS UPS-module simulation models, documented model-boundary limitations, and retained failed validation cases.”

Avoid claiming that the current PLECS prototype validates a campus network, that UPS module results prove campus-level compliance, that all cross-platform results agree, that the system is hardware validated, or that it meets a grid code.

## Primary sources and model references

1. A. Azizi *et al*., “Using Grid-Forming Energy Storage Systems to Provide Dynamic Active Power Support for Hyperscale Data Center,” *IEEE Access*, vol. 14, pp. 29250–29259, 2026, doi: [10.1109/ACCESS.2026.3666746](https://doi.org/10.1109/ACCESS.2026.3666746). The publisher describes the modeled UPS, co-generator, cooling and GFM-ESS EMT study. The supplied paper does not provide authorization for release of its underlying data; this project does not claim exact reproduction of unavailable data.
2. A. Azizi *et al*., “Strengthening Data Center Operations Using Grid-Forming Battery Energy Storage as a Line-Interactive Uninterruptible Power Supply,” *International Journal of Electrical Power & Energy Systems*, vol. 175, art. 111638, 2026, doi: [10.1016/j.ijepes.2026.111638](https://doi.org/10.1016/j.ijepes.2026.111638). Its data-availability statement notes that the authors were not authorized to release the data at publication.
3. Plexim, [“Voltage Source Inverter” PLECS demo model](https://docs.plexim.com/plecs-demos/power-supplies/voltage-source-inverter/), describing a three-phase active-rectifier example with line inductance, DC-link capacitance, and nested voltage/current control.
4. Internal executed evidence: [Phase 2.3 model-reconciliation report](../../../docs/audit/Phase23_Model_Reconciliation_Failure_Correction_Validation.md), [Phase 3.1 validation summary](../../../data/validation/phase3_1/Phase31_Validation_Summary.csv), and [Phase 3.2 prototype validation report](Phase32_Prototype_Validation_Report.md).

## Reproducibility note

The Phase 3.2 v0.2 development copy was initially checked against v0.1: all 25 files then present had matching paths, lengths, and SHA-256 hashes. This cross-phase status note and its README link are new v0.2 documentation; prior model, raw result, and release files were not edited by this update.
