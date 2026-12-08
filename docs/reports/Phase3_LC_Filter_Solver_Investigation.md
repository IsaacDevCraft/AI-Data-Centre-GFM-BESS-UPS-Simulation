# Phase 3 LC Output-Filter and Solver Investigation

**Status:** the filtered module-level campaign and fault-on audit are complete; solver-step convergence is still unproven. This note is not a whole-campus or hardware validation sign-off.

## Filter candidate design

The existing output inductor is 250 µH per phase. A series-damped shunt capacitor candidate was added at the critical-load terminals with 22 µF and 0.5 Ω per phase. At 400 V line-to-line, 50 Hz:

\[
f_0=\frac{1}{2\pi\sqrt{LC}}=2.146\;\text{kHz},\qquad
Q_C=3V_{ph}^2(2\pi f)C=1.106\;\text{kVAr},
\]

where \(V_{ph}=400/\sqrt{3}=230.94\;\text{V RMS}\). The capacitor fundamental current is 1.596 A per phase, about 0.44% of the 250 kVA module rating. The 16 kHz switching frequency is 7.46 times the undamped LC resonance. The ideal second-order asymptotic attenuation estimate at 16 kHz is 34.9 dB; this is a design estimate, not a simulated result.

The model pair is additive and stored in `10_Phase3_Models/PLECS_UPS/float_neutral_lc22uF_rd0p5_currentlimit125pu`. The builder retains a zero-capacitance default, so earlier L-only model generation remains available.

## L-only switching evidence

The completed switching sag trace is in `08_Phase3_Results/Phase3_PLECS_UPS_Development/campaign_float_neutral_current_limit_125pu/SW_Sag_SOC80_trace.csv`.

- The three-phase load-current residual reached 0.000756 A, consistent with the floating-neutral three-wire topology and the 1 MΩ numerical references.
- The unchanged hard-trip threshold was 790.981 A; the measured output phase peak was 519.168 A and no protection latch occurred.
- A synchronous 50 Hz positive-sequence calculation over 20–40 ms gives 230.951 V RMS, 291.625 A RMS, power factor 0.98997 and 199.930 kW. The measured neutral-current residual is negligible relative to phase current.
- Direct per-phase total RMS from the switching samples is approximately 278.8 V. Relative to the 230.951 V fundamental this indicates severe switching ripple in the L-only model; the approximate voltage distortion is over 65%. It is a model-quality issue requiring the filtered switching rerun, not a demonstrated UPS output-quality pass.

The former `calculateMetrics` implementation averaged the instantaneous magnitude \(\sqrt{v_d^2+v_q^2}\). PWM ripple inflates that quantity: it reported 243.610 V although averaging \(v_d\) and \(v_q\) over the complete nominal cycle gives 230.951 V. The metric was corrected to evaluate the 50 Hz fundamental and now also records total RMS and the resulting distortion separately. This changes the voltage measurement definition, not the ±5% fundamental regulation target.

## Incomplete LC campaign and solver issue

The initial LC run used the prior variable-step `ode45` configuration. `AVG_Normal_SOC80` was interrupted from the MATLAB Editor Stop control and is not a model result. `AVG_Sag_SOC80` ended with Simulink errors stating that data logging exceeded available memory, could not allocate sufficient memory, and could not create `tout`. The failure detail is preserved in `campaign_float_neutral_lc22uF_rd0p5_currentlimit125pu/AVG_Sag_SOC80_failure.txt`. No LC-filter performance claim is made from these attempts; later cases have no completed checkpoints in this campaign folder.

To bound sample storage and avoid repeating the adaptive-step memory failure, the runner now has an explicit averaged-solver option. Historical runs keep the default `variable_ode45` path. A separate quick-check requests fixed-step RK4 (`fixed_ode4`) at 25 µs and runs only the normal SOC 80% case:

```matlab
phase3_run_lc_filter_quickcheck
```

This fixed-step quick-check has been prepared but not executed. If it completes, compare it with a 12.5 µs fixed-step rerun before the full five-case matrix. The 25 µs grid provides about 19 points per 2.146 kHz resonance cycle; the finer-step result is required to assess numerical convergence.

## Remaining work

1. Resume MATLAB control after the desktop is available and confirm/stop any still-active incomplete campaign.
2. Execute the one-case fixed-step quick-check; inspect voltage regulation, total RMS, THD, current limit, SOC, DC-link and energy balance.
3. Rerun at 12.5 µs and compare key outputs against the 25 µs result.
4. Only after acceptable convergence, execute all four averaged SOC/fault cases and the switching sag case, saving the existing per-case checkpoints.
5. Compare filtered and L-only switching results. Keep the 5% THD threshold labelled as a project design target, not a claim of standards compliance.

