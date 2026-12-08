# Phase 3.1 Beginner Learning Guide

## 1. What problem is the project studying?

A data centre uses many power-electronic loads. The utility supplies a campus through transformers and feeders. A battery energy-storage system (BESS) can exchange power with the campus grid. Critical servers and control systems may also be supplied through an online double-conversion UPS. The engineering questions are:

- Can the campus power source support frequency and voltage during a disturbance?
- Can a UPS keep its own critical output energized when its input voltage falls?
- Do current, power, state-of-charge (SOC), DC-link voltage, and protection limits remain respected?
- Are the simulated results stable when the electrical model time step is reduced?
- Do the saved records actually measure the bus used by an acceptance criterion?

The final question matters: a UPS-module output is not the campus LV bus. A passing module test cannot establish the campus voltage criterion unless the UPS is electrically integrated into that campus model and both measurement points are logged.

This project contains two simulation environments. Phase 2 models the campus network and grid-forming BESS. Phase 3 models an online UPS module in PLECS with a synthetic critical-load profile. Their results are kept separate.

## 2. Important electrical quantities

- **Voltage:** potential difference, in volts (V). A 400 V three-phase system usually refers to line-to-line RMS voltage.
- **Current:** charge flow, in amperes (A). AC current is often reported as RMS; semiconductor protection may use instantaneous peak current.
- **Active power (P):** average energy transfer, in watts (W). (P=VI) for DC and (P=\sum_k v_k i_k) instantaneously for a three-phase sampled waveform.
- **Reactive power (Q):** oscillating exchange between source and magnetic/electric fields, in var. It affects AC voltage and current without equal net energy transfer over a cycle.
- **Frequency (f):** AC cycles per second, in hertz (Hz). Europe’s nominal frequency is 50 Hz in this project model.
- **State of charge:** stored battery charge normalized to the modeled usable capacity, usually represented from 0 to 1 or 0–100%.
- **Per unit (pu):** a normalized value divided by a chosen nominal value. For example, 0.70 pu of a 400 V line-to-line base is 280 V.

Three-phase line-to-line and phase-to-neutral RMS are related for a balanced star system by (V_{LL}=\sqrt3 V_{ph}). The relationship must not be used blindly for unbalanced fault measurements; report individual phase and line-to-line values when the waveform is unbalanced.

## 3. Why data-centre loads are a control challenge

Servers, GPU accelerators, power supplies, pumps and chillers all use power electronics. A compute workload can increase electrical demand quickly. A synthetic profile in the UPS model starts at 200 kW and steps to 247.5 kW at 80 ms. It is an intentionally repeatable test input, not a measured facility load.

There are two different protection objectives:

1. A campus bus should remain within a specified voltage/frequency envelope.
2. Critical loads can be supplied from a separate UPS output while the upstream AC input is disturbed.

The second objective can be achieved locally without fixing the first. That is why the Phase 3.1 campus checks stay “not evaluated” for the UPS-only cases.

## 4. Grid-following and grid-forming controls

### 4.1 Grid-following (GFL)

A grid-following converter measures an existing grid voltage and synchronizes its current to that voltage, commonly through a phase-locked loop. It can control injected active and reactive current while the grid voltage reference is healthy. During a deep weak-grid sag or island, its reference becomes poor or disappears. A GFL converter does not automatically create a stable AC voltage simply because it has a battery.

### 4.2 Droop grid-forming control

Droop control emulates the way synchronous generators share power. A simplified active-power/frequency law is

\[
\omega^*=\omega_0-m_p(P-P^*),
\]

where (omega_0=2\pi f_0), (P^*) is the power set point and (m_p) sets the frequency change per watt. A voltage/reactive-power law is

\[
V^*=V_0-n_q(Q-Q^*).
\]

The droop slopes are engineering choices. A larger slope gives more frequency/voltage response per power change but can increase deviations and interaction. Current limits still apply; droop does not create unlimited fault current.

### 4.3 Virtual synchronous machine (VSM)

A VSM adds an internal angle (δ) and a virtual swing equation:

\[
\dot\delta=\omega-\omega_g,\qquad
J_v\dot\omega=P_m-P_e-D_v(\omega-\omega_0).
\]

