# Grid-Forming Battery Storage and UPS Ride-Through for Data-Centre Loads: A Simulation-Based Validation Study

**Isaac Oguns | Electrical and Control Engineer**

## Abstract

This paper reports a staged MATLAB/Simulink and PLECS investigation of grid-forming battery energy storage and critical-load continuity for a synthetic 50 Hz data-centre campus. The work deliberately retains two different electrical model boundaries: an averaged campus network in MATLAB/Simulink and a standalone 250 kVA online UPS module in PLECS. In the UPS module campaign, 122 configured regression checks, 53 electrical-step refinement screens, and 360 native sag checks passed within their stated scopes. The 15-case sag matrix produced a minimum modeled UPS output of 0.998253 pu and peak battery discharge of 373.759 A and 258.612 kW against assumed 450 A and 300 kW limits. One switching case reported phase-voltage THD of 2.824% to 2.943% and a 67.534 J DC-link energy residual. These module results do not establish campus-level voltage compliance. Earlier records include 24 Phase 2.1 failures and 79 separate Phase 2.2/2.3 failed check rows. A weak-grid MATLAB-Simulink waveform gate remains failed. The UPS bench uses 20 mF at a 750 V DC reference, while a separate Phase 2 BESS module uses 60 mF at 1,250 V; neither capacitor value is vendor-validated, and the two configurations are not directly interchangeable. No campus-coupled PLECS BESS-plus-UPS model or hardware validation is available. The evidence supports a simulation portfolio and further requirements work, not a deployment or grid-code claim.

**Index Terms:** Grid-forming converter, battery energy storage, online UPS, data-centre resilience, fault ride-through, numerical verification.

## I. INTRODUCTION

AI data centres combine high electrical demand with loads that may change quickly as computing and cooling systems respond to workload. A battery energy storage system (BESS) can support the grid through a grid-forming (GFM) converter, while an online double-conversion uninterruptible power supply (UPS) can decouple critical equipment from short disturbances. Their interaction is a system-level problem: converter current limits, battery power, DC-link energy, network impedance, load priority, and protection all constrain the response.

This study grew through staged model development. Its engineering objective is to check what the existing simulation evidence can support, keep failed tests visible, and distinguish module-level ride-through from campus-level service. The project includes no machine learning: ‘AI data centre’ names the application context; the demand profiles are synthetic and the controllers are conventional power-electronics and supervisory controls.

The contribution is an evidence-led comparison across two model environments, a documented electrical-step refinement campaign, an extended UPS input-sag matrix, and a release-level audit of failures and limitations. The paper includes all 13 unique saved project plots in the package, placed after the relevant engineering discussion.

## II. MODEL ARCHITECTURE AND EVIDENCE BOUNDARIES

The campus model is a 50 Hz MATLAB/Simulink study with utility, transformer, point of common coupling (PCC), low-voltage network, a modeled 50 MW / 60 MVA GFM BESS, synthetic critical and noncritical demands, and supervisory grid-following, droop, virtual synchronous machine (VSM), islanding, and reconnection scenarios. The separate PLECS model is a standalone 250 kVA UPS module with a rectifier/battery interface, DC link, inverter, filter, and synthetic critical load. Its AC terminals are not electrically connected to the campus LV node.

The design concepts are consistent with published work on adaptive virtual impedance and current limiting [1], [4], reactive-current prioritization [2], anti-windup during fault ride-through [3], and online double-conversion UPS architecture [5]. These sources provide technical context; the project parameter register remains the authority for simulation values.

**Fig. 1.** Two separate simulation environments and their electrical boundaries.

The distinction matters. An UPS output remaining within its modeled range cannot demonstrate that the upstream campus LV bus met a 0.70 pu / 20 ms project screen. That screen is applied at the campus LV measurement point; it is a project design criterion, not a universal grid-code threshold.

### A. Prior failure records

