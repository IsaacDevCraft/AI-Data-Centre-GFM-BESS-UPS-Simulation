# Phase 3.1 v0.1 Release Notes

## Release scope

Phase 3.1 is a separate numerical-verification development release derived from Phase 3 v0.4.1. The baseline folder and `AI_Data_Centre_GFM_BESS_Phase3_v0.4.1.zip` remain preserved. The Phase 3.1 native PLECS/Simulink model files and original Phase 2 result files are retained unchanged in this working copy; Phase 3.1 adds MATLAB runners, post-processing, result tables, plots, and documentation.

## Executed evidence

- Five-case Phase 3 regression: 122/122 configured checks passed.
- Effective PLECS circuit-update refinement at 10, 5, and 2.5 µs, with 20 µs controller sampling fixed: 53/53 predeclared comparison screens passed.
- Extended UPS input-sag matrix: 15 combinations across 15/20/24/50/100 ms and 0.20/0.50/0.70 pu utility residual voltage; 360/360 native runner checks passed.
- Trace analysis: 150 module-level checks passed; 30 checks are explicitly not evaluated (15 continuous AC current-saturation observability checks and 15 campus-LV checks).
- Switching FFT THD for the selected 100–120 ms window: 2.871%, 2.943%, and 2.824% for phases A/B/C (harmonics 2–50).
- Switching DC-link energy residual: 67.534 J, 0.135016% of integrated absolute DC-port energy and 0.275241% of absolute external terminal input energy.
- All 24 Phase 2 campus failures remain retained and individually classified. No UPS mitigation of a campus failure is verified because the UPS module output is not integrated at the campus LV measurement boundary.

## Open issues and evidence limits

- The UPS C-script uses 20 mF at 750 V. The separate Phase 2 BESS model uses 60 mF at 1,250 V; the earlier report called these a direct conflict, which is corrected by the publication-candidate erratum. The UPS capacitor remains an engineering assumption.
- The UPS model logs an instantaneous hard phase-current trip but not a continuous AC inverter-current clamp or saturation-state signal.
- The 20 ms / 0.70 pu LV criterion is the project design screen, not an asserted European grid-code requirement. Campus LV compliance is not evaluated by the module-only campaign.
- Results are simulations using synthetic loads. No hardware, field, site, or grid-code certification testing was performed.

## Phase 4 recommendation

**CONDITIONAL GO for requirements and interface definition only.** Resolve the DC-link source conflict and integrate the UPS at the campus LV boundary before relying on Phase 4 system-level continuity claims. Carry the retained failures and existing acceptance criteria forward unchanged.

## Reproduction entry points

- Start with `README.md` for architecture and quick navigation.
- Read `16_Technical_Report/Phase3_1_Numerical_Verification_Report.md` for methods, assumptions, findings, and limitations.
- Read `18_Learning_Guide/Phase3_1_Beginner_Learning_Guide.md` for first-principles explanations.
- Use scripts under `06_Phase3_MATLAB/phase31_*.m`; raw traces and MAT checkpoints remain under `08_Phase3_Results/` and `17_Phase3_1_Validation/`.

The Phase 3.1 scripts require MATLAB R2024b, Simulink, and the installed PLECS Blockset environment used for the runs. Reproduction will regenerate outputs in the Phase 3.1 development copy; keep the baseline release directory separate.

The ZIP omits only the regenerable Simulink `slprj` build cache and the root `.slxc` model cache. Source models, scripts, reports, figures, raw traces, MAT checkpoints, and validation tables are included. `17_Phase3_1_Validation/Phase31_File_Inventory.csv` lists every included project file with byte count and SHA-256; it excludes itself from its own rows.

In this Phase 3.1 copy, three legacy diagnostic scripts now resolve the project root relative to their own file location. Machine-specific absolute paths were redacted from two diagnostic text logs and the prior figure manifest; engineering values and model outcomes were not changed. The immutable Phase 3 v0.4.1 copy retains the original files.

