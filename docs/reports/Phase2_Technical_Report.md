# European 50 Hz grid-forming BESS for resilient AI data centre operation

> **Current validation is Phase 2 v0.3.1.** This document preserves the original v0.3 design and baseline report. For the corrected campus results, terminal-power governor, 22 Hz tuning, targeted island/reclose time-step refinement, current failed-check table and reproduction steps, use the [v0.3.1 campus correction report](Phase2_Campus_Failure_Correction_v0.3.1.md). The original v0.3 project and ZIP are preserved separately.

**Phase 2 v0.3 · Isaac Oguns · Electrical and Control Engineer**

## Study objective and architecture

This study compares grid-following current control, grid-forming droop and a virtual synchronous machine on an illustrative 50 MW data centre. It carries the independently recomputed Phase 1 load relationship into a new 50 Hz network and treats the printed Equation 19 relationship as an explicit sensitivity. It separates campus operation, module electrical transients and independent implementation checks so each claim has a defined simulation boundary.

```mermaid
flowchart LR
  A["110 kV / 50 Hz utility and interface transformer equivalent"] --> B["20 kV campus PCC and grid breaker"]
  B --> C["20/0.4 kV service transformer and critical/noncritical ZIP loads"]
  C --> D["Synthetic compute and cooling demand"]
  E["100 MWh BESS with SOC and battery limits"] --> F["DC link"] --> G["60 MVA modular bidirectional VSC and coupling L"]
  G --> H["0.66/20 kV PCS transformer interfaces"] --> B
  I["GFL PLL, GFM droop or VSM"] --> J["Voltage/current regulation, limiting and supervision"] --> G
  B --> I
  K["Native PLECS switched and averaged 3.75 MVA module"] --- G
  M["Native Simulink module and campus audit"] --- J
```

Campus power and converter power use the 60 MVA base, and AC voltages use RMS quantities normalized on their local line-to-line voltage bases. Positive converter P represents AC discharge. The 400 V load-side voltage is a separate observable from the 20 kV PCC and 660 V converter AC voltage. The [design basis](../audit/phase3_1_research/European_Design_Basis.md) and [parameter register](../../data/parameters/European_Parameter_Register.csv) document the provenance, assumptions and physical/per-unit conversions.

## European design calculations

The independently scaled load is 50.000 MW and 10.153 MVAr at 1 pu. The competing printed relation implies 82.305 MW and 13.537 MVAr at the same nominal campus scheduling point. Scaling the published pair by 50/250 preserves its mathematical discrepancy. The published trace is a stress sensitivity, and its implied power is distinguishable from the electrical demand actually scheduled. The 7.5 mH historical reactor gives 0.35343 pu on the new 20 kV/60 MVA base. Preserving its old per-unit reactance gives 5.041 mH at 50 Hz on that new base. These reactor comparisons remain separate from the 65 µH module coupling filter.

At 3.125 MW per module, 0.98 lagging PF, and 660 V terminal RMS, the calculated fundamental command is 706.67 V line-to-line RMS including the ideal series filter and leakage drop. The min–max PWM ceiling is 883.88 V at 1,250 V DC and 707.11 V at the assumed 1,000 V DC low threshold. The calculation leaves approximately **0.44 V** at the low threshold before tolerances, dead time or dynamic modulation demand. The 0.06 F DC-link capacitor stores 46.875 kJ at 1,250 V. A 1 ms full-rated power mismatch draws the ideal voltage down by 42.39 V. Those calculations motivate monitoring and derating work before procurement. [Executed design calculations](../../data/validation/phase3/Design_Calculations.csv) · [Design checks](../../data/validation/phase3/Design_Checks.csv)

## Averaged campus equations and controller design

The converter injects a positive-sequence current envelope. The grid and the service transformer/load are solved as a complex RMS network at each control step. A 3-phase fault uses a diagonal shunt. A B–C fault uses the phase admittance $[0,1,-1]^T[0,1,-1]/Z_f$ transformed to the positive/negative-sequence basis. It creates a negative-sequence bus voltage and phase current, while the three-wire approximation excludes zero sequence. Negative-sequence PCC voltage reduces available positive-sequence modulation headroom. Balanced and unbalanced scenario metrics keep the minimum phase RMS distinct from positive-sequence magnitude. The averaged network may show instantaneous phasor changes at fault application or breaker opening.

