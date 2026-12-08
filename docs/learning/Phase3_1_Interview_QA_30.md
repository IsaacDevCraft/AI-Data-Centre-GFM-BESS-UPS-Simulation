# 30 technical interview questions and detailed answers

These answers describe the models and evidence in this portfolio. They distinguish general power-system principles from this project's assumptions and results.

## Foundations and architecture

### 1. What is the difference between grid-following and grid-forming control?
**Answer:** A grid-following converter synchronizes to an existing voltage reference, commonly with a PLL, and controls injected current or power. A grid-forming converter regulates an internal voltage magnitude and angle/frequency and behaves as a controlled voltage source behind impedance. Neither mode removes the physical current and energy limits of the converter.

### 2. Why pair a BESS with a data-centre campus model?
**Answer:** A BESS can exchange active power to buffer load and frequency disturbances and reactive power to support voltage. The relevant performance depends on network strength, converter current limits, battery power/SOC, fault location and load response; a battery's energy rating alone does not determine fault ride-through.

### 3. Explain P–f and Q–V droop control.
**Answer:** The simplified laws are \(\omega^*=\omega_0-m_p(P-P^*)\) and \(V^*=V_0-n_q(Q-Q^*)\). The slopes determine how frequency and voltage references change with active and reactive power error. In this project they are model/controller parameters, not grid-code prescriptions.

### 4. How does a virtual synchronous machine differ from droop control?
**Answer:** A VSM adds a dynamic internal frequency/angle state, often using a swing-equation-like relationship such as \(J_v\dot\omega=P_m-P_e-D_v(\omega-\omega_0)\). Droop can be implemented algebraically or with filtering. Virtual inertia shapes transient response but is not physical stored kinetic energy and cannot override BESS or semiconductor limits.

### 5. What does virtual impedance do during a fault?
**Answer:** It modifies the converter's internal voltage command according to current, e.g. \(V_t=V^*-Z_v I\). Increasing virtual impedance can reduce current and shape voltage-source behavior, but also increases voltage drop and changes stability. The project used an assumed, simplified adaptive impedance; it did not complete a general small-signal or grid-code proof.

### 6. Why is current limiting difficult in a grid-forming converter?
**Answer:** A grid-former is commanded as a voltage source. A severe sag creates a large voltage difference across the physical impedance, potentially producing current beyond semiconductor capability. A hard current clamp may protect devices but changes the converter's behavior and can disturb synchronism; limiter coordination and anti-windup must be tested with the network model.

### 7. What is the function of a UPS in an online double-conversion architecture?
**Answer:** An online UPS rectifies incoming AC to a DC link and synthesizes regulated AC for critical loads. A battery/DC-DC path supports the DC link during input disturbances. The battery current, stored energy, inverter capacity and transfer/control behavior bound support duration and load capability.

### 8. How is DC-link voltage related to stored energy?
**Answer:** Capacitor energy is \(E_{dc}=\tfrac12 C_{dc}V_{dc}^2\). For a fixed voltage, changing capacitance changes stored energy linearly. This makes configuration context important: the UPS model's 20 mF at 750 V stores 5.625 kJ, while the separate BESS model's 60 mF at 1,250 V stores 46.875 kJ. These are different converter systems; the UPS result uses only its executed 20 mF value.

## Models, signals and controls

### 9. What is the battery SOC equation used conceptually?
**Answer:** Coulomb counting has the form \(\dot{SOC}=-I/(3600Q_{Ah})\) for current in amperes and capacity in ampere-hours when positive current means discharge. The sign convention matters. The project uses an equivalent battery model and SOC/current/power guards; it does not model cell chemistry, thermal gradients, aging or imbalance.

### 10. What is the difference between PCC voltage and campus LV voltage?
**Answer:** The PCC is the grid interconnection measurement point; campus LV is a downstream service bus behind transformer and feeder impedances. They can experience different voltage magnitudes and recovery times. A threshold defined at one point cannot be evaluated from a trace at another.

### 11. Why distinguish a campus bus from the UPS output bus?
**Answer:** A UPS can maintain its own output while its AC input or upstream campus voltage is low. Module output continuity therefore does not prove upstream campus voltage compliance. The Phase 3.1 PLECS bench has an UPS output measurement but no campus LV node.

### 12. Why use averaged and switching converter models?
**Answer:** Averaged models suppress carrier switching detail and are useful for longer system-level studies. Switching models resolve PWM and waveform distortion over shorter intervals at higher computational cost. Agreement should be assessed for matched boundary conditions and quantities, with switching models used where switching behavior matters.

### 13. Why can a Simulink solver step change fail to refine a PLECS electrical model?
**Answer:** A co-simulation or imported PLECS block may update electrical states at its own discrete interval. Changing the Simulink solver step alone can leave those states unchanged. The earlier identical 5 and 2.5 µs traces occurred because the PLECS update remained at 10 µs; Phase 3.1 changed and logged the PLECS update interval itself.

### 14. What does numerical convergence establish here?
**Answer:** It shows that selected computed outputs stay within predeclared differences as the PLECS electrical update is refined from 10 to 5 to 2.5 µs for one 120 ms module scenario. It does not show model accuracy, hardware agreement, or convergence for every campus topology, fault, or long-duration case.

