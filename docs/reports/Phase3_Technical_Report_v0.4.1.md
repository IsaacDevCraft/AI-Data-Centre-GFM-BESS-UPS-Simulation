# Phase 3 v0.4.1 — Resilient AI Data Centre Power Supply

**Isaac Oguns · Electrical and Control Engineer · MATLAB R2024b / Simulink / PLECS**

## Release status

Phase 3 v0.4.1 is the corrected Phase 3 release copied from Phase 2 v0.3.1. It incorporates the UPS SOC-state, rectifier-island topology and black-start SOC indexing corrections documented in the final execution record. The baseline models, inputs, validation files, raw data, and all 24 retained Phase 2 campus failures are preserved in this tree. The authoritative Phase 2 v0.3.1 folder and ZIP remain separate. Phase 3 does not change the Phase 2 acceptance thresholds or plant ratings.

This report distinguishes the published design choices, arithmetic derivations, and engineering assumptions. It describes simulations only; there are no site measurements, hardware-in-the-loop tests, vendor guarantees, or grid-code compliance claims.

## Architecture and boundaries

```mermaid
flowchart LR
  U[110 kV / 50 Hz utility] --> T[20 kV PCC and transformer]
  T --> A[0.4 kV campus AC bus]
  A --> R[UPS rectifier on campus AC bus and input limits]
  R --> D[UPS DC link]
  D <--> UB[Dedicated 11 MWh UPS battery through DC/DC]
  D --> UI[Continuously operating UPS inverter]
  UI --> C[Critical AI compute and essential controls]
  A --> N[Noncritical cooling and campus auxiliaries]
  B[Existing 50 MW / 100 MWh BESS] <--> V[Existing 60 MVA converter]
  V --> T
  GF[Droop / VSM / enhanced GFM supervisor] --> V
  GF --> SH[Reactive priority, adaptive virtual Z, anti-windup]
  SY[Voltage, frequency, angle and dwell checks] --> T
  N --> LS[Selective noncritical load shed]
  subgraph M[MATLAB/Simulink: averaged campus and UPS energy boundary]
    T
    A
    R
    D
    UB
    UI
    C
    N
    B
    V
    GF
    SH
    SY
    LS
  end
  subgraph P[PLECS: inherited converter module switching bench]
    SW[Switching bridge, DC link, current control and module protection]
  end
  V -. no campus-level switching claim .- SW
```

The campus model uses a positive-sequence RMS/dynamic-phasor network. The new UPS battery/service model uses an averaged AC/DC energy boundary. The inherited PLECS bench resolves a separate converter module and is not connected as a switched whole-campus or double-conversion UPS plant. The new Simulink UPS audit is a sampled supervisory/energy model, not an EMT replacement for the campus network.

## Advanced grid-forming control

The Phase 2 droop and VSM branches are retained as comparators. The enhanced GFM retains the Phase 2 VSM power-frequency oscillator and adds adaptive virtual impedance, reactive-current priority, and back-calculation anti-windup.

Let the measured positive-sequence converter current magnitude be (I), and retain the original current-reference limit (I_{max}=1.10) pu. The adaptive activation factor is

\[
\alpha=\operatorname{sat}_{[0,1]}\!\left(\frac{I/I_{max}-0.80}{1-0.80}\right),\qquad
Z_v(s)=\operatorname{LPF}_{10\,ms}\{Z_0+\alpha(Z_{max}-Z_0)\}.
\]

The study values (Z_0=0.020+j0.045) pu and (Z_{max}=0.08+j0.18) pu use the existing 60 MVA system base. They are Phase 3 tuning assumptions; no converter, semiconductor, or transformer rating is changed. The linear ramp and filter are a simplified implementation inspired by published adaptive virtual-impedance fault-current limiters; a full small-signal/impedance stability proof is not part of this phase.

When LV voltage is below the study threshold (V_{Q}=0.95) pu, the requested reactive current is

\[
I_{q,req}=\max\{I_{q,raw},\;1.65(V_Q-|V_{PCC}|)_+\},\qquad
|I_d^*|\le\sqrt{I_{max}^2-|I_q^*|^2}.
\]

The reactive-current threshold is a controller design assumption, not a quoted grid-code requirement. Outside this mode, the existing current-priority behavior is unchanged.

The outer voltage integrator uses back-calculation from the limited reference:

\[
\dot x_v=K_{iv}e_v+\frac{I^*-I_{raw}}{T_{t,v}},\qquad T_{t,v}=8\;\mathrm{ms}.
\]

