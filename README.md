# Resilient AI Data-Centre Power Supply

**Isaac Oguns · Electrical and Control Engineer**  
**MATLAB / Simulink R2024b · PLECS Blockset**  
**Evidence baseline:** Phase 3.1 v0.1, based on the preserved Phase 3 v0.4.1 baseline  
**Development appendices:** Phase 3.2 v0.2 PLECS smoke test and v0.3 analytical design basis; neither is an integrated campus model

**Portfolio author:** Isaac Oguns

This is a simulation-based engineering study of grid-forming battery storage, campus fault response, islanding, and a separate online UPS converter bench for critical data-centre loads. It is suitable as a control and power-systems portfolio project because it includes model equations, explicit assumptions, reproducible simulation scripts, current and energy limits, numerical-refinement evidence, and retained failed cases.

**Scope boundary:** this project is not a commissioned campus design. The PLECS UPS module is not electrically coupled to the MATLAB/Simulink campus network. Results are not hardware measurements, HIL evidence, site validation, or grid-code certification.

## Engineering question

How do grid-forming battery controls and an online UPS module respond to disturbances while respecting converter current, battery power, DC-link, and synchronism limits—and what evidence is still needed before campus continuity can be claimed?

The core validated evidence has two separate simulation environments. A third, development-only PLECS prototype is included as a smoke-test appendix:

1. **Campus study — MATLAB and averaged Simulink.** A 50 Hz utility/PCC/LV network, 50 MW / 60 MVA grid-forming BESS, battery limits, GFL/droop/VSM control cases, load shedding, and island/reclosure logic. Loads are synthetic.
2. **UPS module bench — PLECS Blockset.** A standalone 250 kVA module with an averaged rectifier and battery converter, a DC link, averaged or switching inverter, LC output filter, and synthetic critical load. Its output terminals are not connected to the campus LV node.
3. **Campus PLECS prototype — development only.** A 50 Hz source with one phase-to-neutral resistor branch, used for wiring and solver checks. It has no campus feeder, BESS, UPS, or GFM controls and provides no campus-performance evidence.

![Two validated simulation environments](docs/figures/system_architecture.svg)

## Verified Phase 3.1 results

| Check or metric | Result | Scope |
|---|---:|---|
| Fresh five-case regression | 122/122 configured checks passed | Existing UPS module campaign |
| PLECS electrical update refinement | 53/53 screens passed at 10, 5, and 2.5 µs | 120 ms module case; controller sampling held at 20 µs |
| Extended input-sag matrix | 15 cases; 360/360 native checks passed | Five sag durations × three residual voltages |
| Trace-derived UPS analysis | 150 module checks passed; 30 checks not evaluated | 15 campus LV screens and 15 current-saturation observability checks are not evaluated |
| Switching output FFT THD | 2.871%, 2.943%, 2.824% (A/B/C) | One coherent 100–120 ms window; harmonics 2–50; below a project 5% target only |
| Switching DC-link energy residual | 67.534 J | 0.135016% of absolute DC-port energy; 0.275241% of absolute external terminal input |
| Phase 2.1 baseline failures | 24 retained records; 0 campus mitigations verified | See the row-level investigation matrix |
| Separate Phase 2.2/2.3 campaign | 190/190 simulations; 2,296/2,375 checks pass; 79 failed check rows retained | 76 campus LV undervoltage rows + 3 coordinated island-reclosure checks; not 79 distinct Phase 2.1 cases |
| Phase 2.3 MATLAB–Simulink agreement | Two selected matched cases pass; weak-grid full-waveform gate fails | Threshold event differs by one 250 µs sample; broad regression not run after gate failure |

The 0.70 pu / 20 ms screen is a project criterion at the campus LV measurement point. The UPS-only simulations have no campus LV node and are therefore marked **NOT EVALUATED** against it. The phase-current protection trip is modeled, but continuous inverter-current saturation is not observable in this module model.

## Architecture and controller equations

The campus controls compare grid-following operation, P–f/Q–V droop, virtual synchronous machine (VSM), and enhanced grid-forming cases. Generic droop relationships are

\[
\omega^*=\omega_0-m_p(P-P^*), \qquad V^*=V_0-n_q(Q-Q^*).
\]

For the standalone UPS module, the DC-link energy balance is represented as

\[
C_{dc}V_{dc}\frac{dV_{dc}}{dt}
=V_{dc}(I_{rect}+I_{bat}-I_{inv})-P_{loss}.
\]

The output LC filter is modeled by

\[
L\frac{di_L}{dt}=v_{inv}-v_o-R_Li_L,\qquad
C\frac{dv_o}{dt}=i_L-i_{load}.
\]

Battery terminal power uses positive current for discharge: \(P_{bat}=V_{bat}I_{bat}\). Full equations, sign conventions, controller settings, sources, and acceptance definitions are in [the Phase 3.1 technical report](docs/reports/Phase3_1_Numerical_Verification_Report.md) and [the beginner learning guide](docs/learning/Phase3_1_Beginner_Learning_Guide.md).

