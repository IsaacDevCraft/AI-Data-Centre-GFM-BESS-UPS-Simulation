# Phase 2 v0.3.1 campus failure investigation and correction

**Isaac Oguns · Electrical and Control Engineer**  
**MATLAB R2024b · averaged MATLAB campus model · native Simulink audits**

## Release status and scope

This is a correction release in a separate project folder. The original Phase 2 v0.3 project, native models, results and ZIP remain preserved. The v0.3.1 work changes the campus battery-side governor, the GFM voltage-loop tuning and the integration step used for two island/reclose cases. It does not change the 50 MW battery rating, 60 MVA converter rating, 1.10 pu current-reference limit, sync window, fault durations or the 0.70 pu / 20 ms campus acceptance screen.

The 20 ms undervoltage duration is a **project acceptance benchmark** used to screen the simulated LV bus. This report does not attribute it to a grid code or claim European grid-code compliance. The studies are simulations and analytical model checks; no hardware or site measurements were performed.

## What the original 35 campus failures showed

The preserved v0.3 baseline had 35 failed rows in 792 MATLAB campus checks:

| v0.3 failure class | Failed rows | Original result | v0.3.1 result |
|---|---:|---|---|
| Battery terminal power above the 50 MW limit | 9 | AC dispatch cap did not enforce the DC battery-terminal bound | Corrected; no terminal-power excess in the rerun |
| LV below 0.70 pu for more than 20 ms | 24 | Voltage sag/fault duration screens failed | Two GFM CurrentSaturation rows now pass; 22 remain |
| Published Eq. 19 island reclosure inhibited | 2 | GFM Droop and VSM do not reclose | Retained; supervisor continues to inhibit closing |
| **Total** | **35** |  | **11 corrected; 24 retained** |

The row-by-row join of baseline and current values, causes, physical constraints, controller limitations and next actions is in [`Phase2_Campus_Failure_Investigation.csv`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate). The initial v0.3 failures remain in [`Phase2_Failed_Checks_v0.3_Baseline.csv`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate); the current failed rows are in [`Phase2_Failed_Checks.csv`](../../data/validation/phase3/Phase2_Failed_Checks.csv).

## Corrections and evidence

### Battery terminal power governor

The controller limited the AC active-power request to 50 MW, but validation checked battery terminal power. Those quantities differ because of converter/filter losses and DC-link energy exchange. The battery current was therefore clipped at the battery boundary using the mean terminal voltage, subject to SOC charge/discharge bounds:

$$
|P_{bat}| = |\bar V_{bat} I_{bat}| \leq 50\;\mathrm{MW}.
$$

After limiting current, the DC-link voltage and battery energy ledger are recomputed from the clipped current. The upstream AC power reference is conservatively derated by a rated conduction-loss reserve,

$$
P_{AC,lim}=\max\!\left(0,\;P_{bat,lim}-S_{base}R_c I_{max}^{2}\right),
$$

while the terminal-current clamp remains the final boundary. On the prior failing case audit, the worst battery-terminal power is 49.9999976 MW and the largest DC power-ledger residual is below $1.5\times10^{-12}$ MW. The original 50 MW rating and current limit were preserved. The native Simulink campus audit independently replays this limiter and now passes 27/27 checks. The measured before/after battery-power trace is in [`Phase2_Campus_Failure_Correction_Before_After.png`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate).

### GFM response under the CurrentSaturation case

The pre-correction GFM outer voltage loop used 18 Hz. Its sag-duration measurements were 22.25 ms for Droop and 21.50 ms for VSM, just above the project screen. The controller gains were recalculated from the existing second-order shaping law,

$$
K_{pv}=2\zeta_v\omega_vT_v,\qquad K_{iv}=\omega_v^2T_v,
$$