The 8 ms tracking time is a Phase 3 assumption. The Phase 2 baseline remains at 20 ms. No saturation limit is raised.

## Online double-conversion UPS and load separation

The topology is the online VFI path campus AC input → rectifier → DC link → continuously operating inverter → critical bus, with a dedicated battery on the DC link through a bidirectional DC/DC stage. During an energized GFM island, the rectifier remains connected to the campus AC bus; the UPS battery balances any shortfall between available rectifier power and inverter demand. If the campus AC bus is unavailable or outside the front-end operating envelope, the UPS battery supplies the inverter directly. A static bypass is not used as a fault-ride-through path because it would expose the critical bus to the disturbed source. The earlier Phase 3 model incorrectly tied rectifier availability to the utility breaker; its run set is archived separately and excluded from corrected results.

The baseline scenario carries a synthetic 50 MW campus load. The Phase 2 critical fraction and dynamic compute profile are retained. The Phase 3 load split is 90% synthetic GPU compute and 10% essential network/control load within the UPS critical demand; noncritical cooling and auxiliaries remain on the campus AC bus. The essential/GPU split is a modelling assumption, not measured facility data. Existing low-voltage auxiliary load-shed logic is retained.

The UPS N−1 envelope assumes sixteen 3 MVA modules (48 MVA installed, 45 MVA after one module loss), with a 0.99 rated-power-factor assumption. This gives an active N−1 ceiling of 44.55 MW. These capacities are design assumptions, not a selected product specification.

The dedicated battery is 11 MWh, initially 90% SOC, with a 20% study floor. At 41.55 MW critical output, the fresh-battery energy estimate is

\[
E_{AC}=11(0.90-0.20)(0.98)(0.985)=7.433\;\mathrm{MWh},\qquad
t_{aut}=60\frac{E_{AC}}{41.55}=10.74\;\mathrm{min}.
\]

The discharge and inverter efficiencies (0.98 and 0.985) are assumptions inherited/selected for this study. No battery ageing, temperature, cell chemistry, DC/DC current ripple, or end-of-life capacity margin is included. Sensitivity runs include different energy, initial SOC, and UPS power ceilings.

At each campus sample, the rectifier input is a voltage/current-bounded AC load. The DC link receives (P_{rect,DC}=\eta_{rect}P_{rect,AC}); the inverter requests (P_{inv,DC}=P_{critical,served}/\eta_{inv}); the UPS battery balances the mismatch, subject to its own N−1 power and SOC limits. Essential loads are served first; synthetic GPU load is curtailed first when the UPS envelope is exceeded. The UPS DC power residual and stored-energy ledger are recorded at each step.

The output-voltage channel is named `UPS_Output_Voltage_Envelope_pu`. It is a reduced-order service envelope: it remains nominal while essential load is supplied and scales if essential service is lost. It is not a switching waveform, THD estimate, or transient inverter-voltage claim.

## Islanding, reclosure and black start

During islanding, the UPS rectifier remains connected to the campus AC bus when that bus is energized by the campus GFM BESS; its dedicated battery supplies any shortfall. The UPS inverter remains continuously online. The existing auxiliary shed mechanism can disconnect noncritical campus loads. This corrects the prior Phase 3 model connection that tied rectifier availability to the utility breaker. All prior results from that incorrect connection are preserved in `08_Phase3_Results/Phase3_PreRectifierTopologyCorrection/` and are excluded from corrected comparisons. The Phase 2 synchronizer's 0.10 pu voltage-difference, 0.15 Hz frequency-difference, 6 degree angle, and 80 ms dwell permissives are unchanged. GFM reclosure is recorded only when the simulation reports the existing `Circuit_Closed_This_Step` event after those checks. GFL has no forming island frequency; its separate dead-bus close uses campus voltage below 0.10 pu with utility voltage above 0.90 pu, so frequency and angle are not applicable for that dead-bus operation.

The separate black-start envelope starts at **zero bus voltage**, uses an internal 50 Hz oscillator with a declared phase origin (no live-grid angle), ramps voltage over 0.60 s, waits for 0.10 s no-load voltage stability, then picks up noncritical load in staged increments. Critical load remains on UPS battery until the AC bus is ready for rectifier admission. The model checks BESS power, current, and SOC and UPS reserve; it deliberately does not pre-load the bus from a live grid phasor.