## Resume attempt status — 7 December 2026

The active MATLAB Editor buffer was inspected during a resume attempt. It still contained the older call

```matlab
phase3_run_plecs_ups(root,true,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_currentlimit125pu");
```

Because this call omits the solver options, it selects the runner's default variable-step `ode45` path and includes the switching case. MATLAB showed repeated Simulink data-logging memory errors for the SOC 80% sag case and then displayed `Starting AVG_Sag_SOC25`. No new per-case checkpoint had appeared at the time of inspection. The GUI did not respond to remote Ctrl+C/Ctrl+Break attempts, so this is not a completed or validated run.

The corrected fixed-step scripts are present on disk (`phase3_run_lc_filter_quickcheck.m` and `phase3_run_lc_filter_campaign.m`) and are intentionally not overwritten with the stale editor buffer. The fixed-step check must be launched only after MATLAB returns to its prompt; any later result must use a fresh campaign tag so this incomplete attempt and its prior records remain intact.

## Fixed-step solver compatibility correction

The first isolated RK4 quick check was executed in a fresh campaign folder. It failed before producing model metrics because the loaded PLECS circuit remained in `ContStateSpace`; Simulink reported that the circuit contains non-sampled zero crossings and requires either a variable-step solver or PLECS Discrete State-Space. The failure is preserved in `campaign_float_neutral_lc22uF_rd0p5_ode4_25us_quickcheck/AVG_Normal_SOC80_failure.txt`.