The campus model uses a PCC-aligned current reference circle. The requested active current is capped by charge/discharge power and SOC headroom. In a voltage sag it allocates reactive current first, then clips the other axis to $\sqrt{I_{\max}^2-i_q^2}$. Outside the sag region it allocates active current first. The 1.10 pu current circle constrains references and the distinct averaged trip monitors current above its hypothesized threshold. The switched module separately monitors instantaneous phase currents. Rated current and protection thresholds are independent quantities.

For **grid following**, a PCC angle PLL uses proportional and integral feedback with a bounded frequency command. The study tuning uses an 11 Hz natural frequency and 0.90 damping, with $K_p=2\zeta\omega_n$ and $K_i=\omega_n^2$. Anti-windup feeds the frequency-command difference back to the integral. Real and reactive setpoints become a current command using the tracked angle and voltage. Low bus voltage enables reactive support. Grid isolation disables this converter mode. A utility-side dead-bus permissive can allow re-energization when the utility is available.

For **grid-forming droop**, the averaged oscillator uses $f=f_0+f_0m_p(P^*-P_f)+f_{sync}$ with $m_p=0.025$ on the 60 MVA base. Voltage reference uses $E=E_0-m_qQ_f$ with $m_q=0.05$. For the **virtual synchronous machine**, use $2H\dot{\Delta f}=f_0(P^*-P_f)-D\epsilon_f-D_t(\epsilon_f-w_f)$ with $\epsilon_f=\Delta f-f_{sync}$ and $\tau_w\dot{w}_f=\epsilon_f-w_f$. The gains are $H=2.5$ s, $D=40$, $D_t=70$ and $\tau_w=0.16$ s. The washout damping modifies the transient while preserving the same steady droop. Both use filtered power feedback, the same modeled plant and current envelope, and the virtual drop $Z_v I$ with $Z_v=0.020+j0.045$ pu. Saturation-aware power-error attenuation in deep sags is an explicit study assumption.

The GFM voltage loop forms a complex current request from $E\angle\theta-(V+Z_vI)$. The 18 Hz design uses $k_{pv}=2\zeta_v\omega_v T_v$ and $k_{iv}=\omega_v^2T_v$, with shaping constant $T_v=0.008$ s and damping 0.85. The fixed voltage-error rotations are 68° connected and 14° islanded, chosen for the approximate complex current-to-voltage sensitivity in each operating mode. It includes a 20 ms current-reference tracking correction. The plant current follows $\dot i=(\omega_b/X_c)(u-V-(R_c+jX_c)i)$. The inner 180 Hz campus loop uses $(X_c/\omega_b)\omega_i$ and $R_c\omega_i$ for its PI gains, voltage and impedance feedforward, and 2 ms back-calculation on the saturated modulation command. The 250 Hz module design calculation uses the local physical L and R. These time scales serve separate studies. The series coupling filter has no LCL capacitor resonance. Physical resistance and virtual-impedance control influence the dynamic response.

GFM synchronization steers toward utility phase and requires voltage, frequency and phase mismatch within 0.10 pu, 0.15 Hz and 6° for 80 ms. The post-reclose dispatch blends with a 0.22 s time constant. A noncritical-load dwell guard monitors sustained low island voltage. The experiment begins energized and tests transition to island operation and return to utility supply. Restoring a de-energized campus from the BESS alone is a separate black-start study.

## Load, DC link and energy model

The campus demand has a critical computing component and an auxiliary/cooling component. Normal, peak, step-up and step-down scenarios use deterministic synthetic workloads. Critical computing takes 78% of initial demand and 93% of the programmed change with a 20 ms ramp. The remaining incremental auxiliary/cooling power approaches its target with a 1 s time constant. The critical and auxiliary impedance/current/constant-power fractions are 0.30/0.20/0.50 and 0.55/0.35/0.10. A 0.75 pu voltage knee limits the low-voltage current demand. The nonlinear element is the voltage-dependent demand law. Harmonic distortion requires actual phase-domain switching waveforms. Campus ZIP results cannot provide THD for the three supervisory controllers.