Black start here is a supervisory feasibility study only. Transformer residual flux, magnetizing inrush, protection relay coordination, neutral/grounding behavior, generator startup, breaker arc dynamics, and detailed UPS DC/DC/inverter EMT are outside this model. The result cannot establish site black-start capability.

## Validation plan and data products

The executed comparison campaign re-ran the original architecture on the Phase 2 cases that produced the 24 retained failures and compared them with the online UPS architecture under GFL, droop, VSM, and enhanced GFM. The scheduled voltage/fault cases, both load-impedance configurations where previously compared, island/reclose, the weak-grid saturation case, GPU load steps, frequency disturbance, and low/high campus-BESS SOC are included.

The 0.70 pu LV-voltage / 20 ms project screen is retained unchanged. Results separately report fault-on PCC and LV minima, LV time below threshold during the event, and post-clearance recovery. Critical service results include ENS, interruption duration, essential-load ENS, GPU shed energy, UPS SOC/reserve, UPS peak power/current, and balance residual. BESS results retain the 50 MW terminal power, 1.10 pu reference ceiling, 1.35 pu averaged RMS trip, battery SOC and unchanged synchronism permissives.

Results are written under `08_Phase3_Results/`. The case runner checkpoints each completed architecture/controller/scenario/load-set; rerunning resumes only when parameter, solver step, and source fingerprints match. The unmodified Phase 2 reports, baseline failure list, models, and results remain under their original relative folders. The SHA-256 manifest is `08_Phase3_Results/Phase3_SHA256_Manifest.csv`. A SHA-256 comparison confirmed 199 common files in the copied tree; the only differing common file is the Phase 3 README. Three absent `.slxc` files and one absent Python bytecode file are regenerable caches; all Phase 2 `.slx` models and sources are present, and the authoritative Phase 2 release folder remains untouched.

## Parameter source classifications

* **Sourced topology:** Legrand's UPS Technical Guide, section 3.3, describes rectifier–DC-bus–inverter online double conversion and that the load is continuously inverter supplied, with an automatic bypass for overload/internal issues.
* **Published control concept:** Jiao et al. describe a current-magnitude-activated adaptive virtual impedance strategy and analyse stability. This project implements a simplified saturated ramp and filter and does not claim their stability result transfers to this plant.
* **Published control concept:** voltage/current prioritization for GFM fault response is discussed in the IET paper cited below. The 0.95 pu activation and 1.65 slope here are study settings, not standard requirements.
* **Published anti-windup concept:** fault ride-through anti-windup work motivates feeding actuator/current-limit mismatch back to the outer loop. The selected 8 ms tracking value is an assumption.
* **Calculated:** N−1 capacity, active power ceiling and nominal autonomy are arithmetic from the explicit Phase 3 assumptions above.
* **Assumed:** UPS modular rating, conversion efficiencies, battery SOC limits, essential/GPU split, adaptive-impedance range/time constant, reactive-current threshold/slope, and black-start ramp/sequence settings. No product/vendor parameter set was silently combined with the Phase 2 BESS.

The complete source register is [`Phase3_UPS_GFM_Parameter_Audit.csv`](../../data/parameters/Phase3_UPS_GFM_Parameter_Audit.csv).

## References

