# Phase 2 v0.3 European design basis

**Isaac Oguns · Electrical and Control Engineer**

## Scope and sources

Phase 2 is a 50 Hz simulation study of an illustrative German-style distribution connection. The 60 Hz Azizi and Ross reproductions, the Phase 1.1 reconciled design, and their six retained failures remain historical records. The three archive digests and file-by-file integrity checks are recorded in the [preservation manifest](Preserved_Release_SHA256.csv).

| Design input | Source and use |
|---|---|
| 50 Hz nominal synchronous frequency | Bundesnetzagentur’s SMARD describes the Continental European nominal system frequency. This determines the study frequency. [SMARD system frequency](https://www.smard.de/page/en/wiki-article/5884/211056/system-frequency) |
| 110 kV utility / 20 kV campus | Netze BW publishes representative 110 kV and 20 kV network levels in its technical connection information. Actual connection voltage, earthing and point of common coupling require the assigned operator. [Netze BW connection information](https://assets.cdn.netze-bw.de/xytfb1vrn7of/2Wlfhi9ZqAwzxE3GGhLYyE/69c7c12acc086299e950fcfd1e1de82f/technische-anschlussbedingungen-weiterverteiler.pdf) |
| 50 MW campus demand | An assumed whole-facility peak. For scale, Vantage reports 56 MW of critical IT load for its Frankfurt I campus. Its metric and facility are separate from this study. [Vantage Frankfurt I](https://vantage-dc.com/data-center-locations/emea/frankfurt-i-germany/) |
| 660 V AC and 1,250 V nominal DC | Representative voltage class for a 3.75 MVA module. SMA technical data list 660 V AC and 962–1,500 V DC for the SCS 3800 UP at specified conditions. The 1,250 V operating point, 8 kHz switching, protection, controls and battery values are Phase 2 design assumptions. [Manufacturer technical data](https://files.sma.de/downloads/SCS-UP-DS-en-23.pdf) |
| Impedances and 60 Hz benchmark screens | Azizi Table 3, Eq. (19), §4.1.2 and §4.3 supply the original shunts, base network and benchmark screens. Ross supplies independent context on ESS and large load frequency behavior. [Azizi et al.](https://doi.org/10.1016/j.ijepes.2026.111638) · [Ross et al.](https://doi.org/10.1109/ACCESS.2026.3666746) |
| Droop and virtual synchronous machine forms | WECC library specifications illustrate the two controller families. Their settings and approvals apply to their own models. [WECC approved model list](https://www.wecc.org/sites/default/files/documents/progress_report/2025/Approved%20Dynamic%20Models%20May%202025.pdf) · [REGFM_B1](https://www.wecc.org/sites/default/files/documents/products/2024/Virtual%20Synchronous%20Machine%20Grid-Forming%20Inverter%20Model%20Specification-REGFM_B1.pdf) |
| Workload shape | Experimental work reports subsecond variation at the GPU node, and NLR documents the importance of time scale and aggregation. Phase 2 uses constructed campus time series, with no measured-site calibration. [Experimental AI load dataset](https://www.nature.com/articles/s41597-026-07496-6) · [NLR modeling framework](https://docs.nlr.gov/docs/fy26osti/97716.pdf) |
| Battery equivalent circuit | The 1RC Thévenin topology is conventional. Cell/module resistances, voltage curves and temperature behavior need pulse-test identification. [MathWorks HPPC methodology](https://www.mathworks.com/help/simscape-battery/ug/battery-cell-characterization-for-ev.html) |
| Filter architecture | The initial study uses a single series coupling inductance. Published LCL results illustrate why adding a capacitor introduces a resonance and specific damping requirements. [Peña-Alzola et al.](https://pureportal.strath.ac.uk/files/91561768/Pena_Alzola_etal_IEEE_TOII_2014_Robust_design_of_LCL_filters_for_active_damping_in_grid.pdf) |

## Campus, transformer and module boundaries

The utility is a 110 kV source behind a nominal 2 × 63 MVA, 110/20 kV transformer concept and equivalent network impedance. The 20 kV PCC is the campus interface. Four 16 MVA, 20/0.4 kV service transformers are represented by an aggregate load-side impedance on the 60 MVA base. Sixteen converter modules of 3.75 MVA share the PCC through their 20/0.66 kV PCS transformer interfaces. Each module represents 3.125 MW of battery power and 6.25 MWh of nominal battery energy. Allocation across modules is ideal in the full-campus study. The converter bench models one electrical module.

The nominal grid strength is SCR 10 and X/R 10 on the 60 MVA converter base. The weak-grid sensitivity uses SCR 2 with the same ratio. The pair of hypothetical 63 MVA utility transformers contributes about 0.04762 pu of the nominal equivalent grid reactance. The remaining upstream/grid impedance is implicit in the SCR equivalent, which prevents counting that leakage a second time. Transformer polarity, vector groups, tolerances, zero-sequence paths, tap changer and relay data require site confirmation. The study treats three-wire converter terminals separately from the grounded load-transformer design concept.

## Frequency and base transposition

With three-phase power base $S_b$ and line-to-line RMS base $V_b$, use $Z_b=V_b^2/S_b$ and $I_b=S_b/(\sqrt 3 V_b)$. At constant physical L and C, $X_L=2\pi fL$ and $|X_C|=1/(2\pi fC)$. Frequency reduction from 60 to 50 Hz therefore multiplies inductive ohms by 5/6 and capacitive ohms by 6/5. To preserve the same ohmic reactance at 50 Hz, multiply either physical L or physical C by 6/5. To carry an old per-unit reactance onto changed voltage and power bases, use

$$
L_{\text{new}}=\frac{X_{L,\text{old pu}} Z_{b,\text{new}}}{2\pi f_{\text{new}}},\qquad
C_{\text{new}}=\frac{1}{2\pi f_{\text{new}} |X_{C,\text{old pu}}| Z_{b,\text{new}}}.
$$

The 7.5 mH Phase 1 reactor is a comparison point. Preserving its physical inductance at the new campus base gives a different impedance from preserving its Phase 1 per-unit value. The new 65 µH PCS coupling element is on the 660 V converter side. Its function and base are distinct from the inherited line-reactor comparison. The DC link is primarily selected from DC energy and transient power balance. It does not get transposed by AC frequency alone. [Executed 50 Hz design calculations](../../../data/validation/phase3/Design_Calculations.csv)

An independent power-consistent scaling of 250 MW at 0.98 lagging to 50 MW gives $Q=50\tan[\arccos(0.98)]$. The 60 MVA base gives $G=P/S_b$ and $B=Q/S_b$ with $Y=G-jB$. The printed shunts are first converted back to their implied Phase 1 MW and MVAr, then multiplied by 50/250. This preserves their discrepancy and effective power factor. Interpreting the resulting larger conductance as a 50 MW measured facility would distort the comparison. [Load-admittance calculations](../../../RELEASE_CONTENTS.md#preserved-outside-this-compact-candidate)

## Inner current loop and DC headroom

The series coupling and transformer impedances form the module RL design plant. With voltage and synchronous-frame cross-term feedforward, $G_i(s)=1/(Ls+R)$. A continuous PI with $k_p=L\omega_c$ and $k_i=R\omega_c$ gives an ideal first-order loop after pole cancellation, with $\omega_c=2\pi(250\ \mathrm{Hz})$. The 8 kHz carrier provides 32 carrier cycles per 250 Hz period. This analytical tuning is a starting design, and its switching implementation and discrete delays are evaluated separately. A one-step delay, filter tolerance, line impedance and control saturation change the pole and phase margin. A voltage loop must remain slower than the current loop. The series L has no LCL capacitor mode, so an LCL resonance damper is unnecessary in this topology.

The line-to-line RMS voltage cap for ideal min–max injection in linear modulation is $V_{dc}/\sqrt2$. The nominal and low-voltage bounds are checked against the series-impedance voltage demand at rated battery output and 0.98 lagging PF. The simplified worst-case local ripple estimate is $\Delta i_{pp}\lesssim V_{dc}/(4Lf_s)$ for the 65 µH coupling element. The 1.10 pu RMS reference limiter, any averaged RMS protective trip, and the switching bench's separate phase-current protective threshold represent different quantities. Device SOA, thermal losses and gate-driver hardware reaction times are open.

The DC-link energy is $E_C=\tfrac12 C_{dc}V_{dc}^2$, with $C_{dc}V_{dc}dV_{dc}/dt=P_{bat,dc}-P_{bridge,dc}$. For discharge-positive battery current, the 1RC model is $V_t=V_{oc}(z)-R_0i-v_1$, $\dot v_1=-v_1/\tau+R_1i/\tau$, and $\dot z=-i/(3600Q_{Ah})$ before explicit efficiency or SOC guard logic. The open-circuit voltage model is linear and hypothetical. An initialized-regulated DC operating point is required for the module simulations. Precharge component sizing and a live restoration sequence require separate work.

## Protection and evidence boundary

The 0.70 pu for at most 20 ms criterion is an inherited paper-derived **480 V LV** reference screen. Phase 2 uses its normalized value as an engineering comparator at the 400 V service bus. The 0.72 pu PCC screen has a separate base and purpose. A 50 Hz cycle is exactly 20 ms and leaves zero timing margin. A credible real clearing budget must include detection, relay decision, breaker current interruption, threshold measurement and any post-isolation sag. Illustrative scheduled clearing experiments are conditional simulations. European grid-code qualification requires the actual connection agreement, applicable site limits and validated models. [Azizi et al.](https://doi.org/10.1016/j.ijepes.2026.111638) · [ITI equipment envelope application note](https://www.sec.gov/Archives/edgar/data/1107694/000119312509108649/dex101.htm)

