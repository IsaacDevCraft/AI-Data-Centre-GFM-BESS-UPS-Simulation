# Phase 3.2 r12–r15 static netlist and layout audit

**Author:** Isaac Oguns  
**Evidence class:** Serialized model inspection only; no PLECS compile or time-domain result.

## Findings

The r12/r13 audit now identifies a concrete wiring defect in those diagnostic candidates. Their source-node mapping collapsed the UPS phase-A source node and the post-breaker grid node. In the serialized net graph, UPS source terminal 1 is not connected to the phase-A utility series resistor terminal 1. This is a confirmed r12/r13 defect, not an explanation for the earlier r6–r10 StartFcn failures.

r14 uses distinct source and breaker-output node names. Static connectivity checks show source → phase-A series resistor → utility breaker → grid current meter. Its UPS has an independent 400 V source, so even a successful run would only test a separate-source diagnostic and would not demonstrate campus UPS continuity. The MATLAB R2024b/PLECS attempt failed at StartFcn with the unconnected-terminal/overlap error before time stepping; no raw trace was produced.

r15 removes the independent UPS source and places the UPS rectifier input impedance on the campus LV bus downstream of the service transformer. This is the first structurally coupled candidate in this revision chain. MATLAB R2024b/PLECS was attempted for Normal and SourceSag_0p06pu_50to90ms; both stopped at the PLECS StartFcn unconnected-terminal/overlap check before time stepping. Neither attempt produced a raw simulation trace.

The exact component responsible for r6–r10's repeated PLECS StartFcn overlap error remains unresolved. The r12/r13 defect was introduced in a later separate-source diagnostic and must not be retroactively assigned as the r6–r10 cause.

## Static checks

| Check | Result |
|---|---|
| r12 to r15 models exist | PASS |
| r12 r13 are coordinate only variants | PASS |
| r12 r13 ups source to series resistor path is missing | PASS |
| r14 ups source to series resistor is wired | PASS |
| r14 series resistor to breaker is wired | PASS |
| r14 breaker to input meter is wired | PASS |
| r14 ups source is separate from campus lv bus | PASS |
| r15 has no independent ups 400v source | PASS |
| r15 ups rectifier input is on campus lv bus | PASS |
| r15 transformer secondary is connected to campus leakage | PASS |
| r15 transformer leakage feeds campus lv feeder | PASS |
| r15 ups branch shares campus feeder measurement node | PASS |

All rows inspect the serialized graph only. They are not simulation pass/fail results.

## Layout heuristic

The result-mux center-distance measurements remain in `Geometry_Audit_r12_r15.json`. They are Manhattan distances between symbol centers and cannot certify wire clearance. PLECS compilation is still decisive.

## Native run status

Native execution was attempted for r14 and for both r15 scenarios. r14 failed at PLECS StartFcn; r15 Normal and SourceSag also failed at PLECS StartFcn before time stepping. No r14/r15 raw time traces exist, so electrical performance remains untested. Four unused-meter cleanup notices seen in PLECS Diagnostics are informational and do not identify the overlap. r6–r10 failures and r11's no-UPS diagnostic evidence remain preserved in their original folders.

## Required next validation

1. Preserve the r14 and r15 startup failures and raw-trace absence as the current result.
2. Use a minimal schematic isolation matrix to locate the exact offending overlap before changing the coupled topology.
3. After a candidate starts, export campus LV voltage, UPS output voltage, rectifier current, BESS current, DC-link voltage, and energy terms from the same run.
4. Only then assess critical-load continuity, fault response, and power balance; static connectivity is not a simulation pass.
