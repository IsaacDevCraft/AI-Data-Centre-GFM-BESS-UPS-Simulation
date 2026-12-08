# Phase 3 v0.4.1 release notes

This corrected release preserves the Phase 2 v0.3.1 baseline and its 24 retained checks. It corrects three Phase 3 implementation defects and updates all affected downstream evidence:

1. `phase3_ups_support.m` no longer overwrites each computed energy/SOC state with the prior time sample. The complete UPS campaign was rerun and native Simulink trace agreement is within 1e-8.
2. During GFM island operation, the UPS rectifier is connected to the campus AC bus; the UPS battery supplies any shortfall. Prior traces from the incorrect utility-breaker-coupled rectifier model are retained in the pre-correction archive and excluded from corrected metrics.
3. The first-sample SOC indexing in the supervisory black-start envelope was corrected; the prior envelope is retained separately.

The corrected release contains 540/540 UPS checks, 4/4 MATLAB-to-Simulink UPS trace checks, 8/8 black-start envelope checks, and 16 island topology/time-step replays. Phase 2 remains 768/792 pass with all 24 original failures retained. See the [technical report](Phase3_Technical_Report_v0.4.1.md) and [validation summary](../../data/validation/phase3/Phase3_Final_Validation_Summary.csv).

The PLECS model remains the inherited module-level switching bench; no Phase 3 whole-campus/UPS switching EMT model or hardware validation is claimed.