1. Legrand, *UPS Technical Guide*, section 3.3, Online Double Conversion (VFI), [manufacturer guide PDF](https://ups.legrand.com/media/document/ups-technical-guide-en.pdf).
2. F. Jiao et al., “Adaptive Virtual Impedance-Based Fault Current Limiting Strategy for Grid-Forming Inverters,” *CPSS Transactions on Power Electronics and Applications*, 9(3), 2024, [doi:10.24295/cpsstpea.2024.00015](https://doi.org/10.24295/cpsstpea.2024.00015).
3. “Fault ride-through control based on voltage prioritization for grid-forming converters,” *IET Renewable Power Generation*, [doi:10.1049/rpg2.12682](https://doi.org/10.1049/rpg2.12682).
4. “FRT Capability of Grid-Forming Power Converters: an Anti-Windup Scheme,” *IEEE Transactions on Power Electronics*, [doi:10.1109/TPEL.2024.3424539](https://doi.org/10.1109/TPEL.2024.3424539).
5. H. Li et al., “Adaptive Virtual Inductor-Based Current-Limiting Control Strategy and Transient Stability Design for Grid-Forming Converters Under Symmetrical Grid Faults,” *IET Power Electronics*, 2026, [doi:10.1049/pel2.70237](https://doi.org/10.1049/pel2.70237). This is a more detailed related method; Phase 3's simplified adaptive (R+jX) ramp does not reproduce it.

## Open limitations

This Phase 3 branch does not add wind, solar, AI dispatch, site telemetry, detailed battery electrochemistry, protection relays, harmonics or full-campus switching EMT. Adding the UPS does not correct any retained Phase 2 LV-voltage failure; the campus-voltage screen and critical-load continuity are separate. The final execution record, root-cause corrections, result tables and still-open failures are appended below.

## Final execution record and engineering findings

### Model corrections and retained artifacts

The first full Phase 3 run exposed a state-update defect in `phase3_ups_support.m`: after the UPS SOC and stored-energy update was computed for sample `k`, a conditional reassigned it from the previous sample. This froze the MATLAB reference SOC while the native Simulink model continued integrating. The defective result set and checkpoints were moved intact to `08_Phase3_Results/Phase3_PreEnergyStateCorrection/`; the function was corrected to retain its newly computed energy state and the complete campaign was rerun. The resulting MATLAB/Simulink SOC trace difference is 0, within a 1e-8 audit limit. The pre-correction data are retained as a defect record and are not used in final claims.

The second correction addressed the UPS rectifier input. The prior model incorrectly removed rectifier supply whenever the utility tie opened. The corrected topology leaves the rectifier on the campus AC bus, which a GFM BESS can energize while islanded; the battery then balances missing rectifier energy. The prior topology and results are archived under `08_Phase3_Results/Phase3_PreRectifierTopologyCorrection/` and are excluded from corrected comparisons. This is a supervisory/averaged representation, not a physical UPS switching simulation.

The black-start sequence also had an initial SOC time-index error at the first sample. The pre-correction envelope is retained under `Phase3_PreBlackStartTimeIndexCorrection/`; corrected envelope and checks are the release values.

### Executed audit totals

| Evidence set | Rows/checks | Passed | Failed | Notes |
|---|---:|---:|---:|---|
| Preserved Phase 2 campus checks | 792 | 768 | 24 | Original CSV hash `4C2D7031B7A734BDC0C2A15710E56E147DE766096B39A887FD1D642317ECFB26`; byte-identical to authoritative Phase 2 v0.3.1 |
| Phase 3 UPS/control checks | 540 | 540 | 0 | Does not replace or waive Phase 2 LV sag criteria |
| Native Simulink UPS trace checks | 4 | 4 | 0 | SOC, UPS battery power, critical served power, and unserved power, maximum absolute difference below 1e-8 |
| Phase 3 black-start checks | 8 | 8 | 0 | Averaged supervisory envelope only |
| Main architecture comparison campaign | 105 runs | — | — | 45 original architecture and 60 online-UPS architecture runs |
| Targeted topology/convergence replays | 16 runs | — | — | Four controllers × two impedance sets × 250/125 µs; results are in `Phase3_Island_Topology_Correction.csv` and `Phase3_Island_Topology_Convergence.csv` |

### Phase 2 failure matrix — all 24 remain

The unchanged 0.70 pu / 20 ms screen is the inherited project acceptance criterion. It is not asserted to be a European grid-code requirement. The CSV still records every original failed row.

| Failure class | Failed rows | Observed range | Interpretation and Phase 3 disposition |
|---|---:|---:|---|
| `VoltageSag` | 3 | 104.5–130 ms below 0.70 pu | Fault-on LV voltage limitation; retained |
| `ThreePhaseFault` | 6 | 100 ms below 0.70 pu | Fault-on LV voltage limitation for both load definitions; retained |
| `LineToLineFault` | 6 | 100 ms below 0.70 pu | Fault-on LV voltage limitation for both load definitions; retained |
| `CurrentSaturation` | 1 | 162.5 ms below 0.70 pu | Converter current-limited GFL response; retained |
| `ThreePhaseFault_24ms` | 6 | 24 ms below 0.70 pu vs 20 ms screen | Retained; no acceptance relaxation |
| `IslandReclose` | 2 | No close event for droop and VSM with published Eq. 19 load | Original Phase 2 failures preserved. Phase 3 topology replay closes VSM, while published-load droop remains safely inhibited |

The Phase 3 UPS does not improve the campus PCC or LV voltage acceptance result by virtue of supplying a separate critical bus. The GFL `IslandReclose` case can close at 2.60 s only through the separate dead-bus condition (campus bus <0.10 pu and utility >0.90 pu); it has no island frequency/angle to synchronize. This dead-bus operation is not counted as GFM resynchronization. Original `Droop` and `VSM` failed rows remain present even when a new-architecture replay passes.

### Island, reclose and continuity results

The corrected online-UPS island topology was replayed at 250 and 125 µs for GFL, droop, VSM and enhanced GFM under the recomputed and published Equation 19 load impedances. The unchanged GFM synchronization limits are 0.10 pu voltage difference, 0.15 Hz frequency difference, 6° phase difference, and 80 ms continuous dwell.

At 250 µs, recomputed-load GFM reclose times were 3.15150 s (droop), 3.12475 s (VSM), and 3.12350 s (enhanced GFM). Measured mismatch at close was 0.02109 pu / 0.02661 Hz / 5.170° for droop, 0.02109 pu / 0.03139 Hz / 5.024° for VSM, and 0.02109 pu / 0.03134 Hz / 5.025° for enhanced GFM. All are within the original project thresholds. For published Equation 19 load, VSM and enhanced GFM close at 3.653 s and 3.652 s, with about 0.02225 pu, 0.0032–0.0034 Hz, and 5.89° mismatch. Published-load droop remains inhibited because its required synchronism window is not maintained for the full dwell; no permissive was weakened.

For the recomputed-load island case, the GFM LV bus bottoms near 0.264 pu for 0.25–1.25 ms, then reaches 0.90 pu in about 20.5–21.5 ms. This brief island-transfer dip is reported separately from fault-on and post-fault screens. GFL has no forming source in this case: its modeled LV bus remains essentially dead for 1.6 s until the dead-bus utility close; no GFL island frequency or 0.90 pu island recovery time is reported.

Over the short island test, the original architecture reports 16.477 kWh ENS / 2.600 s interruption for GFL, 1.121 kWh / 1.967 s for droop, and 1.131 kWh / 1.955 s for VSM. The corrected online UPS model reports zero interruption, zero essential-load ENS, and approximately 2.47e-19 kWh total critical ENS (floating-point integration residue) for the four tested controller cases. This demonstrates modeled short-term UPS service, not multi-minute or indefinite autonomy. GPU/noncritical shedding and battery reserve are still bounded.

The targeted 250/125 µs convergence table is provided rather than a blanket convergence claim. Across the four GFM controllers on recomputed impedances, voltage minima/maxima, BESS peak current, and controller frequency changes are small; GFL frequency is marked undefined during dead-bus islanding. The close time is event-quantized by the sample step, so differences near a single sample are not interpreted as physical reclose delay changes.

### UPS energy and power sensitivity

The 11 MWh UPS battery at 90% initial SOC and a 20% floor yields approximately 643.9 s before first total critical-load shortfall at 41.55 MW in the sensitivity run. At the same initial SOC, 8.5 MWh yields 497.6 s; 13 MWh did not reach first shortfall within the 720 s simulation window. At 50% initial SOC, 11 MWh yields 275.9 s. Near the floor, 11 MWh at 21% initial SOC yields only 9.1 s. Thus reserve SOC has a larger practical effect than nominal capacity in near-floor operation.

The 40 MW N−1 power-limit sensitivity is below 41.55 MW demand and produces immediate total critical-demand shortfall; the model still supplies the essential subset for approximately 679 s by curtailing GPU demand first. This does not meet full critical compute service. At 42.5 and 44.55 MW, energy becomes the limiting factor at approximately 643.9 s. The nominal 44.55 MW N−1 limit is calculated from the explicit assumed module capacity and power factor; no vendor rating is claimed.

### Black-start envelope

The corrected supervisory start begins at 0 pu bus voltage with an internal 50 Hz angle reference, ramps over 0.60 s, waits 0.10 s for no-load stability and stages load admission. All eight checks pass. Peak campus BESS power is 47.825 MW, peak current 0.7971 pu, minimum campus BESS SOC 0.49959, minimum UPS SOC 0.89891, and campus voltage reaches 1.0 pu. The critical load stays on dedicated UPS energy until its rectifier input is admitted. This envelope excludes transformer inrush/residual flux, neutral/grounding behavior, breaker arcing, protection relay coordination and UPS switching transients, so it cannot establish a real site black-start capability.

### Native Simulink and scope audit

The native `10_Phase3_Models/Phase3_Online_UPS_Control.slx` was built and run. It contains two named scopes:

- `Campus_Grid_Response`: PCC/LV voltage, GFM frequency, active power, reactive power, converter current, and fault current.
- `UPS_Energy_and_Critical_Load`: UPS state, battery/SOC, critical demand and served power, unserved power, rectifier input, inverter demand, and UPS battery power.

The MATLAB-to-Simulink trace comparison is 4/4 within 1e-8. These checks cover UPS SOC and energy/service channels; they do not prove switching-level voltage quality or whole-campus EMT equivalence.

### Final engineering disposition

**Go** for a subsequent supervisory energy-management interface study using the modeled campus/UPS boundaries. **No-go** for describing this as site-ready, grid-code-compliant, or hardware-validated. Phase 2's 24 failures remain visible; one published-load droop reclosure remains inhibited; UPS autonomy at low SOC and under-capacity N−1 power are explicit limits. The release includes MATLAB/averaged Simulink models and results, but the PLECS file remains the separate inherited module switching bench, not a Phase 3 full-campus/UPS switching model. No AI dispatch, wind or solar is added in this phase.

## Supplemental PLECS UPS module bench — 7 December 2026

This supplemental result is a separate 250 kVA module-level PLECS Blockset bench, not the 50 MW campus/BESS/UPS supervisory model and not part of the 540 Phase 3 campus/UPS checks above. The bench adds 250 µH series inductance and a damped 22 µF / 0.5 Ω per-phase shunt capacitor. Its synthetic 400 V, 50 Hz load is 200 kW base plus a 47.5 kW step at 80 ms. A 20% utility voltage sag is applied from 40 to 55 ms. Averaged cases run at 20 µs controller updates and 2.5 µs Simulink RK4 step with PLECS Discrete State-Space; the switching case runs with a 2.5 µs step. Each case runs for 0.12 s.

| Case | Configured checks |
|---|---:|
| Averaged, SOC 80%, normal | 24/24 pass |
| Averaged, SOC 80%, sag | 24/24 pass |
| Averaged, SOC 25%, sag | 24/24 pass |
| Averaged, SOC 90%, sag | 25/25 pass |
| Switching, SOC 80%, sag | 25/25 pass |
| **Total** | **122/122 pass** |

The 20% utility fault interval has 46.188 V phase-equivalent RMS (0.20 pu). The mean critical-output phase-equivalent envelope during that interval is 230.940 V (1.000 pu) in averaged runs and 231.257 V (1.0014 pu) in switching. Post-fault means, measured over 60–80 ms, are 230.940 V and 231.186 V. The switching envelope ranges from 218.033 to 247.713 V (0.944–1.073 pu) during the fault window, including ripple and transient response; that range is reported separately from the interval mean and from synchronous 50 Hz fundamental RMS. The 15 ms input sag is shorter than one 50 Hz period and is not a test of the retained 20 ms campus undervoltage criterion.

At SOC 25%, battery discharge peaks at 415.560 A, below the assumed 450 A limit. At SOC 90%, charge rejection limits measured battery charging current to effectively zero. Switching phase current peaks at 524.636 A, below the assumed 790.981 A trip threshold. Switching voltage THD peaks at 4.459%, below the project's 5% design target, not a standards limit. The switching DC-link energy residual is 67.534 J (0.1350% of integrated DC-port energy); averaged cases are 5.093–5.094 J (0.0093–0.0105%). Battery current/power, SOC, DC-link bounds, utility breaker response, output regulation and current checks passed under the project assumptions.

The 5 µs and 2.5 µs averaged RK4 quick-check traces are byte-identical (SHA-256 `8B6E9B0BBC103C1E11E1303825FE52A572913B1D97409942E8C7A0FB616980B9`) with 12,001 samples at 10 µs spacing. PLECS Discrete State-Space updates its circuit at the configured 10 µs base, so reducing the Simulink integration step did not change logged PLECS states. This does **not** establish solver-step convergence. Continuous-state sag attempts still have preserved Simulink logging/memory failures; earlier fixed-step attempts retain PLECS/Solver alignment errors. The full error and run history is in [the LC filter solver investigation](Phase3_LC_Filter_Solver_Investigation.md).

The completed fault-on analysis source is [`phase3_audit_lc_filter_fault_on.m`](../../src/06_Phase3_MATLAB/phase3_audit_lc_filter_fault_on.m). Its raw-trace audit CSV, 300 dpi figure, per-case traces/plots, MAT checkpoints, and campaign check tables are under `08_Phase3_Results/Phase3_PLECS_UPS_Development/campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step2p5us_full/`. This bench validates only the specified short event and model configuration; it adds no hardware, grid-code, whole-campus three-phase fault, black-start, or extended autonomy evidence.