with $T_v=8$ ms and $\zeta_v=0.85$. A sensitivity run at 18, 20, 21 and 22 Hz selected 22 Hz: Droop and VSM sag durations are 12.75 and 12.25 ms. Peak current references remain at or below 1.10 pu. The 20 ms screen and converter rating were unchanged. This improvement is specific to the GFM controllers; the GFL deep-sag case still fails.

### Island/reclose numerical refinement

At 22 Hz, the original 250/125 µs island/reclose Droop and VSM comparisons differed in estimated frequency nadir by 0.75647 and 0.76566 Hz, above the 0.15 Hz convergence limit. This was a numerical sensitivity at the hybrid grid-island/reclose event, not evidence that the physical system had a 0.76 Hz frequency difference. A bandwidth/time-step sweep showed that at 125/62.5 µs the nadir differences fall to 0.001105 and 0.000965 Hz; the other five refinement metrics also meet their unchanged limits.

The v0.3.1 runner therefore uses 125 µs base and 62.5 µs refinement **only** for recomputed-load GFM Droop/VSM IslandReclose cases. Other campaign runs keep their existing steps. The original 250/125 µs failures are preserved in [`Phase2_Averaged_Convergence_22Hz_250us_PreRefinement.csv`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate) and archived checkpoints. The bandwidth sensitivity data are in [`Phase2_Campus_Bandwidth_Convergence_Sensitivity.csv`](../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate); the corrected full convergence suite passes 126/126.

### Native Simulink campus audit

The first native campus audit did not reproduce the new terminal-current limiter. As a result, BatteryDispatch Droop showed residual mismatches in SOC, DC-link voltage, battery current and terminal power. This was an audit-implementation mismatch, not a second plant result. The independent ledger now follows the exact current clipping, mean-voltage power bound, DC-link update and battery energy equations used by the corrected MATLAB plant. The corrected native campus audit passes 27/27 checks; the separate VSC bench remains 64/64.

The audit model name was made unique to this correction release to remove MATLAB's same-name model-shadow warning. Its scopes remain available in [`Phase2_Campus_Scope_Audit_v031.slx`](../../models/simulink/phase2/Phase2_Campus_Scope_Audit_v031.slx).

## Why 24 checks remain failed

| Retained case family | Rows | Current measurement | Interpretation and defensible next step |
|---|---:|---|---|
| External VoltageSag, three controllers | 3 | Source sag is 0.62 pu for 130 ms; PCC minimum 0.610 pu and LV minimum 0.604 pu. LV-below-0.70 duration is 130 ms for GFL, 104.75 ms for Droop and 104.50 ms for VSM. | The prescribed external disturbance persists far beyond 20 ms. GFM improves the local response but does not maintain the screen under the present source/current limits. Test stronger upstream support or separately sized ride-through hardware. |
| ThreePhaseFault, both load sets and three controllers | 6 | LV sag remains below 0.70 pu for the scheduled 100 ms fault. Recomputed minima are 0.6189 pu LV / 0.6253 pu PCC; published-load minima are 0.6082 pu LV / 0.6179 pu PCC. | This is fault-on voltage, not post-clearance recovery. The fault shunt remains connected for the entire 100 ms. Protection coordination and fault clearing must be improved or a separate ride-through path provided. |
| LineToLineFault, both load sets and three controllers | 6 | LV sag remains below 0.70 pu for the scheduled 100 ms fault. Recomputed minima are 0.5061 pu LV / 0.5114 pu PCC; published-load minima are 0.5046 pu LV / 0.5126 pu PCC. | Same-bus unbalanced-fault depression remains while the finite-impedance fault is applied. GFM current is finite; GFL follows the depressed bus. Post-clearance recovery does not erase the fault-on interval. |
| CurrentSaturation GFL, Recomputed load | 1 | A 0.48 pu, 180 ms sag at SCR 2 with 94% load and a 44 MW dispatch request gives 0.4468 pu PCC, 0.4417 pu LV, and 162.5 ms below-threshold duration. | GFL cannot form an independent voltage reference and the available current envelope is insufficient for this weak-grid stress. Keep the failure; evaluate load shedding, stronger source support or converter capacity as separate transparent sensitivities. |
| ThreePhaseFault_24ms, both load sets and three controllers | 6 | The measured below-threshold duration is 24 ms, exactly the programmed fault clearing duration. | A 24 ms fault cannot satisfy a 20 ms screen while fault-on voltage is below 0.70 pu. It misses by 4 ms before measurement and breaker margins; do not modify the screen to pass it. |
| IslandReclose Published Eq. 19, Droop and VSM | 2 | In the pre-reclose island window, LV remains about 0.76–0.77 pu, below the synchronizer's 0.90 pu minimum voltage permissive. No supervised close occurs. | The printed Eq. 19 shunt-admittance comparison is a heavier load than the independent recomputation and exceeds the modeled 50 MW battery support envelope. The supervisor correctly blocks closing. Reconcile load data or shed/curtail noncritical load before synchronization; do not widen the sync window. |