This is a solver/mode incompatibility, not a physical-model failure. PLECS documentation states that its Continuous State-Space method relies on Simulink zero-crossing detection and is for variable-step integration; the discrete state-space method discretizes the electrical/magnetic network for fixed-step simulation. The runner now switches only the loaded averaged candidate to `DiscStateSpace` when `fixed_ode4` is requested, verifies the reported mode, and leaves the saved baseline model unchanged. The PLECS CLI supports setting component parameters from MATLAB scripts. See [PLECS fixed-step and physical-model discretization](https://docs.plexim.com/plecs/5.0/how-plecs-works/) and [PLECS Blockset scripting](https://docs.plexim.com/plecs/5.0/scripting/).

The first Discrete State-Space attempt failed because the PLECS S-Function period is 10 µs while the Simulink fixed step was 25 µs; Simulink requires the former to be an integer multiple of the latter. Reducing the Simulink step to 5 µs satisfied that check, but PLECS then rejected the C-Script controller period of 25 µs because it is not an integer multiple of the PLECS circuit base step of 10 µs. Both failures are retained in their separate quick-check folders.

For the next diagnostic, the controller period is set to 20 µs and the Simulink RK4 step to 5 µs; both align with the observed 10 µs PLECS circuit base. This changes the controller update rate from 40 kHz to 50 kHz for this discrete-state candidate, so the result must be reported as a separate sample-rate case and not compared as if only the solver step changed. The new script is `phase3_run_lc_filter_discstate20us_quickcheck.m`, writing to `campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step5us_quickcheck`. If it completes, compare a 2.5 µs solver step at the same 20 µs controller period before expanding the campaign. No filtered-output quality conclusion is made until those simulations complete.

## Superseding execution record — 7 December 2026

The outstanding averaged check, solver diagnostic, five-case campaign, and fault-on post-processing have now run in MATLAB R2024b with PLECS Blockset. All new outputs use separate campaign tags; the earlier failed attempts and original L-only results remain intact.

### Fixed-step comparison: what it does and does not show

The averaged one-case runs completed at a 20 µs controller period with Simulink fixed-step RK4 steps of 5 µs and 2.5 µs. Both use the PLECS Discrete State-Space electrical model with a 10 µs circuit/S-Function base period. Each trace contains 12,001 samples from 0 to 0.12 s at 10 µs spacing. The two trace CSVs are byte-identical (SHA-256 `8B6E9B0BBC103C1E11E1303825FE52A572913B1D97409942E8C7A0FB616980B9`).

The identical traces are consistent with the PLECS discrete electrical state updating at its 10 µs base, so the smaller Simulink integration step did not alter logged PLECS states. This is **not evidence of solver convergence**. A valid convergence study must change the electrical model's own discretization/base period while preserving controller timing and the physical case, or use the continuous-state averaged model with its data logging/memory issue resolved. Until then, no numerical convergence claim is made for this bench.

### Completed filtered module-level campaign

The new folder is `08_Phase3_Results/Phase3_PLECS_UPS_Development/campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step2p5us_full`. It uses the 250 kVA PLECS UPS module with 250 µH series inductance and a 22 µF / 0.5 Ω per-phase shunt-damped output capacitor. The synthetic operating case has a 200 kW base load, a 47.5 kW step at 80 ms, and a 20% utility-voltage sag from 40 to 55 ms. Averaged cases use 20 µs controller updates and 2.5 µs RK4 steps; the switching case uses a 2.5 µs step. Duration is 0.12 s.

| Case | Check result |
|---|---:|
| `AVG_Normal_SOC80` | PASS, 24/24 |
| `AVG_Sag_SOC80` | PASS, 24/24 |
| `AVG_Sag_SOC25` | PASS, 24/24 |
| `AVG_Sag_SOC90` | PASS, 25/25 |
| `SW_Sag_SOC80` | PASS, 25/25 |
| **Total** | **122/122 configured checks passed** |

The configured limits are the project's assumed module-level limits; they are not vendor ratings or standards compliance evidence. Checks include battery and DC-link current/power limits, SOC bounds, precharge sequencing, utility breaker response, output regulation windows, phase-current trip headroom, switching THD target, and integrated DC-link balance.

### Measured operating results

| Quantity | Averaged normal / sag cases | Switching sag case |
|---|---:|---:|
| Critical output fundamental RMS, pre-fault | 231.013 V | 230.903 V |
| Critical output fundamental RMS, post-fault | 230.940 V | 231.013 V |
| Critical output fundamental RMS, post load step | 230.940 V | 230.880 V |
| Base / stepped output power | 200.144 / 247.504 kW | 200.039 / 247.448 kW |
| Output voltage THD, pre / post fault | 0.0562 / 0.00162% | 4.459 / 4.436% |
| Maximum output phase current | 513.988 A | 524.636 A |
| Maximum battery current magnitude over full run | 35.678 A normal; 367.032–415.560 A during sag cases | 369.420 A |
| Battery charge power ceiling observed | 25.000 kW at SOC 25/80; 0 W at SOC 90 | 25.000 kW |
| DC-link range | 748.839–757.531 V | 749.390–756.310 V |
| DC-link energy residual | 5.093 J; 0.0093–0.0105% | 67.534 J; 0.1350% |
| Protection latch | None | None |

The 450 A assumed battery discharge limit was met; the 80% and 25% SOC sag cases peaked at 373.730 A and 415.560 A respectively. The 25% SOC case has 34.44 A (7.65%) current headroom to that assumed limit. At 90% SOC the charge command was rejected (measured maximum charging current is effectively 0 A). Switching phase current remained below the 790.981 A project trip threshold. The switching THD was below the project's 5% design target; this is not a standards-compliance claim.

### Fault-on versus post-fault audit

The separate trace audit uses the exact 40–55 ms fault interval and the 60–80 ms post-clearance interval. The utility phase-equivalent RMS during the 20% sag is 46.188 V (0.200 pu). Mean critical-output phase-equivalent RMS during the sag is 230.940 V (1.000 pu) for the averaged cases and 231.257 V (1.0014 pu) for the switching case. Post-fault means are 230.940 V and 231.186 V respectively. For the switching case, the instantaneous phase-equivalent envelope during the sag spans 218.033–247.713 V (0.944–1.073 pu); PWM ripple and the short control transient therefore remain visible even though the interval mean is nominal. The 15 ms sag is shorter than one 50 Hz cycle and does not test the Phase 2 20 ms undervoltage screen or the campus LV/PCC fault criteria.

The post-processing source is `06_Phase3_MATLAB/phase3_audit_lc_filter_fault_on.m`. Outputs are `FaultOn_Output_Audit.csv` and `Phase3_LC_Filter_Fault_On_RideThrough.png` in the campaign folder. The five individual case PNGs, raw 30-channel CSV traces, `.mat` checkpoints, campaign CSV tables, and status files are also retained there.

### Failed attempts and unresolved items

The earlier continuous-state `ode45` sag cases still have documented Simulink logging/memory errors. The fixed-step Continuous State-Space attempt was incompatible with non-sampled zero crossings. Two discrete-state attempts were rejected because 25 µs did not align with the 10 µs PLECS base and the 25 µs controller update was not an integer multiple of that base. Those failed attempt folders were not removed. The first rendering of the fault-on audit plot also failed on an invalid `yline` label argument after its audit CSV had been written; the plotting call was corrected and the final 300 dpi figure was regenerated successfully. No simulation data changed during that plot correction.

This supplement is a short 250 kVA module bench. It does not replace the Phase 3 50 MW campus/BESS/UPS supervisory simulations, the retained 24 Phase 2 failures, black-start boundary study, or Phase 3 release limitations. It does not validate multi-minute autonomy, three-phase fault ride-through of the whole campus, inverter hardware, or any grid-code compliance. The 20% utility sag test confirms modeled critical-bus ride-through for this specified 15 ms module-level event only.