Here (J_v) is virtual inertia and (D_v) is damping. The equations shape the transient response; they do not represent a physical rotating mass in the converter. The battery, converter and current limiter still determine the available energy and current.

### 4.4 Virtual impedance and current saturation

An inverter can form a voltage command behind a virtual impedance (Z_v=R_v+jX_v). In a simple phasor view,

\[
\underline V_{terminal}=\underline V^*-Z_v\underline I.
\]

This can damp power sharing and limit current rise, but it also creates voltage drop. When requested current exceeds the limit, the controller saturates its reference. Reactive-current priority can support voltage first, while active power is curtailed. The current limit is an equipment constraint; it cannot be removed to force a desired voltage result.

## 5. Online double-conversion UPS

The PLECS UPS module has the energy path:

```text
Utility AC -> rectifier -> DC link -> inverter -> LC filter -> critical AC load
                                  ^
                                  |
                          battery + DC/DC
```

The inverter synthesizes a regulated output from the DC link. If the rectifier input sags, the battery converter supplies the DC link. The output can remain close to nominal while battery current rises. Limits eventually matter: converter current, battery current/power, available SOC and stored battery energy determine how long the service can continue.

This Phase 3.1 model is a 250 kVA module. Its rectifier and battery DC/DC are averaged; the comparison model can switch the three-phase inverter at 16 kHz. The model’s PLECS circuit update is refined at 10, 5 and 2.5 µs; the controller sample remains 20 µs.

## 6. UPS and battery equations

### 6.1 DC-link energy

A capacitor stores

\[
E_{dc}=\frac12 C_{dc}V_{dc}^2.
\]

The DC-link voltage changes when the rectifier, battery and inverter currents do not balance:

\[
C_{dc}V_{dc}\frac{dV_{dc}}{dt}
=V_{dc}(I_{rect}+I_{bat}-I_{inv})-P_{loss}.
\]

Signs depend on the port convention. In this project positive battery current means discharge, into the DC link. Therefore battery terminal power is (P_{bat}=V_{bat}I_{bat}), positive when energy leaves the battery and enters the UPS.

### 6.2 Battery equivalent circuit

The pack is approximated by open-circuit voltage and a series resistance plus polarization branch. A common first-order Thevenin form is

\[
V_{bat}=V_{oc}(SOC)-I_{bat}R_0-V_p,\qquad
\dot V_p=-\frac{V_p}{R_1C_1}+\frac{I_{bat}}{C_1}.
\]

The charge state evolves approximately as

\[
\dot{SOC}=-\frac{I_{bat}}{3600Q_{Ah}},
\]

when current is in amperes and capacity is in ampere-hours. Positive discharge current reduces SOC. The source code applies configured SOC, current and power guards. This model is useful for short control tests, but it does not represent cell temperature, imbalance, aging, chemistry-specific safety limits or detailed electrochemistry.

### 6.3 Current and power limits

The Phase 3.1 UPS module uses assumed limits of +450 A / 300 kW discharge and 60 A / 25 kW charge. Both current and power must be checked because the battery voltage changes with SOC and current. The maximum AC phase-current hard-trip threshold is 790.981 A peak in this configuration. It is compared to measured phase current, not just a current reference. The model does **not** implement a continuous AC phase-current clamp or log a current-saturation flag. A current peak below the hard-trip threshold therefore shows only that no trip threshold was crossed; it does not prove that a continuous converter current-limiter function was exercised.

## 7. Output LC filter

An LC filter reduces inverter switching ripple at the load terminals. Per phase, a simplified model is

\[
L\frac{di_L}{dt}=v_{inv}-v_o-R_Li_L,\qquad
C\frac{dv_o}{dt}=i_L-i_{load}.
\]

The validated model variant identifies a 250 µH series inductance, 22 µF filter capacitance and damping network. The resistor loss is approximated by (P_R=R\sum i_k^2). The stored energy is

\[
E_{LC}=\frac12 L\sum_{k=a,b,c}i_{L,k}^2+
\frac12 C\sum_{k=a,b,c}v_{o,k}^2.
\]

In the trace-based balance, output current is used as the available filter-inductor current proxy. This approximation and any unmetered internal converter loss remain model limitations.