The Phase 2.1 baseline retains 24 failure records. A separate Phase 2.2 campaign completed 190 simulations, with 2,296 of 2,375 checks passing and 79 failed check rows: 76 campus LV undervoltage rows and three coordinated Enhanced-GFM island-reclosure checks. These are distinct records, not one combined count. In Phase 2.3, two selected matched cases passed, but the weak-grid MATLAB-Simulink waveform agreement gate failed because a threshold event differed by one 250 us sample; the broad regression was not run after that gate.

A selected MATLAB reference replay reproduces the saved Phase 2.2 transient and is included for traceability. The separate reclosure candidate is also scoped to MATLAB and does not close the cross-platform gate.

![Fig. 2. Preserved Phase 2.2 voltage-sag reference replay. This waveform documents a selected MATLAB case; it is not evidence that the broader campus undervoltage failures were corrected.](../../figures/phase2_3_audit/Phase22_VoltageSag_Replay.png)

![Fig. 3. Selected Phase 2.3 island-reclosure candidate. The plotted candidate is MATLAB-scoped; the three retained coordinated reclosure failures and the weak-grid cross-platform gate remain open.](../../figures/phase2_3_audit/Phase23_Island_Reclose_BeforeAfter.png)

## III. MATHEMATICAL MODEL AND CONTROL BASIS

At the supervisory level, active-power/frequency and reactive-power/voltage droop setpoints are calculated from measured power deviations. The implemented sign convention is

\begin{equation}
\omega^{\star}=\omega_{0}-m_{p}(P-P^{\star}) \tag{1}
\end{equation}

\begin{equation}
V^{\star}=V_{0}-n_{q}(Q-Q^{\star}) \tag{2}
\end{equation}

Here, ω0 and V0 are nominal references; P and Q are measured active and reactive power; P* and Q* are dispatch references; and mp and nq are droop slopes. A VSM adds a virtual frequency state. Numerical droop gains are inherited from the project parameter register and are not restated where a matching source record was unavailable.

The DC-link stored energy is E_dc = ½ C_dc V_dc². With currents defined positive into the DC link from the rectifier and battery, the averaged balance is

\begin{equation}
\frac{dE_{dc}}{dt}=V_{dc}(I_{rect}+I_{bat}-I_{inv})-P_{loss} \tag{3}
\end{equation}

The battery sign convention is positive current for discharge, P_bat = V_bat I_bat. The output-filter state equations are

\begin{equation}
L_f\frac{di_L}{dt}=v_{inv}-v_o-R_f i_L \tag{4}
\end{equation}

\begin{equation}
C_f\frac{dv_o}{dt}=i_L-i_{load} \tag{5}
\end{equation}

\begin{equation}
P_{bat}=V_{bat}I_{bat} \tag{6}
\end{equation}

\begin{equation}
SOC(t)=SOC_{0}-\frac{1}{Q_{n}}\int_{0}^{t}I_{bat}(\tau)d\tau \tag{7}
\end{equation}

Positive I_bat denotes discharge. The averaged equations expose the power and energy paths but do not include every device parasitic or prove site-specific stability.

### A. Parameter provenance

The project parameter register distinguishes published/source-backed values, calculated quantities, and engineering assumptions. Campus demand schedules are synthetic. The UPS module uses modeled 450 A and 300 kW battery discharge limits. The executed Phase 3.1 UPS C-script uses 20 mF at a 750 V DC reference. A separate Phase 2 BESS module uses 60 mF at 1,250 V. These values belong to different converter configurations; an earlier Phase 3.1 audit incorrectly described them as a direct same-module conflict. Neither capacitor value is supported by a vendor capacitor-bank specification. The 20 mF UPS value remains an engineering assumption, and the saved UPS results apply only to that modeled value. Parameter provenance and the correction are documented in [6]-[8].

TABLE II. CAMPUS AND UPS MODULE SIMULATION VALUES.

