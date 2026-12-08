# Portfolio release validation summary

**Author:** Isaac Oguns, Electrical and Control Engineer  
**Evidence baseline:** Phase 3 v0.4.1 and Phase 3.1 v0.1, with a separate Phase 2.3 audit  
**Tools:** MATLAB/Simulink R2024b and PLECS Blockset  
**Disposition:** Evidence-backed portfolio release; campus design qualification remains open

## Decision

This project is suitable for a professional portfolio as a simulation-based study when its scope and limitations are shown beside the results. It is **not** a validated or commissioned data-centre power design. The overall recommendation is **NO-GO for site deployment or a claim of campus ride-through compliance**. Phase 3.1 supports a conditional continuation for requirements/interface definition only; the earlier Phase 2.3 cross-platform gate remains incomplete.

## Evidence ledger

| Workstream | Verified record | Scope and qualification |
|---|---:|---|
| Phase 2.2 fresh campaign | 190/190 simulations completed; 2,296/2,375 checks passed; 79 failed check rows retained | 76 campus LV undervoltage rows plus 3 coordinated Enhanced-GFM island-reclosure rows |
| Phase 2.3 model reconciliation | Two selected matched cases pass; weak-grid full-waveform agreement gate fails | One event transition differs by one 250 µs sample; broad regression not run after gate failure |
| Phase 2.3 island candidate | 9 scoped MATLAB checks pass | Not confirmed in Simulink or PLECS; not a verified campus correction |
| Phase 2.3 PLECS campus | Not completed | Development/placeholder artifacts are not an electrically validated integrated campus model |
| Phase 3.1 five-case regression | 122/122 configured checks pass | Standalone UPS module campaign |
| PLECS update refinement | 53/53 comparison screens pass at 10, 5 and 2.5 µs | 120 ms module scenario; controller sample held at 20 µs |
| Extended input sag matrix | 15 cases; 360/360 native checks pass | UPS module output only; sag durations 15/20/24/50/100 ms and residual 0.20/0.50/0.70 pu |
| Trace analysis | 150 module checks pass; 30 checks not evaluated | Campus LV voltage screen and continuous AC-current-saturation observability are not evaluated |
| Phase 2.1 baseline failures | 24 retained records | Kept distinct from the 79 Phase 2.2 failed check rows |

## Findings

1. The Phase 2.2 MATLAB/Simulink current mismatch was 1.1140595 pu versus 0.5971031 pu. The audit found non-equivalent controller, plant, initial-state and fault representations; RMS/peak conventions and base current do not explain the gap. A selected replay reproduced the MATLAB reference transient. It is a replay of the preserved Phase 2.2 case and does not close the Phase 2.3 weak-grid agreement gate.
2. The PLECS refinement is genuine: the electrical model update interval changed in PLECS itself. This avoids the earlier false comparison where only the Simulink-side step changed while the PLECS circuit remained at 10 µs.
3. The switching-model FFT reports 2.871%, 2.943% and 2.824% phase-voltage THD over a coherent 20 ms, 50 Hz window using harmonics 2–50. These are one synthetic module-case results below an internal 5% project target, not an IEC measurement or compliance finding.
4. The switching DC-link residual is 67.534 J, equal to 0.135016% of integrated absolute DC-port energy and 0.275241% of absolute external terminal input energy. Losses are inferred from terminal differences. The executed Phase 3.1 UPS model uses 20 mF at 750 V; the separate Phase 2 BESS model uses 60 mF at 1,250 V. These different converter configurations were incorrectly described in the original Phase 3.1 report as a direct parameter conflict. The 20 mF UPS design value remains an engineering assumption without vendor capacitor-bank evidence.
5. The 0.70 pu/20 ms criterion is a project campus-LV screen. The Phase 3.1 UPS module has no campus LV measurement point, so its successful output voltage cannot be used to pass that campus requirement or to claim the 24 earlier failures were mitigated.

## Simulation boundaries

- **Campus study:** MATLAB and averaged Simulink, synthetic loads, 50 Hz utility/PCC/LV network, BESS supervisory controllers and islanding/reclosure cases.
- **UPS study:** standalone PLECS 250 kVA module bench, including DC link, battery equivalent, inverter, filter and synthetic critical load. It is not electrically coupled to the campus LV node in PLECS.
- **Phase 3 MATLAB continuity comparison:** a separate averaged supervisory study; it does not transform the PLECS module into a coupled campus switching model.

## Remaining limitations

- No integrated campus-level PLECS BESS + UPS model has been validated.
- The weak-grid MATLAB/Simulink waveform agreement gate remains failed; the full regression was not run afterward.
- The 79 Phase 2.2 failed checks and the 24 Phase 2.1 failure records remain visible and distinct.
- The Phase 3.1 UPS DC-link capacitor sizing has not been validated against a vendor specification. Its 20 mF model value is distinct from the 60 mF, 1,250 V DC-link assumption in the Phase 2 BESS model; see the [configuration reconciliation](../audit/DC_Link_Capacitance_Configuration_Reconciliation.md).
- A continuous AC inverter-current clamp/status channel was not modeled or evaluated in the Phase 3.1 module campaign.
- No measured data-centre workload, hardware/HIL test, protection coordination study, utility study, IEC/IEEE/European grid-code test, or site commissioning evidence is available.

## Publication recommendation

Publish only with the architecture boundary, the two failure counts, and the limitations above next to headline metrics. Use “simulation study” or “model-based study”; avoid “campus design validated,” “grid-code compliant,” and claims of hardware performance. No license is bundled. Public visibility does not grant reuse permission.

## Primary research references

- F. Jiao et al., “Adaptive Virtual Impedance-Based Fault Current Limiting Strategy for Grid-Forming Inverters,” *CPSS Transactions on Power Electronics and Applications*, 9(3), 325–335, 2024. [DOI](https://doi.org/10.24295/CPSSTPEA.2024.00015).
- S. D. Tavakoli, E. Prieto-Araujo, O. Gomis-Bellmunt and S. Galceran-Arellano, “Fault ride-through control based on voltage prioritization for grid-forming converters,” *IET Renewable Power Generation*, 17(6), 1370–1384, 2023. [DOI](https://doi.org/10.1049/rpg2.12682).
- Y. Khayat et al., “FRT Capability of Grid-Forming Power Converters: An Antiwindup Scheme,” *IEEE Transactions on Power Electronics*, 39(10), 12842–12855, 2024. [DOI](https://doi.org/10.1109/TPEL.2024.3424539).
- X. Li et al., “Adaptive Virtual Inductor-Based Current-Limiting Control Strategy and Transient Stability Design for Grid-Forming Converters Under Symmetrical Grid Faults,” *IET Power Electronics*, 19(1), e70237, 2026. [DOI](https://doi.org/10.1049/pel2.70237).
- Legrand, *UPS Technical Guide*, section 3.3, Online Double Conversion (VFI). [Manufacturer guide](https://ups.legrand.com/media/document/ups-technical-guide-en.pdf).

The original phase reports and source-register CSVs contain the detailed parameter provenance, model equations, acceptance criteria and trace-level references. Research papers are cited but not redistributed.
