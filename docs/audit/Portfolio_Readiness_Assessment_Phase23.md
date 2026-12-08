# Portfolio readiness assessment

**Assessment date: 7 December 2026 | Project owner: Isaac Oguns**

## Decision

The work is technically relevant as a **simulation-based grid-forming BESS and online-UPS engineering study**. It is not supportable as a completed, validated campus design or an experimentally validated product. The public presentation should preserve that distinction.

The Phase 3 v0.4.1 evidence includes a 50 MW / 60 MVA BESS study, averaged campus and UPS service simulations, a separate UPS module bench, 105 comparison runs, 540/540 configured Phase 3 UPS checks, 8/8 supervisory black-start-envelope checks, and 24 original Phase 2 failures retained. These are model outputs under documented synthetic loads and engineering assumptions.

The later Phase 2.3 audit adds findings that should accompany any description of the current engineering state: a weak-grid MATLAB–Simulink waveform comparison still fails maximum-error criteria; the coupled campus PLECS model is absent; the 76 expanded-campaign campus LV failures have not all been individually traced; and the corrected island case lacks Simulink/PLECS confirmation. The focused MATLAB case is evidence of a candidate correction only.

## Claims suitable for a portfolio

- Developed averaged MATLAB/Simulink studies of grid-following, droop, VSM and enhanced grid-forming controls for a synthetic data-centre campus.
- Added an online double-conversion UPS service model with separate critical and noncritical demand, finite battery/DC-link energy, and supervisory island/reclosure logic.
- Compared baseline and UPS-supported simulated cases and retained original failure rows for audit.
- Investigated a BESS current mismatch by inspecting current bases, RMS convention, controller equations, plant response and initial states.
- Executed selected full-waveform MATLAB–Simulink comparisons; some matched scenarios pass project criteria and a weak-grid case remains failed.
- Created an averaged and a switching PLECS UPS module bench; it is separate from the campus model.

## Claims not supported

Do not state that the complete campus is validated in PLECS; all 76 LV failures are fixed; the models are hardware/HIL verified; the design complies with a grid code; the UPS provides indefinite continuity; or the site is production-ready. The model uses synthetic demand, assumed facility-specific protection settings and simplified averaged converters. There is no field test, hardware test or utility interconnection study.

## Publication gate

The GitHub repository should include the Phase 3 v0.4.1 baseline and a separate Phase 2.3 audit/addendum so readers can distinguish the project generations. The current Phase 2.3 development branch must be labeled incomplete. Before public upload, audit secrets, absolute local paths, private files and third-party model redistribution rights. The linked local worktree currently has no Git remote; the GitHub destination must be created/selected before any push.

LinkedIn text should describe the project as an engineering simulation study and include the remaining validation caveats. A public post and repository publication are separate actions and must use the final approved text/artifact set.

## Readiness by area

| Area | Readiness | Reason |
|---|---|---|
| Engineering question and application | Suitable | Campus BESS/UPS continuity and fault response are relevant power-system/control problems |
| Simulation evidence | Partial | Multiple runs and checks exist; important failure gates remain |
| MATLAB/Simulink consistency | Partial | Selected scenarios pass; weak-grid maximum waveform errors fail |
| Native campus PLECS | Not ready | No electrical campus coupling implemented |
| Hardware / standards evidence | Not available | No hardware, HIL or selected grid-code compliance assessment |
| Portfolio writing | Ready with caveats | Use the draft in `09_Documentation/Public_GitHub_LinkedIn_Draft.md` |
| Public upload | Pending | No Git repository/remote and no secrets/path/license audit yet |

