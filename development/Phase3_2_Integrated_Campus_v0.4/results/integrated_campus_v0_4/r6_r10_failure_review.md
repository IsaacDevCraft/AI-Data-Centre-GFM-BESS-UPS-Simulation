# Integrated campus model revisions r6–r10: failure review

**Author:** Isaac Oguns  
**Purpose:** Record the separate r6 and r7 startup investigations without changing prior releases or converting failed runs into passes.

## Summary

Both r6 and r7 build as structurally consistent development candidates, but neither completed a PLECS simulation. MATLAB R2024b stopped both Normal and `SourceSag_0p06pu_50to90ms` at the PLECS Blockset StartFcn with the same error:

> Unconnected terminals overlapped by other elements were found in the following schematics.

The exact offending terminal or element is **not identified**. The project must not describe either candidate as simulation-validated.

## Revision changes and evidence

| Revision | Change from preceding candidate | Structural checks | MATLAB/PLECS outcome |
|---|---|---|---|
| r6 | Repositioned six UPS schematic symbols to investigate symbol collisions; retained the 11-input UPS controller interface and the inherited BESS `NumDiscStates=14` correction. | `PASS_STRUCTURAL_ONLY` for both model files; 67 output channels and connection records retained. | Both cases failed at PLECS StartFcn with the overlap error. No simulation waveforms were produced. |
| r7 | Kept r6 as-is and changed only three UPS symbol positions to clear the two remaining sub-45 drawing-unit center pairs reported by the geometry audit. No equations, electrical nets, values, solver settings, or controller gains changed. | `PASS_STRUCTURAL_ONLY` for both model files; the geometry script reported no component-center pairs below 45 drawing units. | Both cases failed at the same PLECS StartFcn check. No simulation waveforms were produced. |

The full failure text is retained in `Failure_r6_Normal.txt`, `Failure_r6_SourceSag_0p06pu_50to90ms.txt`, `Failure_r7_Normal.txt`, and `Failure_r7_SourceSag_0p06pu_50to90ms.txt` in the corresponding revision folders. These records are not overwritten.

## What the evidence does and does not establish

- The builder produced both r6 and r7 SLX files, and the scripted structure checks confirmed expected ports, named scopes, rectifier branches, output width, and controller-state allocation.
- The component-center audit is a heuristic drawing check. It cannot certify PLECS terminal clearance or connection integrity.
- PLECS Diagnostics showed informational notices that unused ammeter outputs were removed from the state-space equation system. Those notices did not identify the StartFcn overlap.
- The unchanged startup error after r7 means the two tight symbol-center pairs isolated in r6 were not sufficient to explain the failure. The root cause remains unresolved; it may involve another terminal/element overlap or a generated schematic routing issue. This is a hypothesis, not a confirmed diagnosis.
- Because StartFcn failed before time stepping, r6 and r7 provide no evidence about campus voltage, UPS continuity, battery current, or fault response.

## Recommended next diagnostic