The campus model's 0.70 pu threshold is an LV-bus check. PCC and LV values are separately reported. Fault-on and post-fault recovery measurements are also separate; in the 100 ms fault runs, the first sampled post-clearance voltage recovers above 0.90 pu, but the fault-on 100 ms undervoltage still fails the screen. A one-cycle 50 Hz interval is 20 ms and provides no additional clearing/recovery margin.

The two missed reclosures are safe rejections, not failed breaker timing in a valid synchronization window. The synthetic load profile and Eq. 19 load discrepancy need reconciliation before an island-reclose performance requirement can be claimed for that published comparison.

## Final validation totals

| Evidence group | Executed | Passed | Failed |
|---|---:|---:|---:|
| Independent analytical design | 10 | 10 | 0 |
| MATLAB campus physical/performance | 792 | 768 | **24** |
| MATLAB campus time-step convergence | 126 | 126 | 0 |
| Native Simulink averaged VSC | 64 | 64 | 0 |
| Native Simulink campus signal/balance audit | 27 | 27 | 0 |
| Native PLECS averaged module | 4 | 4 | 0 |
| Native PLECS switched/protection module | 10 | 10 | 0 |
| **All evidence groups** | **1,033** | **1,009** | **24** |

The 24 failures are not suppressed or reclassified. The 11 corrected baseline rows are supported by new executed checks. No device rating, test duration, 20 ms benchmark or synchronization permissive was relaxed.

## Warnings and failed tool runs

- An initial generated Simulink MATLAB Function expression had a code-generation syntax error. It was corrected before the successful native audit was run.
- A first refined campaign assembly stopped at table concatenation because two updated checkpoint tables had extra diagnostic columns. Those diagnostic columns were removed from the common schema, the completed simulations were reused from checkpoints, and the final campaign was successfully assembled. The 250/125 µs convergence failures were preserved separately.
- MATLAB emitted a non-fatal vectorized-content advisory while exporting dense campus figures. Plots and result files were generated; the remaining failure counts are based on CSV checks, not the warning.
- The native campus model had a same-name shadow warning during the first correction iteration. The correction copy now uses the unique model name `Phase2_Campus_Scope_Audit_v031` and the final 27 checks passed.
- These are simulation and model-validation results only. The averaged campus model does not resolve breaker arcs, detailed fault inception transients, protection relay hardware or UPS ride-through. The separately switched PLECS module does not validate the full campus plant.

## Reproduction

From MATLAB R2024b, set `root` to the extracted correction folder and run:

```matlab
addpath(fullfile(root,'03_MATLAB'),fullfile(root,'05_Simulink_Models'), ...
    fullfile(root,'13_Validation_Tests'));
summary = run_phase2_campus_correction(root);
```

The runner uses case checkpoints for unchanged cases, refines only the two GFM IslandReclose runs that required smaller steps, recreates figures and CSVs, reruns the affected native Simulink campus audit and writes the consolidated validation summary. On a clean extraction without checkpoints, all MATLAB campus cases are executed.