## 8. Fault duration and voltage metrics

The sag is applied from 40 ms to 40 ms plus the selected duration. At 50 Hz, one cycle lasts

\[
T=\frac1f=\frac1{50}=20\text{ ms}.
\]

The inherited project uses a 0.70 pu / 20 ms screen at the **campus LV bus**. It is a project acceptance criterion, not a universal grid-code limit. During a fault, voltage can remain low because the fault impedance draws current and the converter has a finite current envelope. After the fault clears, the source voltage can recover rapidly. Those are different measurements: a fast post-fault recovery does not erase the fault-on time below threshold.

For the UPS output, Phase 3.1 uses a trailing one-cycle RMS estimate. If the three-phase output is balanced,

\[
V_{LL,rms}\approx\sqrt3\,V_{ph,rms}.
\]

The 15 UPS cases keep the module output near 400 V line-to-line despite the tested input sag. The campus LV bus is not present in these runs, so campus criterion results are “not evaluated.”

## 9. Energy conservation and loss accounting

For a DC node, integrating current balance gives

\[
E_{rect,dc}+E_{bat,dc}-E_{inv,dc}-\Delta E_{dc}=E_{dc,res}.
\]

To audit the complete module, include AC input energy, battery terminal energy, AC load energy, filter copper loss, capacitor and LC stored-energy changes, plus conversion losses. Losses inferred as terminal-energy differences are labeled **residual losses** because the model does not expose every internal device loss separately.

The switching trace replay yields 67.534 J DC-link residual. This is 0.135016% of integrated absolute DC-port energy and 0.275241% when normalized to absolute grid-plus-battery input energy for the full ledger. The averaged model is a different variant and produces about 5.1 J residual. The distinct numbers are not contradictory because switching and averaged runs are different traces and their internal port energy is different.

The Phase 3.1 UPS C-script uses 20 mF at a 750 V reference. The separate Phase 2 BESS module uses 60 mF at 1,250 V. They are different converter configurations, not a direct same-module conflict. From E = 1/2 C V^2, the modeled nominal stored energies are 5.625 kJ for the UPS and 46.875 kJ for the BESS module. Both capacitances are engineering assumptions; vendor capacitor-bank evidence is still needed for a design claim.

## 10. Fourier analysis and THD

For a periodic phase voltage with fundamental RMS (V_1) and harmonic RMS components (V_h),

\[
\mathrm{THD}_{2:50}=100\frac{\sqrt{V_2^2+V_3^2+\cdots+V_{50}^2}}{V_1}.
\]

The switching output is sampled every 2.5 µs, or about 400 kHz. The selected interval 100–120 ms contains one exact 50 Hz cycle and 8,000 samples, so frequency bins are 50 Hz apart. The DC mean is removed, there is no window function, and harmonics 2 through 50 are used. The result is phase A 2.871%, phase B 2.943%, phase C 2.824%.

The earlier 4.459% number comes from total-RMS minus fundamental-RMS in the time domain. That captures broad residual content but is not the same as summing FFT harmonics 2–50. The 5% threshold is an internal project target only; the result is not an IEC-style instrument result or compliance claim.

## 11. Why solver refinement matters

The PLECS Discrete State-Space model has its own circuit-update interval. Changing a Simulink solver step does not guarantee that the electrical states in an imported PLECS block update more often. In Phase 3 v0.4.1, the 5 and 2.5 µs attempts both kept PLECS at 10 µs and produced identical traces. Phase 3.1 changed the PLECS update itself to 10, 5 and 2.5 µs while keeping the 20 µs control sample and other physical values fixed.

Before seeing the outcomes, the project set limits for changes in voltage, current, power, energy, distortion proxy and DC-link residual. The 53 comparisons pass those limits. This establishes numerical stability only for the executed short module scenario; it does not establish model accuracy or validation against hardware.

## 12. What the 15 sag cases show

