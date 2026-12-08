# LinkedIn project announcement — review draft

I have completed a simulation-based engineering study of grid-forming battery storage and critical-load continuity for an AI data-centre campus.

The work compares grid-following, droop, virtual-synchronous-machine and enhanced grid-forming control cases in an averaged MATLAB/Simulink campus model. A separate PLECS Blockset bench models a 250 kVA online-UPS module with a DC link, battery equivalent circuit, inverter, filter and protection limits. I kept the two simulation environments separate because the UPS module is not electrically integrated with the campus LV network.

The Phase 3.1 verification campaign completed a five-case regression (122/122 configured checks), a genuine PLECS update-step refinement at 10, 5 and 2.5 µs (53/53 comparison screens), and 15 module sag cases (360/360 native checks). A corrected one-cycle FFT reported 2.871–2.943% phase-voltage THD in the selected switching case, below the project’s 5% design target.

The investigation also retained all 24 campus failures from the earlier model. The UPS module results do not prove campus LV compliance. The UPS bench uses an assumed 20 mF DC link at 750 V; the separate Phase 2 BESS model uses 60 mF at 1,250 V. Neither value is vendor-validated. Continuous AC current saturation was not evaluated, and no hardware or grid-code validation was performed.

I built this project to document both the results and the evidence boundary: what the models show, what they do not show, and what must be verified before an engineering design claim is justified.

Project repository: **[add the public repository URL after upload]**

#GridForming #BatteryEnergyStorage #DataCentre #PowerSystems #MATLAB #Simulink #PLECS

