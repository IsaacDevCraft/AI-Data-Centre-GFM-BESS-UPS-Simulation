# LinkedIn post draft — AI data-centre power project

What does it take to show that critical AI data-centre loads can ride through a grid disturbance?

I have been studying grid-forming battery storage and online UPS operation with MATLAB/Simulink and PLECS. The work uses two separate simulation environments: a campus-level BESS model and a standalone UPS converter bench. Keeping those boundaries clear has been one of the most important engineering lessons.

In the earlier Phase 3.1 UPS-module campaign, 122 configured regression checks, 53 numerical-refinement screens, and 360 module-level sag checks passed. One switching case produced 2.871–2.943% phase-voltage THD across phases A–C against the project's internal 5% target. These are simulation results for the UPS bench.

The campus model that couples the UPS, grid-forming BESS, transformer, and LV network remains under development. Several PLECS startup attempts stopped at a terminal-overlap check before time stepping. Static review found and corrected a separate source-node mapping defect, but later startup attempts still failed, and the exact offending terminal remains unidentified. There are no campus-with-UPS waveforms, so I make no critical-load continuity claim.

I preserved the unsuccessful attempts and limited conclusions to cases that actually ran. A passing module bench does not prove campus-level ride-through. This is simulation-only work, with no hardware, HIL, site, or grid-code validation.

I am an Electrical and Control Engineer focused on power-system dynamics, grid-forming control, and power conversion. I welcome feedback from engineers working in data-centre infrastructure, energy storage, and power electronics, and I am open to relevant opportunities in Germany.

#GridForming #BatteryEnergyStorage #DataCentre #PowerSystems #MATLAB #Simulink #PLECS
