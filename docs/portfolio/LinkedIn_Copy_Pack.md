# LinkedIn publication record

## Project announcement

What happens to critical data-centre loads when the utility voltage falls, converter current reaches its limit, or the campus enters an islanded state?

I built a simulation-based study of grid-forming battery storage and online UPS behavior using MATLAB/Simulink R2024b and PLECS Blockset. The work compares grid-following, droop, virtual synchronous-machine and enhanced grid-forming control cases, then investigates a separate 250 kVA UPS module under extended input sags.

The Phase 3.1 campaign completed 122/122 configured regression checks, 53/53 numerical-refinement comparisons at 10, 5 and 2.5 µs PLECS electrical updates, and 360/360 module-level sag checks. A corrected one-cycle FFT reported 2.871–2.943% phase-voltage THD for one synthetic switching case, below the project's internal 5% target.

The work also keeps the difficult findings visible. The earlier campus campaign retains 24 Phase 2.1 failure records; a separate expanded Phase 2.2/2.3 campaign contains 79 failed check rows, including campus undervoltage and island-reclosure checks. The weak-grid MATLAB–Simulink waveform-agreement gate also remains failed. The PLECS UPS is not electrically coupled to the campus LV model, and therefore does not resolve those campus-voltage failures. The executed UPS model uses an assumed 20 mF DC link at 750 V; a separate Phase 2 BESS model uses 60 mF at 1,250 V. These are different converter configurations, and neither value is vendor-validated. These are simulation results, not hardware measurements or grid-code qualification.

This project helped me develop practical experience in converter control, battery/DC-link dynamics, protection, numerical refinement and evidence-based model validation. I welcome technical feedback from power-systems, controls and data-centre infrastructure engineers.

Project repository: **https://github.com/IsaacDevCraft/AI-Data-Centre-GFM-BESS-UPS-Simulation**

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

Correction to the manuscript attached to my earlier post: the executed Phase 3.1 UPS model uses 20 mF at 750 V. The 60 mF at 1,250 V value belongs to a separate Phase 2 BESS converter. They are different configurations, not a same-module conflict. Both capacitances are engineering assumptions; the UPS value still lacks vendor capacitor-bank evidence.

The updated simulation study and configuration reconciliation are in the public project release: https://github.com/IsaacDevCraft/AI-Data-Centre-GFM-BESS-UPS-Simulation/releases/tag/v0.1.0-candidate

The UPS remains a standalone PLECS module, not electrically coupled to the campus LV network. Campus failures and the weak-grid MATLAB–Simulink agreement gate remain unresolved. Simulation only; no hardware or grid-code validation.

## Publication status

Project announcement published on LinkedIn on 8 December 2026 with the earlier five-page manuscript attached. The post's first comment links to the public repository release. The correction comment above was subsequently posted and verified beneath the announcement. The main post still contains the older wording that calls the 20 mF/60 mF values an open discrepancy; the correction comment clarifies the configurations, but editing the original post would remove that inconsistency. The attached PDF is a portfolio document and has not been submitted to or published by IEEE or peer reviewed. The six-slide carousel was not used. Keep the scope limitations with the result claims.
