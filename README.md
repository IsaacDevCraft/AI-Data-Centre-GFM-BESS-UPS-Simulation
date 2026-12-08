# Resilient AI Data-Centre Power Supply

**Isaac Oguns — Electrical and Control Engineer**  
MATLAB / Simulink R2024b · PLECS Blockset

A simulation-based study of grid-forming battery energy storage, campus fault response, islanding controls, and UPS-supported critical loads. The project keeps model boundaries, parameter sources, validation evidence, and retained failures explicit.

## Engineering scope

The results come from three separate simulation environments and are not combined:

1. **Campus study — MATLAB and averaged Simulink:** 50 Hz utility/PCC/LV network, 50 MW / 60 MVA BESS, battery constraints, grid-following, droop and virtual synchronous machine (VSM) controls, synthetic loads, load shedding, and island/reclosure logic.
2. **UPS converter bench — PLECS Blockset:** standalone 250 kVA online UPS module with rectifier, DC link, battery, output filter, and synthetic critical load. It is not electrically coupled to the campus LV node.
3. **Phase 3.2 PLECS development:** parameter-reconciled design branch for a 1/16 campus equivalent. Version 0.2 is a one-branch smoke test; version 0.3 is a design basis only. No integrated campus PLECS model or simulation is claimed.

See the [simulation-boundary diagram](docs/figures/system_architecture.svg) and [Phase 3.2 design diagram](development/Phase3_2_Integrated_Campus_v0.3/figures/phase32_integrated_campus_design.svg).

## Evidence snapshot

| Evidence | Result | Boundary and interpretation |
|---|---:|---|
| Phase 3.1 five-case regression | 122/122 configured checks passed | Standalone UPS module campaign |
| Extended UPS sag campaign | 15 cases; 360/360 module checks passed | Campus LV undervoltage criterion was not evaluated by the isolated module |
| Switching output THD | 2.824–2.943% | One coherent 100–120 ms window; below the project 5% target for this module case, not a compliance claim |
| Switching DC-link energy residual | 67.534 J | 0.135016% of absolute DC-port energy; module-level energy ledger |
| Earlier campus campaigns | Failures retained | Phase 2.1 has 24 retained records; a separate Phase 2.2/2.3 campaign retains 79 failed check rows. The weak-grid MATLAB–Simulink waveform gate failed. |

UPS-module success does not demonstrate campus-level voltage compliance or critical-load continuity at the campus LV measurement point. The 0.70 pu / 20 ms screen remains a project criterion; failed cases are not relabeled as passes.

## System and control model

The campus controls include grid-following, P–f/Q–V droop, and VSM cases. A generic droop implementation is:

ω_ref = ω_0 − m_p (P − P_ref)  
V_ref = V_0 − n_q (Q − Q_ref)

where m_p and n_q are the active-power/frequency and reactive-power/voltage droop coefficients.

For the UPS DC link, the energy balance is represented by:

C_dc V_dc (dV_dc/dt) = V_dc (I_rect + I_bat − I_inv) − P_loss

Battery current is positive for discharge. Controller limits, source references, parameter provenance, and acceptance criteria are documented in the technical reports. **No machine learning or AI energy-management controller is used.** Data-centre demand profiles are synthetic engineering scenarios, not measured facility data.

## Reproduction

Use MATLAB R2024b, Simulink, and compatible licensed PLECS Blockset software. Parallel Computing Toolbox is not required. Start with the project documentation and Phase 3.1 numerical verification report. The compact publication bundle omits the full 2.24 GB Phase 3.1 archive and some raw MAT checkpoints; the release notes list included files and limitations.

## Limitations

- No integrated campus-coupled BESS-plus-UPS PLECS simulation has been validated.
- Phase 3.2 v0.3 is an analytical design and parameter-reconciliation appendix, not a runnable integrated campus model.
- Campus-level undervoltage and island-reclosure failures remain; the weak-grid cross-platform agreement gate remains failed.
- Loads are synthetic. There is no measured facility data, hardware/HIL validation, site study, or grid-code compliance assessment.
- This is a portfolio simulation study, not a commissioned campus design.

## References

- J. Jiao et al., adaptive virtual impedance, [DOI: 10.24295/CPSSTPEA.2024.00015](https://doi.org/10.24295/CPSSTPEA.2024.00015).
- P. Tavakoli et al., grid-forming fault ride-through current prioritization, [DOI: 10.1049/rpg2.12682](https://doi.org/10.1049/rpg2.12682).
- M. Khayat et al., anti-windup for grid-forming fault ride-through, [DOI: 10.1109/TPEL.2024.3424539](https://doi.org/10.1109/TPEL.2024.3424539).
- Y. Li et al., adaptive virtual-inductor current limiting, [DOI: 10.1049/pel2.70237](https://doi.org/10.1049/pel2.70237).

## License

No open-source license is included. Public visibility does not grant reuse rights. See [LICENSE_STATUS.md](LICENSE_STATUS.md) and check third-party terms before reusing models or software.