| Parameter | Value used | Provenance / note |
|---|---|---|
| Campus system | 50 Hz; 110 kV utility; 20 kV PCC; 0.4 kV LV | Phase 3 network model; synthetic campus case |
| Campus BESS | 50 MW / 100 MWh battery; 60 MVA converter | Preserved Phase 3 baseline rating |
| Phase 2 BESS module | 3.75 MVA; 1,250 V DC; 60 mF | Separate native module model; design assumption |
| UPS module | 250 kVA; 400 V three-phase interface | Phase 3.1 C-script rating and base |
| Critical load | 200 kW to 247.5 kW at 80 ms | Synthetic module demand profile |
| Output filter | 250 µH; 22 µF; 0.5 Ω damping per phase | Executed LC-filter model variant |

TABLE III. PHASE 3.1 CONTROL, DISTURBANCE, AND LIMIT VALUES.

| Quantity | Simulation value | Classification / scope |
|---|---|---|
| Inverter / control | 16 kHz switching; 20 µs sample | Native C-script; fixed controller period |
| PLECS update | 10 µs; refined at 5 and 2.5 µs | Saved native trace settings |
| Battery limits | +450 A / 300 kW discharge; −60 A / 25 kW charge | Assumed controller bounds |
| UPS DC link | 750 V reference; 20 mF executed | Assumed value; no vendor capacitor specification |
| Phase-current trip | 790.981 A peak | 1.55 × rated phase-current peak; hard trip only |
| Sag matrix | 15/20/24/50/100 ms; 0.20/0.50/0.70 pu | Sag starts at 40 ms; initial SOC 80% |
| FFT | 20 ms window; 50 Hz; harmonics 2–50 | About 400 kHz; one switching case |

## IV. VALIDATION METHOD

The validation campaign separates regression checks, numerical refinement, disturbance cases, and trace-derived screening. PLECS electrical model update intervals of 10, 5, and 2.5 us were executed in PLECS itself while preserving switching frequency and a 20 us controller sample for the 120 ms comparison case. This corrects an earlier invalid comparison in which only the Simulink-side step changed. Passing refinement screens establish numerical stability only for the tested case; they do not establish physical accuracy.

The extended disturbance matrix combines five sag durations (15, 20, 24, 50, and 100 ms) with three residual utility voltages (0.20, 0.50, and 0.70 pu), yielding 15 UPS-module cases. The existing campus 0.70 pu / 20 ms screen is not applied to UPS output as if the two were the same node. FFT uses a coherent 20 ms window at 50 Hz, 8,000 samples at approximately 400 kHz, and harmonics 2-50.

Table I. Executed validation evidence and scope.

| Campaign | Recorded outcome | Scope / qualification |
|---|---|---|
| Phase 2.2 | 190 simulations; 2,296/2,375 checks pass; 79 failed rows | 76 LV undervoltage + 3 island reclosure |
| Phase 2.3 | 2 matched cases pass; weak-grid agreement gate fails | Broad regression not run after gate |
| Phase 3.1 regression | 122/122 configured checks pass | Standalone UPS module |
| PLECS refinement | 53/53 screens pass | 10/5/2.5 us; one 120 ms case |
| UPS sag matrix | 15 cases; 360/360 native checks pass | Module boundary only |
| Trace analysis | 150 pass; 30 not evaluated | Campus LV/current observability gaps |
| Phase 2.1 | 24 failures retained | Separate earlier baseline |

## V. CAMPUS CONTROL AND CONTINUITY RESULTS

The campus comparison evaluates multiple supervisory modes under the modeled load and converter limits. The selected recomputed-load comparison indicates that controller choice changes frequency, current, critical-load interruption, and energy-not-served metrics. It is a scenario comparison, not a measured campus performance claim. The 79 failed Phase 2.2 check rows remain part of the evidence even when selected later plots show improved behavior.

![Fig. 4. Campus-controller and continuity comparison for the selected recomputed-load scenario. These are modeled scenario metrics, not measured facility performance.](../../figures/phase3/Phase3_Architecture_Comparison.png)

The black-start envelope plot organizes modeled dead-bus voltage buildup, BESS power, and load pickup in a selected scenario. Since the project has no site protection coordination, validated auxiliary supply, or hardware test, this is a study of a control concept rather than proof of a deployable black-start sequence.