## Engineering findings that remain open

- The Phase 3.1 UPS bench uses 20 mF at a 750 V DC reference. The 60 mF entry belongs to the separate Phase 2 grid-forming BESS module, which uses a 1,250 V DC link. These are different converter configurations, not a direct same-module conflict. The UPS capacitance remains an engineering assumption without a vendor capacitor-bank specification. See the [DC-link configuration reconciliation](docs/audit/DC_Link_Capacitance_Configuration_Reconciliation.md).
- The original Phase 3.1 source-audit CSV and validation-summary row are preserved as historical records. Read their interpretation alongside the reconciled companion tables: [parameter audit](data/validation/phase3_1/Phase31_Parameter_Source_Audit_Reconciled.csv) and [validation summary](data/validation/phase3_1/Phase31_Validation_Summary_Reconciled.csv).
- The 24 original campus failures remain. The module-only UPS campaign does not prove a campus-level fix.
- The separate Phase 2.2/2.3 campaign contains 79 failed check rows (76 campus LV undervoltage + 3 island reclosure); these are reported separately from the 24 Phase 2.1 records.
- Phase 2.3 weak-grid cross-platform agreement remains failed. The focused MATLAB island candidate is not confirmed in Simulink or PLECS.
- The UPS model logs phase current and a hard-trip threshold, but does not model a continuous AC inverter-current clamp/status signal.
- The campus and PLECS UPS module are not electrically integrated. Campus-level UPS voltage, current, and interaction are not demonstrated in PLECS.
- Two exploratory controller runs and the earlier invalid step-comparison method are retained but excluded from accepted evidence; see the report.
- No measured facility load, protection study, hardware test, or utility/grid-code assessment is available.

The Phase 3.1 report recommends a **conditional go for requirements and interface design only**. It does not recommend site deployment. Phase 4–6 are not represented as completed.

## Roadmap status

This repository is not a completed Phase 1–5 campus engineering program. Phase 1.1 is preserved as a documented baseline with six retained checks/failures. Phase 2 contains accepted evidence baselines but retains 24 Phase 2.1 failure records, 79 separate Phase 2.2/2.3 failed check rows, and a failed Phase 2.3 weak-grid MATLAB–Simulink agreement gate. Scoped Phase 3.1 validation is available for the standalone UPS module; a campus-coupled PLECS BESS-plus-UPS model has not been validated. Phases 4 and 5 have not been implemented.

## Separate Phase 2.3 audit

The `docs/audit/` and `data/validation/phase2_3_audit/` files are a separate retrospective development branch against the earlier Phase 2.2 model. They are not silently merged into Phase 3.1 results. That branch documents selected MATLAB–Simulink agreements, a weak-grid waveform mismatch, and a corrected single MATLAB island candidate; it also explicitly states that a campus-coupled PLECS model was not built.

The latest reconciled Simulink weak-grid candidate is included under `models/simulink/phase2_3/`. The selected replay files under `data/validation/phase2_3_audit/baseline_replay_20261208/` reproduce a preserved Phase 2.2 reference case; they are not evidence that the Phase 2.3 weak-grid gate passed.

## Phase 3.2 PLECS development appendix

The separate [Phase 3.2 v0.2 prototype](development/Phase3_2_PLECS_Campus_v0.2/README.md) is included to show the current PLECS development boundary and saved run evidence. It is not a campus network: the circuit contains one phase-to-neutral 0.16 Ω resistor on a 326.5986 V phase-peak, 50 Hz source. Its analytical ideal branch current is 1.443 kA RMS and its single-phase real power is 333.3 kW; these are calculations, not PLECS measurements. The short Simulink wrapper logs `tout` only, and the PLECS electrical Scope trace has not been numerically exported. The earlier smoke-test wiring failure and unresolved near-zero time-grid intervals remain documented. Do not use this prototype to claim balanced-feeder, BESS/UPS integration, ride-through, or campus voltage compliance.

The separate [Phase 3.2 v0.3 design appendix](development/Phase3_2_Integrated_Campus_v0.3/README.md) contains a 1/16-scale parameter reconciliation, analytical fault-impedance initialization, and two explicitly labelled seed/reference Simulink models. The design report lists the planned electrical boundary and acceptance gates. These files are a design basis only: no v0.3 integrated PLECS campus model was compiled or simulated, and the seed models are not a substitute for that model.

The [Phase 3.2 v0.4 development record](development/Phase3_2_Integrated_Campus_v0.4/results/integrated_campus_v0_4/r6_r10_failure_review.md) preserves the r6–r10 integrated-model startup failures and the successful r11 no-UPS diagnostic. A corrected serialized-net audit confirms a source-node mapping defect in the later r12/r13 separate-source candidates and documents the static wiring repair in r14. Native r14 execution then failed at PLECS StartFcn; both Normal and source-sag attempts for the structurally coupled r15 candidate also failed at StartFcn before time stepping. No r14/r15 raw time traces exist. The exact r6–r10 overlap cause remains unresolved, so r15 is not a validated campus simulation and no campus UPS performance claim is supported. See the [corrected audit](development/Phase3_2_Integrated_Campus_v0.4/results/integrated_campus_v0_4/r13_layout/Geometry_Audit_r12_r15.md).