### 15. What is THD and how was it computed?
**Answer:** Harmonic THD is the RMS sum of selected harmonic components divided by the fundamental RMS, multiplied by 100%. The project computes harmonics 2–50 from one coherent 20 ms, 50 Hz phase-voltage window with 8,000 samples at about 400 kHz. This yields 2.871%, 2.943% and 2.824% in one synthetic switching-module case; the 5% value is an internal project target, not a compliance limit.

### 16. Why did the earlier 4.459% number change?
**Answer:** It was a time-domain broadband residual-RMS proxy, not the harmonic sum from an FFT. The later analysis explicitly sums 2nd–50th harmonic magnitudes. These metrics have different definitions and should not be presented as interchangeable THD results.

### 17. How do you check energy conservation in the UPS model?
**Answer:** Integrate energy crossing each measured port and account for changes in DC-link and LC stored energy, filter losses and inferred conversion losses. The remaining residual is reported and normalized to an energy reference. Because internal device losses are not separately measured, inferred loss is labeled a residual rather than a component-level efficiency measurement.

### 18. What is the reported switching DC-link energy residual?
**Answer:** It is 67.534 J, or 0.135016% of integrated absolute DC-port energy and 0.275241% of absolute external terminal input energy. The averaged model has a different trace and about 5.1 J residual. The two results are not directly interchangeable.

### 19. Why distinguish RMS current from peak current?
**Answer:** RMS current relates to heating and power calculations for periodic waveforms, while semiconductor trip logic often reacts to instantaneous or filtered peak current. A dq-vector magnitude, phase RMS, phase peak and positive-sequence phasor magnitude are different quantities. Cross-model comparisons require matching definitions and bases.

### 20. What is a per-unit quantity and how is base current computed?
**Answer:** Per unit normalizes a value by a declared base. For a three-phase system, \(I_{base}=S_{base}/(\sqrt3V_{LL,base})\) when power base and line-to-line RMS voltage base are used. In the Phase 2 audit the 60 MVA and 20 kV bases give about 1.732 kA RMS. Correct bases alone do not reconcile non-equivalent control models.

## Validation and engineering judgement

### 21. What is short-circuit ratio and why does it matter?
**Answer:** SCR is a simplified measure comparing grid short-circuit strength to converter rating. Lower SCR indicates a weaker grid and stronger interaction between converter controls and network impedance. It is not a full stability metric, especially for multiple converters, unbalanced faults or frequency-dependent impedance.

### 22. Is the project's 0.70 pu for 20 ms requirement a universal grid-code rule?
**Answer:** No. In this project it is an inherited engineering screen applied at the campus LV point. It is kept unchanged for comparisons but should not be represented as a universal European or global requirement. Actual equipment ride-through and connection requirements must be set by applicable standards, contracts and site studies.

### 23. Why is one 50 Hz cycle not automatically enough fault-clearing margin for 20 ms?
**Answer:** One 50 Hz cycle is 20 ms, leaving no margin for detection, relay decision, breaker opening/current interruption, measurement-window delay or downstream voltage recovery. The fault-on duration and post-fault recovery must be measured separately at the defined bus.

### 24. How do fault-on voltage and post-fault recovery differ?
**Answer:** Fault-on voltage describes the network while the fault impedance is connected and converter currents may be saturated. Post-fault recovery begins after clearing/isolation. A fast recovery does not erase a prolonged fault-on undervoltage if the acceptance criterion counts time below threshold during the fault.

### 25. Are the data-centre load profiles measured AI workloads?
**Answer:** No. The load steps and campus demand trajectories are synthetic deterministic model inputs. They make test cases repeatable but do not represent measured GPU traces, a specific facility or a calibrated workload distribution.

### 26. Why are there 24 and 79 failure counts?
**Answer:** They belong to different evidence records. The 24 are Phase 2.1 failure records retained into Phase 3.1. The separate Phase 2.2/Phase 2.3 campaign has 79 failed check rows: 76 campus LV undervoltage rows and three coordinated island-reclosure checks. The 79 are check rows, not 79 distinct original Phase 2.1 cases.

### 27. Did the PLECS UPS sag campaign fix the campus undervoltage failures?
**Answer:** No. It verifies the standalone module response. It has no campus LV node or electrically coupled PLECS campus network, so it cannot pass a campus LV voltage check or verify upstream interactions. The earlier campus failures remain unresolved.

### 28. Did the UPS model fully validate AC current limiting?
**Answer:** No. It logs phase current and a hard-trip threshold, but the campaign does not model/log a continuous AC inverter-current clamp or saturation status. A measured phase peak below the hard trip only shows that the trip threshold was not crossed in the case; it does not prove continuous current limiting.

### 29. Why must the two DC-link capacitance values be kept in separate contexts?
**Answer:** The Phase 3.1 UPS C-script uses 20 mF at a 750 V DC reference. The separate Phase 2 BESS module uses 60 mF at 1,250 V. They are distinct configurations, so this is not a direct same-module conflict. Both values are engineering assumptions; the UPS capacitor-bank sizing still needs a vendor or design specification.

### 30. What conclusion can you responsibly defend in an interview?
**Answer:** The project is a simulation-based control and validation study with repeatable numerical refinement and module-level disturbance results, accompanied by explicit unresolved failures. It supports a portfolio presentation and requirements/interface work. It does not support a claim of hardware validation, grid-code compliance, or validated campus resilience, and Phase 4 deployment-oriented work remains no-go until the open gates are closed.
