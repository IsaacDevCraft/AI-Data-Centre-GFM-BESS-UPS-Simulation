# LinkedIn publication record

## Project announcement

What happens to critical data-centre loads when the utility voltage falls, converter current reaches its limit, or the campus enters an islanded state?

I built a simulation-based study of grid-forming battery storage and online UPS behavior using MATLAB/Simulink R2024b and PLECS Blockset. The work compares grid-following, droop, virtual synchronous-machine and enhanced grid-forming control cases, then investigates a separate 250 kVA UPS module under extended input sags.

The Phase 3.1 campaign completed 122/122 configured regression checks, 53/53 numerical-refinement comparisons at 10, 5 and 2.5 µs PLECS electrical updates, and 360/360 module-level sag checks. A corrected one-cycle FFT reported 2.871–2.943% phase-voltage THD for one synthetic switching case, below the project's internal 5% target.

The work also keeps the difficult findings visible. The earlier campus campaign retains 24 Phase 2.1 failure records; a separate expanded campaign contains 79 failed check rows. The PLECS UPS is not electrically coupled to the campus LV model, and therefore does not resolve those campus-voltage failures. The UPS model uses an assumed 20 mF DC link at 750 V; the separate earlier BESS model uses 60 mF at 1,250 V. Neither value is vendor-validated. These are simulation results, not hardware measurements or grid-code qualification.

This project helped me develop practical experience in converter control, battery/DC-link dynamics, protection, numerical refinement and evidence-based model validation. I welcome technical feedback from power-systems, controls and data-centre infrastructure engineers.

Project repository: **[insert public repository URL after review and upload]**

#GridForming #BatteryEnergyStorage #DataCentre #PowerSystems #MATLAB #Simulink #PLECS

## LinkedIn Projects section

Simulation-based engineering study of a 50 Hz grid-forming BESS campus model and a separate PLECS online-UPS module bench. Compared GFL, droop, VSM and enhanced GFM supervisory controls; investigated islanding, reclosure, converter limits and battery/DC-link behavior; and performed numerical refinement and extended disturbance validation. Campus failures, model boundaries and the absence of hardware/grid-code validation are documented.

## LinkedIn Featured description

Model-based study of grid-forming BESS control and online UPS ride-through for critical data-centre loads. Includes MATLAB/Simulink campus cases, a separate PLECS UPS module, result tables, numerical-refinement evidence and an explicit failure/limitations record. **Simulation study; not hardware or grid-code validated.** [Add repository link after publication.]

## CV achievement bullets

- Developed MATLAB/Simulink averaged campus studies comparing grid-following, droop, VSM and enhanced grid-forming BESS control, including fault response, islanding and synchronization logic.
- Executed PLECS UPS-module disturbance and solver-refinement campaigns; recorded 122/122 regression checks, 53/53 refinement screens and 360/360 module sag checks, with the measurement boundary stated explicitly.
- Reconciled energy-balance and FFT metrics, traced a MATLAB–Simulink current mismatch to non-equivalent plant/control/state models, and retained unresolved campus failures and parameter assumptions in the engineering record.

## Correction comment for the existing post

Correction to the manuscript attached to my earlier post: it described the 20 mF UPS DC link and the 60 mF Phase 2 BESS DC link as a direct parameter conflict. They are separate converter configurations at 750 V and 1,250 V, respectively. The Phase 3.1 UPS simulations used 20 mF; the separate Phase 2 BESS model used 60 mF. Neither capacitor selection is vendor-validated. The corrected paper and source reconciliation will be included in the GitHub repository after publication.

## Publication status

Project announcement published on LinkedIn on 8 December 2026 with an earlier five-page manuscript attached. This candidate contains the corrected [five-page IEEE-style simulation manuscript](IEEE_Style_GFM_BESS_Simulation_Study.pdf), which is a portfolio document and has not been submitted to or published by IEEE or peer reviewed. The six-slide carousel was not used. The correction comment above has not been posted. No repository URL was included in the original post; add a link only after the GitHub repository is publicly available. Keep the scope limitations with the result claims.