![Fig. 5. Modeled dead-bus and BESS response envelope used to examine a black-start concept. It is not a qualified black-start capability or protection study.](../../figures/phase3/Phase3_BlackStart_Envelope.png)

Island transitions require state-dependent reconnection. The before/after plots show selected supervisory resynchronization and topology traces, including the effect of the revised sequence. They should be read alongside the three retained coordinated reclosure failures; selected successful traces do not erase them.

![Fig. 6. Before-and-after island-resynchronization traces for the selected supervisory scenario; the plot does not replace the retained reclosure failures.](../../figures/phase3/Phase3_Island_Resynchronization_Before_After.png)

![Fig. 7. Topology and response traces for the selected islanding transition. Interpret with the scenario boundaries and retained Phase 2.2/2.3 checks.](../../figures/phase3/Phase3_Island_Topology_Before_After.png)

An averaged MATLAB UPS/island scenario illustrates how load demand and stored energy shape continuity and autonomy. A sensitivity map is useful for sizing discussion, but its inputs are synthetic assumptions, not a measured GPU or cooling workload. This campus-level scenario remains separate from the PLECS module bench.

![Fig. 8. Modeled UPS autonomy sensitivity to initial battery state of charge and load/power assumptions; inputs are scenario assumptions, not measured site data.](../../figures/phase3/Phase3_UPS_Autonomy_Sensitivity.png)

![Fig. 9. Averaged MATLAB supervisory UPS/island continuity scenario. It is distinct from the standalone PLECS converter bench and is not campus-coupled switching validation.](../../figures/phase3/Phase3_UPS_Island_Continuity.png)

## VI. UPS MODULE AND NUMERICAL RESULTS

In the standalone PLECS UPS campaign, the minimum modeled critical-output voltage was 0.998253 pu across the 15 sag cases. Peak battery discharge was 373.759 A and 258.612 kW, below the modeled 450 A and 300 kW limits. The result is a module-terminal observation; the campus LV voltage and campus-wide protection response are not present in this model.

![Fig. 10. Executed 15-case UPS-module sag matrix: 15, 20, 24, 50, and 100 ms durations at 0.20, 0.50, and 0.70 pu residual utility voltage.](../../figures/phase3/Phase3_1/Phase31_Extended_Disturbance_Sensitivity.png)

The associated time histories show the disturbance and the module's DC-link and battery response. The plots support the stated module-level results and do not show campus bus voltage, continuous inverter AC current saturation, or an integrated upstream BESS interaction.

![Fig. 11. Representative extended-sag time histories for UPS module voltage, DC link, and battery stress. These traces are measured at the module boundary.](../../figures/phase3/Phase3_1/Phase31_Extended_Disturbance_Timeseries.png)

The 53 refinement screens compare PLECS runs at three native electrical update intervals with the controller sample fixed. Selected extrema and normalized energy residual are summarized in Fig. 10; the overlaid traces in Fig. 11 provide a waveform-level view. The evidence supports numerical stability for this 120 ms module scenario, not general convergence of every campus or switching condition.

![Fig. 12. Selected UPS-module extrema and normalized energy residual versus the native PLECS electrical update interval.](../../figures/phase3/Phase3_1/Phase31_Convergence_Metrics.png)

![Fig. 13. Overlay of selected electrical traces for 10, 5, and 2.5 us PLECS model updates with the controller sample held at 20 us.](../../figures/phase3/Phase3_1/Phase31_Convergence_Traces.png)

One 16 kHz switching-inverter case produced A/B/C voltage THD values of 2.871%, 2.943%, and 2.824%, respectively. The calculation uses one coherent 50 Hz cycle and harmonics 2 through 50. These values are below the project's internal 5% target for this case; they are not an IEC/IEEE compliance measurement. The switching DC-link energy residual was 67.534 J, equal to 0.135016% of absolute DC-port energy and 0.275241% of absolute external terminal input energy. Losses are inferred from terminal differences.