The DC link and first-order battery resistor/polarization model conserve electrical energy on their defined boundaries. The control model integrates module-equivalent current into SOC and applies charge/discharge guards. Operating energy not supplied to critical loads integrates scheduled critical demand minus served critical power, with each sample bounded between zero and the scheduled demand. It estimates service shortfall under the ZIP assumptions. It does not estimate rack UPS business continuity, thermal ride-through or restart time.

## Results and limitations

### Analytical design and independent converter verification

All 10 independent design checks passed. In the separate 50 Hz balanced island-source bolted-fault calculation, retaining the physical 7.5 mH reactor yields 0.345 pu optimistic LV voltage with the recomputed loads and 0.315 pu with the printed relationship. Reaching 0.70 pu LV would require 3.866 kA and 4.237 kA respectively, versus 1.905 kA available. The grid-infeed campus fault simulations use their own declared topology and boundary. The calculated island-source cases illustrate why fault-on voltage can remain below threshold until clearing even if the controller later recovers. At 50 Hz one cycle takes exactly 20 ms, so the benchmark provides zero time for post-clearance sag. [Fault bounds](../../data/validation/phase3/Design_50Hz_Analytical_Fault_Bounds.csv)

The separate native Simulink averaged VSC bench passed 64 checks. It independently simulates dq current, a DC-link and battery equivalent circuit, charge and discharge, and a sensor-injected overcurrent. At 50 µs and 25 µs, the maximum difference between their current envelopes was 0.009275 pu and the DC voltage difference was 0.394 V. In the injected trip case the controller latched and reduced current to 0.01594 pu by the final sample. The sensor injection checks functional logic in this bench. Commutation, gate inhibition and isolation behavior belong to the separate switching evidence. [Native VSC checks](../../data/validation/phase3/Phase2_Native_VSC_Checks.csv)

The native Simulink campus audit passed 27 checks on 45,603 samples at the 250 µs campus step. VSM line-to-line fault and island/reclosure cases and the droop battery-dispatch case supplied the boundaries. The native block equations independently recovered frequency within $2.14\times 10^{-14}$ Hz, converter current within $4.45\times 10^{-16}$ pu and DC-link voltage within $2.28\times 10^{-13}$ V. Cumulative critical unserved energy and SOC agreed to the stored numbers. Three controller loops and the campus network are evaluated in the separate MATLAB case study. [Native campus checks](../../data/validation/phase3/Phase2_Native_Campus_Checks.csv) · [Scope and model documentation](../../README.md)

### Utility loss and islanding

In the recomputed-load case the utility opens at 1.000 s, with return requested at 2.600 s. Grid following leaves the campus de-energized until the healthy-utility dead-bus permissive closes. A nadir reported only on valid positive-sequence samples does not describe that blackout. The frequency estimate is invalid below 0.15 pu and was invalid for about 1.600 s in this case.

| Recomputed load | First sustained crossing of 0.90 pu LV after opening | Critical energy unserved while isolated (kWh) | Utility breaker reclose (s) |
|---|---:|---:|---:|
| Grid following | On utility return | 15.752 | 2.600 |
| GFM droop | 35.5 ms | 0.581 | 3.033 |
| Virtual synchronous machine | 35.5 ms | 0.578 | 3.022 |

The two grid-forming controllers settle near 0.965 pu LV in the energized island and remain isolated after the first utility return request while synchronization converges. Their roughly 0.003 kWh difference in this case provides no meaningful basis to prefer VSM under the model uncertainty. With the larger printed shunt admittance, neither grid-forming variant sustains 0.90 pu LV or recloses by 4.6 s. The LV settles near 0.795 pu. The ZIP load can report delivered watts at unacceptable voltage, so the power-gap energy metric alone is insufficient to infer critical IT continuity. Separate load voltage tolerance and UPS hold-up behavior are required for that assessment.

### Fault-on versus post-clearance response