## Repository contents

| Path | Purpose |
|---|---|
| `src/` | MATLAB scripts, PLECS control/build source, and validation runners |
| `models/` | Selected native Simulink and PLECS module models |
| `data/parameters/` | Parameter register and source audit |
| `data/validation/` | Compact result tables, failure records, and convergence evidence |
| `figures/` | Actual project plots from the saved simulation results |
| `docs/reports/` | Technical reports and release notes |
| `docs/learning/` | Beginner-friendly theory and result interpretation |
| `docs/portfolio/` | Final validation summary, LinkedIn copy, case study and carousel assets |
| `docs/audit/` | Research/branch audit records and limitations |
| `development/` | Phase 3.2 v0.2 smoke-test evidence, v0.3 design appendix, and v0.4 campus/UPS diagnostics; no v0.4 candidate has native time-domain validation |

Portfolio deliverables include a technical validation report PDF, a learning guide with 30 interview questions, a one-page engineering case study, a six-slide LinkedIn carousel, and a high-resolution cover graphic. They are assembled from project reports and actual saved simulation figures. The earlier EV-project LinkedIn announcement is live and links to this repository. The current AI-data-centre Phase 3 status post is a separate draft in `docs/LinkedIn_Phase3_Status_Post_Draft.md` and has not been published. The LinkedIn attachment was not replaced during this repository update; compare its version with the manuscript in `docs/portfolio/` before quoting page-specific material. The simulation traces and results are unchanged.

An **IEEE-style, five-page simulation study** is also included as a readable, two-column manuscript. It places all 13 distinct saved project plots near their discussion, includes the model-boundary diagram, numbered equations, plain ruled simulation-parameter tables, and numbered references. It is an IEEE-style portfolio document, not an IEEE-published or peer-reviewed paper. See [the PDF](docs/portfolio/IEEE_Style_GFM_BESS_Simulation_Study.pdf) and [editable Markdown source](docs/portfolio/IEEE_Style_GFM_BESS_Simulation_Study.md).

The large full project archive and raw MAT checkpoints are preserved separately from this compact GitHub candidate. The original Phase 3.1 ZIP is 2,237,860,703 bytes, so it cannot be attached as a single GitHub release asset under GitHub's current per-file release-asset limit. See [release packaging notes](RELEASE_CONTENTS.md). The `v0.1.0-candidate` release asset is an earlier 227-file package; the repository source tree also includes later Phase 3.2 design and development records. The new v0.4 PLECS candidates and their untested status are explicitly distinguished from validated results. No validated model sources, simulation results, or prior release archives were modified by this publication sync.

## Running the project

**Software:** MATLAB R2024b, Simulink, and PLECS Blockset with a valid license. Parallel Computing Toolbox is not required. The compact candidate contains the selected source and models; use the complete Phase 3.1 archive for the full checkpointed campaigns and their original data paths.

From the full Phase 3.1 project root, follow the ordered commands in `README.md` and `16_Technical_Report/Phase3_1_Numerical_Verification_Report.md` (source archive). In brief, run the convergence campaign and comparison, run/resume the 15-case sag matrix, then run trace analysis, the FFT/energy-ledger scripts, and the failure-matrix builder. Do not run these scripts from this compact candidate as if it contained every checkpoint.

## References and evidence

Academic and technical sources used in the design basis are listed in the original technical report and research audit. The project keeps published parameters separate from engineering assumptions and calculated values. Examples include Jiao et al. on adaptive virtual impedance ([DOI](https://doi.org/10.24295/CPSSTPEA.2024.00015)), Tavakoli et al. on GFM fault ride-through prioritization ([DOI](https://doi.org/10.1049/rpg2.12682)), Khayat et al. on anti-windup for GFM fault ride-through ([DOI](https://doi.org/10.1109/TPEL.2024.3424539)), and Li et al. on adaptive virtual-inductor current limiting ([DOI](https://doi.org/10.1049/pel2.70237)). The project reports cite the sources used for each design choice. Source code and models are included for review; PLECS and MATLAB/Simulink are external licensed tools and are not redistributed here.

The portfolio disposition is **simulation portfolio release only**: suitable to present as an engineering study with the limitations shown; **no-go for site deployment, grid-code-compliance claims or claims that the campus-level failures are resolved**. See [`Portfolio_Final_Validation_Summary.md`](docs/portfolio/Portfolio_Final_Validation_Summary.md) and its PDF deliverables.

## License and reuse

No open-source license is included in this candidate. This avoids granting reuse rights before checking ownership and third-party terms for the PLECS/Simulink artifacts. Public visibility alone does not grant permission to reuse the models or code. See [`LICENSE_STATUS.md`](LICENSE_STATUS.md).