Use the PLECS **View → Show highlighted** command on the exact circuit instance named by the failed run, then inspect the highlighted terminal at normal magnification. This is the vendor-forum guidance for this specific error class: [PLECS forum thread](https://forum.plexim.com/t/i-need-help-with-this-error-in-plecs-blockset-error-evaluating-startfcn-callback-of-plecscircuit-block-mask/1328). The r6/r7 overview attempt did not produce an identifiable component name, so no additional geometry edits are justified from the current evidence.

Once an exact component is identified, make the next repair in a new revision, preserve its full wiring and parameter diff, rerun structural checks, and then rerun both scenarios in MATLAB/PLECS. Only successful time-domain runs can supply electrical performance results.

## Additional r7 diagnostic inspection (2026-12-09)

The r7 circuit was reopened in PLECS Blockset 5.0.10 and its Diagnostics list inspected. The four displayed notices state that unused meters were removed from the equation system; the detailed entries include the critical base-load and synthetic GPU-load breaker current probes. These are informational meter-cleanup notices and do not identify a terminal-overlap error. PLECS documentation describes the Breaker as a two-electrical-terminal component and exposes breaker current/conductivity as probe signals, so an unused current probe by itself is not evidence of an unconnected breaker terminal ([Breaker documentation](https://docs.plexim.com/plecs/latest/components-by-category/breaker/)).

The schematic's **View → Show highlighted** command was also invoked after the failed startup. It did not expose a uniquely identifiable offending terminal or element at the current schematic scale. Therefore the exact root cause is still **unresolved**. The four meter notices must not be reported as the cause. The vendor forum recommends this highlighting command for the same error class, but that diagnostic attempt did not identify a target in r7 ([PLECS forum guidance](https://forum.plexim.com/t/i-need-help-with-this-error-in-plecs-blockset-error-evaluating-startfcn-callback-of-plecscircuit-block-mask/1328)).

No circuit, parameter, wiring, or model-file changes were made during this inspection. The r7 failure remains a failed startup with no electrical simulation output.

## r8–r9 diagnostic revisions (2026-12-09)

Two additional development revisions were built and exercised to test specific schematic hypotheses. Neither replaces r7.

| Revision | Isolated change | Structural result | MATLAB R2024b / PLECS result |
|---|---|---|---|
| r8 | Scaled all 207 PLECS component positions by 3 and expanded the schematic viewport. Electrical values, connectivity records, solver, and controller sampling were inherited from r7. | `PASS_STRUCTURAL_ONLY` for Normal and source-sag models; the 67-channel output and wiring checks passed. | Both cases failed at the same PLECS StartFcn terminal-overlap check. No traces were produced. |
| r9 | Removed the nine newly added distant internal PLECS scopes and their long signal branches; retained the 67 result channels, outer Simulink scope, and a local scope for the six supervisory-only command signals. | `PASS_STRUCTURAL_ONLY` for Normal and source-sag models; the 67-channel output and wiring checks passed. | Both cases failed at the same PLECS StartFcn terminal-overlap check. No traces were produced. |

The r8 result does not clear schematic routing as a cause: uniform scaling preserves relative wire paths, so crossing routes remain possible. The r9 result shows that the nine added distant PLECS display scopes alone do not account for the failure. In r9's PLECS Diagnostics panel, the four visible entries were informational unused-meter cleanup notices for the MV grid breaker, UPS utility breaker, and campus rectifier base/GPU input breakers; no overlap location was identified. A direct PLECS Start command was also attempted, but no successful time-domain output resulted.

These tests narrow, but do not solve, the problem. The exact terminal or element remains unidentified. Do not describe r8 or r9 as working simulations, and do not infer campus electrical performance from their structural checks. A useful next step is a deliberately simplified schematic-level isolation matrix that removes or relocates one newly added topology group at a time while preserving each previous candidate and recording the exact PLECS compilation result.

## Release status

**r6: failed startup; retained for audit.**  
**r7: failed startup; retained for audit.**  
**Integrated campus simulation: not yet validated.**  
**Prior releases and their results: unchanged.**

## r10 grouped-result routing diagnostic (2026-12-09)

r10 was created as a separate diagnostic revision. Its only schematic change from r9 is the 67-channel result path: eleven smaller SignalMux blocks group BESS, UPS, and campus measurements, then a final vector-input SignalMux preserves the original 67-channel order. Electrical components, ratings, controller equations, wiring outside the result path, solver settings, and sample times are inherited unchanged. PLECS documentation confirms that SignalMux inputs may be scalars or vectors and that a vector width parameter specifies the input widths ([Signal Multiplexer documentation](https://docs.plexim.com/plecs/latest/components-by-category/signalmux/)).

The structural validator passed for Normal and source-sag models, including an explicit check for all eleven groups, the final width vector `[7 7 7 7 6 6 6 6 6 5 4]`, the 67-channel output interface, and preservation of earlier model files. MATLAB R2024b then attempted both cases. Both failed in the PLECS Blockset StartFcn with the same “Unconnected terminals overlapped by other elements” error. No time-domain samples or electrical results were produced. See `r10/Execution_Log.txt` and `r10/Failure_r10_Normal.txt`.

After the failed `sim` calls, the r10 PLECS schematic was opened and **View → Show highlighted** was invoked. The editor highlighted a broad set of connected routes rather than identifying a unique unconnected terminal or component. The r9 Diagnostics panel still contains only unused-meter cleanup notices; neither source establishes those notices as the cause. The grouped-result fanout is therefore not the sole cause, but the root error remains unresolved. r10 must remain a failed startup candidate and must not be used for performance claims.

| Revision | Hypothesis tested | Structural result | Execution result | Conclusion |
|---|---|---|---|---|
| r10 | A single 67-input SignalMux/result fanout causes the overlap check. | `PASS_STRUCTURAL_ONLY`; 67 outputs retained using 11 grouped muxes. | Normal and source-sag both failed before time stepping at the same StartFcn overlap check. | The original single large mux is not the sole cause. Exact terminal remains unidentified. |

Next useful step: isolate the added topology groups with a minimal PLECS compilation matrix and keep each trial as a named revision. Do not edit the electrical design or claim validation until a candidate completes a time-domain simulation.

## r11 no-UPS topology isolation (2026-12-09)

r11 was generated from the same campus/BESS builder but intentionally omitted the UPS circuit from the merged schematic. It retained the BESS plant, utility Thevenin branches, service transformer, LV noncritical load, solver, and 37 BESS/campus channels. This was an isolation diagnostic, not a UPS or critical-load test; the absent UPS means its critical-load continuity cannot be inferred. Its reduced campus load is deliberately not the full campus design condition.

The structural model built, and MATLAB R2024b with PLECS Blockset 5.0.10 completed the 0.15 s Normal simulation. The runner recorded `PASS_START_AND_SIM`, 126,003 samples, and 37 channels. The raw trace is in `r11_noUPS/Raw_NoUPS_Normal.mat` and `Trace_NoUPS_Normal.csv`; the diagnostic plot is `r11_noUPS/NoUPS_Normal_Diagnostic.png`. This successful no-UPS case shows that the BESS+service-transformer+LV network combination can start and time-step in this revision. It narrows the r6–r10 problem to the UPS addition or its associated coupling, controller/result wiring, or the larger 67-channel interface. It does **not** identify which of those differences causes the overlap error, because r11 omits all UPS elements and UPS result channels together.

| Revision | Topology | Structural/start result | Scope limit |
|---|---|---|---|
| r11 | BESS + utility + service transformer + LV residual load; UPS omitted | `PASS_START_AND_SIM`, 126,003 samples, 37 channels | Diagnostic only; no UPS, no critical-load path, and not a complete campus operating point. |

Next isolation step: retain the UPS module and its output channels in the same schematic while restoring its own electrically separate 400 V source, without connecting it to the campus LV bus. That separates a UPS schematic/merge issue from a specific shared-bus interface issue.

## r12–r15 static netlist investigations (2026-12-09)

The separate-source r12/r13 diagnostic was examined through the serialized PLECS net graph. A node-renaming collision mapped both the UPS source phase-A node and the post-breaker grid phase-A node to the same renamed key. The generated mapping therefore omitted the connection from the phase-A source terminal 1 to the input of its series impedance. This is a confirmed static wiring defect in r12/r13. An earlier audit report had incorrectly described the nodes as separate; the corrected report is `r13_layout/Geometry_Audit_r12_r15.md`, and the superseded report snapshot is retained in `r13_layout/superseded/`.

r14 uses an injective node map. Static inspection confirms the phase-A chain from source terminal 1 through the series resistor, utility breaker, and current meter. It remains a separate-source diagnostic, not a campus-coupled UPS test. MATLAB R2024b/PLECS execution was attempted and failed at the PLECS StartFcn overlap check before time stepping; no raw trace was produced.

r15 removes the UPS's independent source and statically connects the rectifier input branch to the campus LV node downstream of the service transformer and feeder impedance. That makes r15 a structurally coupled candidate. MATLAB R2024b/PLECS execution was attempted for Normal and source-sag cases; both stopped at the PLECS StartFcn unconnected-terminal/overlap check before time stepping. Neither produced a raw time trace, so electrical performance remains untested.

These later findings do not establish the root cause of r6–r10. Those integrated revisions still failed before time stepping with an unresolved PLECS StartFcn overlap error. r12/r13 are later diagnostic models with a different source mapping and cannot be used to explain the earlier failure. r15 must be run in MATLAB R2024b/PLECS before reporting campus LV response, UPS critical-load continuity, battery current, or energy balance.

| Revision | Static finding | Native run status | Evidence boundary |
|---|---|---|---|
| r12–r13 | UPS source-to-series-impedance path absent due node-map collision | r12 StartFcn failed; r13 not run | Confirmed serialized-net defect only |
| r14 | Source → impedance → breaker → input-meter chain restored; source separate from campus LV | StartFcn failed; no trace | Startup-isolation candidate only |
| r15 | UPS rectifier input branch shares campus LV downstream of service transformer | Normal and source-sag StartFcn failed; no traces | Integrated topology candidate only |

The automated checks and exact net-membership details are in `r13_layout/Geometry_Audit_r12_r15.json`. Static checks passed for the specified graph properties, but native execution failed before time stepping. Passing static checks do not imply a PLECS simulation pass. Four displayed Diagnostics notices were unused-meter cleanup notices; they did not identify the offending overlap.
