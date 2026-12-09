# r12–r13 static layout audit

**Author:** Isaac Oguns  
**Scope:** Drawing-layout diagnosis only; not PLECS simulation validation.

**Result:** `FAIL_STATIC_LAYOUT_AUDIT`

The r12 result-mux group centers were close to UPS circuit components. r13 moves result-routing blocks into a separate drawing region. The circuit netlist and component parameters are identical after normalizing drawing coordinates, viewport, and zoom. This supports a schematic-layout hypothesis but does not confirm the cause of the PLECS StartFcn error.

| BESS result mux | r12 nearest nonrouting component | r12 center distance | r13 nearest nonrouting component | r13 center distance |
|---|---|---:|---|---:|
| BESS result group 1 mux | UPS_Utility impedance R B | 35 | UPS_Critical IT and auxiliary base L A | 1105 |
| BESS result group 2 mux | UPS_Averaged inverter phase A | 165 | UPS_Critical IT and auxiliary base L A | 785 |
| BESS result group 3 mux | UPS_Averaged inverter phase C | 225 | UPS_Output neutral DC reference | 570 |
| BESS result group 4 mux | UPS_UPS supervisor, PWM and battery states | 225 | UPS_Output neutral DC reference | 920 |

The r12 group-1 mux center was 35 drawing units from the UPS phase-B utility impedance resistor center. Center distances are only geometric clues, not PLECS terminal-clearance measurements. The PLECS StartFcn remains the decisive check.

The r13 model has not yet been simulated. Its test is whether the revised layout clears the overlap error while retaining UPS components and 67 output channels. Do not describe it as a successful model until MATLAB R2024b/PLECS records a completed run and exports finite traces.

The UPS phase-A source and campus LV phase-A measurement are on distinct direct-wire nets in both candidates. These revisions intentionally do not electrically couple the UPS to campus LV and therefore cannot validate campus critical-load continuity.
