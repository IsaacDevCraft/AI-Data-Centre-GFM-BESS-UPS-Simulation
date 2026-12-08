# Phase 3.2 v0.3 — Design Basis and Parameter Reconciliation

**Author:** Isaac Oguns  
**Evidence status:** analytical design basis; not yet a simulation result

## 1. Model boundary

The development model is a balanced positive-sequence three-phase equivalent at 50 Hz. The power level is scaled by 1/16 to represent one equivalent slice of the existing 16-module architecture. This preserves voltage, frequency, per-unit impedance, rated current in per unit, energy-to-power ratio, and the campus fault locations. It does not represent module-to-module circulating current, unequal load sharing, transformer inrush, harmonics from the full campus, protection-coordination delays, or hardware behavior.

The single-slice powers are derived from the existing 50 MW / 60 MVA campus and 16-module registers. The UPS bench remains a distinct system: its 250 kVA switching results are not represented as full-campus results. An aggregate 3 MVA UPS module is used only after explicit scaling of the bench's assumed DC-link and output-filter energy/impedance, as listed below.

## 2. Governing equations

The balanced utility source is represented by a 20 kV line-to-line RMS sinusoidal source behind a per-phase Thevenin impedance. The design SCR is

SCR = S_sc / S_base,   |Z_th,pu| = 1 / SCR,   X/R = 10.

On the 3.75 MVA slice base and 20 kV line-to-line base,

Z_base = V_LL^2 / S_base = 106.6667 ohm,
|Z_th| = Z_base / SCR = 10.6667 ohm at SCR = 10,
R_th = |Z_th| / sqrt(1 + (X/R)^2),
X_th = (X/R) R_th,   L_th = X_th / (2 pi 50).

For each three-phase transformer, the per-unit impedance is preserved on the corresponding scaled MVA base. Phase-domain series values are derived using Z_base = V_LL^2/S_base and L = X/(2 pi f).

The battery model uses an energy state and a first-order equivalent-circuit polarization state:

SOC_dot = -I_bat/(3600 Q_Ah),
V_bat = V_oc(SOC) - R_0 I_bat - V_pol,
V_pol_dot = -V_pol/tau + (R_1/tau) I_bat.

The DC-link balance is

C_dc V_dc V_dc_dot = P_rect,dc + P_bat,dc - P_inv,dc - P_loss.

The UPS online double-conversion boundary is

P_grid,rect = P_crit/(eta_rect eta_inv) + P_bat,charge/eta_rect

when the rectifier is within its current and apparent-power envelope. When the input current saturates or the utility breaker opens, the DC-link and battery equations determine the deficit; the inverter output is not imposed as an external voltage trace.

The GFM supervisory law is planned as P-f and Q-V droop with virtual impedance. In the synchronous frame,

omega = omega_0 + m_p (P_ref - P_f),
E = E_0 + n_q (Q_ref - Q_f) + E_support,
v_d* = E - R_v i_d + X_v i_q,
v_q* = -R_v i_q - X_v i_d.

The voltage command is saturated at the linear-modulation boundary. Current-reference saturation and measured-current trips are separate checks. Exact gains and limits must be implemented from the preserved Phase 2/3 parameter register and validated against the existing MATLAB/Simulink implementation before being accepted.

## 3. Reconciled parameters