For all three controllers under the recomputed loads, the 100 ms three-phase fault reaches 0.6253 pu PCC and 0.6189 pu LV. The corresponding B–C fault reaches 0.5114 pu minimum phase PCC voltage and 0.5061 pu LV. VSM reaches 0.341 pu PCC negative sequence in that case. The printed shunts lower minimum LV voltage to 0.6082 and 0.5046 pu respectively. In all 12 controller/load/fault combinations the LV sag lasts 100 ms and exceeds the 20 ms reference. The first sampled post-clearance voltage exceeds 0.90 pu and meets the study's 50 ms hold criterion. Such a rapid recovery is conditional on the scheduled removal of a shunt in an RMS network. It does not erase the fault-on sag or establish switching transient behavior.

With scheduled three-phase fault removal at 16, 20 and 24 ms, the longest sag is respectively 16, 20 and 24 ms for every controller and both shunt configurations. The shorter cases demonstrate the arithmetic and modeled response, with 4 ms and zero margin respectively. All 24 ms cases fail. Actual margins require breaker, protection and voltage measurement timing and a phase-domain study.

### Campus benchmark and numerical validation

The averaged campus run completed 75 principal cases at 250 µs and 21 refinement cases at 125 µs. It passed 757 of 792 principal checks and 126 of 126 convergence checks. The largest refinement differences were 0.125 ms in sag duration, 0.0282 Hz in estimated frequency nadir and 0.00220 pu in converter current. PCC frequency is a filtered phase estimate, valid above a 0.15 pu positive-sequence magnitude. RoCoF uses a 100 ms difference across valid samples. Near a scheduled fault or opening, phasor-angle steps can dominate the frequency estimate and RoCoF. Those values describe the model measurement and are unsuitable as bulk-grid inertia measurements.

| Retained campus failures | Count | Study interpretation |
|---|---:|---|
| LV below 0.70 pu for more than 20 ms | 24 | Both long 100 ms fault types, 24 ms clearing and the tested external sag conditions exceed the screen in the relevant cases. |
| Battery terminal power above 50 MW plus the 0.01 MW numerical allowance | 9 | Failures occur in GFM runs. The largest magnitude is 51.458 MW in droop battery dispatch. The AC command limiter cannot ensure the same terminal bound through the DC link, converter losses and transient energy. |
| Supervised reclosure missing by the scenario end | 2 | Droop and VSM under the printed high-admittance configuration remain in the island. |

The 50 MW battery terminal check remains distinct from converter nameplate, the 1.10 pu current-reference cap and the 1.35 pu averaged RMS protection comparator. An engineering revision needs a DC-side battery power governor, explicit accounting of converter and filter losses, and transient energy verification with the hard limit applied at the battery terminals. It also needs measured load inputs, relay time budgets and realistic site voltage tolerance data before deployment. This release reports the nine exceedances under the original criterion.