| Quantity | Observed in the module campaign | Engineering interpretation |
|---|---:|---|
| Module critical output minimum | 0.998253 pu | Output remains close to nominal in the tested module model |
| Output under 0.70 pu | 0 ms | UPS module output does not cross the screen |
| Battery discharge peak | 373.759 A / 258.612 kW | Below assumed 450 A / 300 kW limits |
| Battery charge peak | 35.678 A / 25 kW | Current below 60 A; 25 kW power cap is active |
| DC-link range | 748.838–757.531 V | Within the 560–880 V modeled range |
| SOC | 79.9838–80.0005% | Small change during short tests from initial 80% |
| Phase current peak | 513.988 A | Below the assumed 790.981 A trip threshold |
| Continuous inverter current saturation | Not evaluated | No continuous AC current clamp or saturation signal is modeled/logged |
| Campus LV requirement | Not evaluated | No campus LV bus in the UPS module model |

Longer outages, lower/high SOC, other load profiles, thermal limits and physical UPS transfer are not implied by this short event matrix.

## 13. The 24 Phase 2 failures

The original 24 rows remain. There are three 130 ms external sags; six 100 ms three-phase faults; six 100 ms line-to-line faults; two published-load island reclose inhibits; one weak-grid GFL current-saturation case; and six 24 ms fault cases. Root causes range from sustained fault-on voltage depression and limited converter current to a synchronism supervisor intentionally preventing an unsafe close. Every row appears in the [Phase 3.1 investigation matrix](../../data/validation/phase3_1/Phase31_Phase2_Failure_Investigation_Matrix.csv).

The UPS module does not resolve any row at campus level because the connection between UPS output and campus LV bus is absent. A safe reclose inhibit is not fixed by bypassing its voltage/frequency/phase-angle permissive. Reconcile load, shed noncritical demand, restore the island, and then resynchronize.

## 14. How to reproduce the Phase 3.1 evidence

1. Use MATLAB R2024b, Simulink, PLECS Blockset and an active PLECS license.
2. Open the Phase 3.1 root and add `06_Phase3_MATLAB` to the path.
3. Use `phase31_run_convergence.m` followed by `phase31_compare_convergence.m`.
4. Use `phase31_run_extended_sag_matrix.m`; case checkpoints allow resume.
5. Run `phase31_analyze_extended_sag_matrix.m` and `phase31_summarize_extended_sag_campaign.m`.
6. Run `phase31_fft_power_quality.m`, `phase31_switching_energy_ledger.m`, and `phase31_build_phase2_failure_matrix.m` for saved-trace analysis.

No Parallel Computing Toolbox is needed. Runs use MATLAB/Simulink/PLECS only. Preserve the v0.4.1 baseline and copy the Phase 3.1 directory before deliberately replacing any Phase 3.1 campaign output.

## 15. Phase 4 readiness

Phase 3.1 is adequate to support **requirements and interface design** for a later intelligent energy-management phase. It is not a site-ready or campus-resilience approval. Before full Phase 4 implementation, establish the UPS capacitor-bank sizing basis and create an integrated campus LV + UPS simulation that logs PCC/LV/UPS buses together, define an autonomy duration and critical-load envelope, and preserve/resolve the 24 original campus failure dispositions. No AI controller or Phase 4 implementation is included here.

## 16. Glossary

- **BESS:** Battery energy-storage system.
- **GFL:** Grid-following converter control.
- **GFM:** Grid-forming converter control.
- **LV/PCC:** Low-voltage campus bus / point of common coupling.
- **PLL:** Phase-locked loop used to estimate grid phase and frequency.
- **THD:** Total harmonic distortion relative to the fundamental component.
- **UPS:** Uninterruptible power supply.
- **VSM:** Virtual synchronous machine control.
- **pu:** Per-unit normalized value.

## 17. Supporting project records

- [Phase 3.1 engineering validation report](../reports/Phase3_1_Numerical_Verification_Report.md)
- [Phase 3.1 parameter audit](../../data/validation/phase3_1/Phase31_Parameter_Source_Audit.csv)
- [Convergence results](../../data/validation/phase3_1/Phase31_Convergence_Comparison.csv)
- [Extended disturbance metrics](../../data/validation/phase3_1/Phase31_Extended_Disturbance_Metrics.csv)
- [FFT results](../../data/validation/phase3_1/Phase31_FFT_THD_Results.csv)
- [Switching energy ledger](../../data/validation/phase3_1/Phase31_Switching_Energy_Ledger.csv)