| Quantity | Full campus | 1/16 equivalent | Classification and provenance |
|---|---:|---:|---|
| Frequency | 50 Hz | 50 Hz | Existing European parameter register |
| Campus PCC | 20 kV LL RMS | 20 kV LL RMS | Existing engineering assumption |
| Whole-campus peak load | 50 MW | 3.125 MW | Existing engineering assumption; load time series are synthetic |
| BESS active rating | 50 MW | 3.125 MW | Preserved Phase 2 design basis |
| BESS PCS rating | 60 MVA | 3.75 MVA | Preserved Phase 2 design basis; 16 x 3.75 MVA |
| BESS energy | 100 MWh | 6.25 MWh | Preserved Phase 2 design basis; 16 x 6.25 MWh |
| BESS DC voltage | 1,250 V | 1,250 V | Existing source-informed assumption |
| BESS DC-link capacitance | 0.96 F aggregate | 60 mF | 16 x 60 mF; preserved Phase 2 module value |
| BESS current reference ceiling | 1.10 pu RMS | 1.10 pu RMS | Preserved Phase 2 assumption |
| BESS averaged RMS trip | 1.35 pu RMS | 1.35 pu RMS | Preserved Phase 2 protection hypothesis |
| Grid strength | SCR 10 nominal; SCR 2 weak-grid case | Same SCR | Existing engineering assumptions |
| Grid X/R | 10 | 10 | Existing engineering assumption |
| Service transformer aggregate | 4 x 16 MVA = 64 MVA | 4 MVA equivalent | Existing concept, proportionally scaled |
| Service-transformer leakage | 0.05625 pu X on 60 MVA base; 0.006 pu R | Same pu values | Existing parameter register; positive sequence |
| UPS nominal rating | 48 MVA | 3 MVA | Existing Phase 3 design assumption; 16 x 3 MVA |
| UPS N-1 rating | 45 MVA | 2.8125 MVA | Calculated after one 3 MVA module is unavailable |
| UPS N-1 active power | 44.55 MW | 2.784375 MW | Calculated at assumed 0.99 pu rated PF |
| UPS battery energy | 11 MWh | 0.6875 MWh | Existing engineering assumption, divided by 16 |
| UPS DC-link voltage | Not specified for 48 MVA design | 750 V | Transferred from separate 250 kVA bench as an explicit assumption; not a vendor specification |
| UPS DC-link capacitance | Not specified for 48 MVA design | 0.24 F | Derived as 20 mF x (3 MVA/250 kVA), preserving DC stored-energy/power ratio |
| UPS battery capacity | Not specified | 916.6667 Ah | Derived from 0.6875 MWh / 750 V; nominal-energy convention |
| UPS battery R0 | Not specified | 1.6667 mOhm | Derived from 20 mOhm / 12 using the separate 250 kVA bench's equivalent-circuit assumption |
| UPS battery R1 | Not specified | 0.2500 mOhm | Derived from 3 mOhm / 12 using the separate 250 kVA bench's equivalent-circuit assumption |
| UPS battery polarization tau | Not specified | 0.10 s | Transferred from separate 250 kVA bench as an assumption |
| UPS output filter L | Not specified | 20.8333 uH/phase | Derived from 250 uH / 12 to preserve per-unit output-filter reactance |
| UPS output filter R | Not specified | 0.4167 mOhm/phase | Derived from 5 mOhm / 12 to preserve per-unit output-filter resistance |
| UPS rectifier/inverter efficiency | 0.985 each | 0.985 each | Existing engineering assumptions; not vendor efficiency maps |
| UPS charging power limit | Not specified for aggregate system | 0.300 MW | Derived from the 250 kVA bench hypothesis of 25 kW x 12; not a battery warranty limit |

No 48 MVA UPS DC-link value or battery resistance is claimed as published. The values above are explicitly transferred/scaled study assumptions for an averaged development model.

## 4. Synthetic loads

The total facility load is the existing 50 MW scenario, divided by 16. The critical UPS load is allocated as the existing calculated N-1 active rating, 44.55/16 = 2.784375 MW. The residual noncritical load is 5.45/16 = 0.340625 MW. This is a deliberately bounded synthetic allocation; it is not a measured site load. The GPU step is to be selected as a separately identified synthetic increment and included in the power envelope.

The 0.98 lagging load PF remains the transferred benchmark assumption. The UPS output's 0.99 PF is the separate Phase 3 aggregate design assumption.

## 5. Fault impedance derivation

Fault cases must be created with a finite impedance at the utility/PCC boundary, not by forcing the LV or critical-load voltage. For a Thevenin source Z_th = R_th + jX_th and a purely resistive fault impedance R_f, the pre-BESS voltage-divider estimate for residual magnitude alpha is

alpha = R_f / sqrt((R_th + R_f)^2 + X_th^2).

The positive solution is used only to initialize the fault sweep. The PLECS-measured residual voltage, including BESS injection, service-transformer impedance, and UPS rectifier behavior, is the authoritative result.

## 6. Acceptance checks to apply before reporting

1. Simulation reaches stop time and all logged states are finite.
2. Critical-load fundamental RMS voltage, measured at the UPS inverter output, is reported independently from the campus LV bus.
3. Campus LV undervoltage duration is measured at the service-transformer secondary; the existing 0.70 pu / 20 ms screen is retained without adjustment.
4. BESS RMS current reference, RMS trip, battery current/power, SOC, and DC-link limits are checked separately.
5. UPS rectifier current, inverter current, battery current/power, SOC, and DC-link limits are checked against the scaled values above.
6. Measured load P/Q, utility P/Q, BESS P/Q, UPS input/output power, converter losses, and capacitor energy changes close the power/energy ledger within a predeclared numerical tolerance.
7. Fault clear time, UPS transition, recovery time, and post-fault energy are derived from native electrical measurements, not controller commands alone.
8. A 10/5/2.5 us solver/model-update refinement must change the actual PLECS update interval; the controller sampling periods remain fixed. Identical sample grids are not evidence of refinement.
9. MATLAB/Simulink comparison uses the same scaled system parameters and scenario, and compares time-domain waveforms at a common time vector.

Until these tests execute, the model remains an unvalidated development candidate.