![Fig. 14. Switching-case three-phase voltage and FFT. THD uses one coherent 20 ms window at 50 Hz and harmonics 2 through 50; the 5% value is an internal project target only.](../../figures/phase3/Phase3_1/Phase31_FFT_PowerQuality.png)

## VII. DISCUSSION AND LIMITATIONS

The central engineering finding is a boundary mismatch in the evidence: the campus model can assess campus voltage and supervisory behavior, while the PLECS module can resolve selected UPS converter dynamics. Because they are not electrically coupled, the strongest module ride-through results cannot be used to claim that the campus LV screen passes or that earlier campus failures were mitigated.

The project also retains an unresolved weak-grid waveform mismatch, distinct Phase 2 failure sets, an unverified UPS capacitor design basis, and gaps in continuous AC inverter-current saturation observability. The 20 mF UPS value and 60 mF BESS value belong to different voltage levels and converter models; they are not a direct same-module discrepancy. No measured facility demand, hardware-in-the-loop, laboratory hardware, protection coordination, utility interconnection study, or site/grid-code qualification was performed. The 20 ms undervoltage requirement is treated as a project criterion at the campus LV node, not asserted as a universal standard.

The engineering roadmap is not complete through Phases 1-5. Phase 1.1 is preserved as a documented baseline with failures. Phase 2 has accepted evidence baselines but unresolved Phase 2.3 agreement and failure records. Scoped Phase 3.1 validation is available; Phase 3.2 campus-coupled PLECS integration has not been validated. Phases 4 and 5 have not been implemented.

## VIII. CONCLUSION

The validated evidence supports a careful portfolio case study in grid-forming controls, UPS ride-through, model boundaries, and numerical verification. The standalone UPS module passed its configured regression and sag checks within stated limits, and one switching case met the internal THD target. Campus compliance and integrated BESS-UPS behavior remain unproven, while earlier failures are retained. The next technically sound step is to establish a vendor-supported UPS DC-link capacitor design basis, close the MATLAB-Simulink weak-grid agreement gate, and build and validate an electrically coupled campus model before making campus resilience claims.

## REFERENCES

[1] F. Jiao et al., "Adaptive Virtual Impedance-Based Fault Current Limiting Strategy for Grid-Forming Inverters," CPSS Transactions on Power Electronics and Applications, vol. 9, no. 3, pp. 325-335, 2024. doi: 10.24295/CPSSTPEA.2024.00015.

[2] S. D. Tavakoli, E. Prieto-Araujo, O. Gomis-Bellmunt, and S. Galceran-Arellano, "Fault ride-through control based on voltage prioritization for grid-forming converters," IET Renewable Power Generation, vol. 17, no. 6, pp. 1370-1384, 2023. doi: 10.1049/rpg2.12682.

[3] Y. Khayat et al., "FRT Capability of Grid-Forming Power Converters: An Antiwindup Scheme," IEEE Transactions on Power Electronics, vol. 39, no. 10, pp. 12842-12855, 2024. doi: 10.1109/TPEL.2024.3424539.

[4] X. Li et al., "Adaptive Virtual Inductor-Based Current-Limiting Control Strategy and Transient Stability Design for Grid-Forming Converters Under Symmetrical Grid Faults," IET Power Electronics, vol. 19, no. 1, e70237, 2026. doi: 10.1049/pel2.70237.

[5] Legrand, UPS Technical Guide, Sec. 3.3, Online Double Conversion (VFI). Available: https://ups.legrand.com/media/document/ups-technical-guide-en.pdf.

[6] Isaac Oguns, Phase 2.3 Model Reconciliation, Failure Correction and Validation Report, internal simulation evidence release, 2026.

[7] Isaac Oguns, Phase 3.1 Numerical Verification Report, internal simulation evidence release, 2026.

[8] Isaac Oguns, DC-Link Configuration Reconciliation, publication-candidate erratum, 2026.

---

Prepared for portfolio review. IEEE-style format only; not an IEEE-published or peer-reviewed paper.