Outside faults, in the SCR 2 load-increase test GFL, droop and VSM give LV minima of 0.8447, 0.8512 and 0.8512 pu and local estimated RoCoF peaks of 4.992, 2.187 and 2.151 Hz/s. In the prescribed frequency-dip test the nadirs are 49.350, 49.295 and 49.350 Hz. These two cases illustrate why controller ranking depends on the disturbance and selected metric. [All campus metrics](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate) · [Convergence checks](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate) · [Raw campus MAT data](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

### Native PLECS module switching and protection

The 3.75 MVA module bench was exercised with a 50 Hz source, a 660 V/20 kV transformer interface, 8 kHz switching, a 60 mF DC link and a 5,000 Ah battery equivalent. The averaged model uses a 12.5 µs step. The switching bridge uses matched fixed-step runs at 5 µs and 2.5 µs, corresponding to 25 and 50 samples per switching period. PLECS's discrete state-space mode was selected because its continuous state-space configuration contains non-sampled zero crossings that cannot be handled by the fixed-step Simulink solver. PLECS documents the discrete circuit solver and C-Script sampling behavior in its [5.0 solver reference](https://docs.plexim.com/plecs/5.0/how-plecs-works/) and [C-Script reference](https://docs.plexim.com/plecs/5.0/c-scripts/).

The initial 0.06 pu, 40 ms source-sag trial failed three protection checks: no hard-sag latch, so gate-inhibit and breaker-command results were undefined. The underlying controller only tripped on instantaneous phase current above 1.55 pu or DC-link voltage outside its 1,000–1,450 V limits. Its 1.10 pu current-reference ceiling limits the commanded $d$-axis current; it is not a clamp on measured switching current. In the failed run, peak phase current was 5.168 kA (1.114 pu nominal phase peak and 1.013 times the 5.103 kA reference ceiling) but remained below the 7.191 kA instantaneous trip. The voltage sag itself was not a trip input.

The correction adds a synchronous-frame voltage pickup to two **isolated discrete switching copies only**: $\sqrt{v_d^2+v_q^2}<0.20$ pu for 2 ms. The 0.20 pu and 2 ms settings are explicit engineering assumptions selected for this module's deep-sag isolation study; they are not taken from a standard or claimed as grid-code settings. The original top-level averaged and continuous switching models were preserved. The matched averaged dispatch reference is not exposed to the severe-sag test, so its dispatch comparison is unaffected.

| Hard-sag observation | Original switching copy | Discrete copy with undervoltage pickup |
|---|---:|---:|
| Source voltage | 0.06 pu, 50–90 ms | 0.06 pu, 50–90 ms |
| Protection latch | Did not assert | 52.000 ms |
| Trip delay from sag onset | None | 2.000 ms (5 µs switching/controller step) |
| Maximum measured phase current | 5.168 kA | 0.896 kA |
| Gate command after latch | Not applicable; no latch | All six remain zero |
| Breaker-close command after latch | Remained enabled | Remains zero |
| DC-link range | 1,236.7–1,250.2 V | 1,249.0–1,250.2 V |

The revised maximum phase-current envelope is 82.66% lower in this simulated case. This is a result of early isolation in the idealized model, not an observed hardware reduction. The original failed checks are retained in the [pre-correction check table](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate) with the archived raw trace; the revised before/after figure and numerical table are [here](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate) and [here](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate).

For bidirectional dispatch, maximum fundamental-current difference between the averaged and 2.5 µs switching results was 1.088%, and 5 µs to 2.5 µs refinement changed fundamental current by at most 0.466%. The maximum DC capacitor/power ledger residual was 0.705%. Both switching charge and discharge power signs matched the battery terminal. The 2–50th harmonic current distortion is step-sensitive (the 2.5 µs cases report 1.336% discharge and 2.321% charge); the suite does not use this as a grid-quality acceptance result. Switching losses, device thermal limits, breaker arc behavior, source impedance uncertainty and hardware protections are not represented.

The original v0.3 report's combined summary was 998/1,033 passed and 35 failed. That count is preserved as the historical baseline. The v0.3.1 correction campaign supersedes it with 1,009/1,033 passed and 24 retained campus failures; use the [current correction report](Phase2_Campus_Failure_Correction_v0.3.1.md), [`Phase2_Validation_Summary.csv`](../../data/validation/phase3/Phase2_Validation_Summary.csv), [`Phase2_Failed_Checks.csv`](../../data/validation/phase3/Phase2_Failed_Checks.csv) and preserved [`Phase2_Failed_Checks_v0.3_Baseline.csv`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate). These are simulation and analytical checks only; no experimental validation was performed.

**Warnings and failed attempts.** The first attempt to use fixed-step `ode4` with the original continuous-state PLECS circuit stopped at initialization because that circuit contains non-sampled zero crossings. The physical switching copies were changed to PLECS discrete state-space mode with the C-Script and Simulink fixed grid aligned; this is a solver-method change, not a change to the original electrical baseline. An initial run also emitted MATLAB's same-name model shadow warning because the baseline and isolated copies share a model name. The runner now removes the project model folder from the MATLAB search path while it loads an explicit full path and then restores it; a manual isolated-path load check showed the warning no longer appeared. The original top-level averaged and switching model SHA-256 values remain unchanged. MATLAB emitted a non-fatal vectorized-content advisory while exporting the dense switching figure; the PNG was visually inspected and the PDF passed the one-page, unencrypted structural checks.

