function p = phase2_parameters()
%PHASE2_PARAMETERS Separate 50 Hz European campus and module design basis.
p.f_Hz = 50;
p.omega = 2*pi*p.f_Hz;
p.Sbase_MVA = 60;
p.Vutility_kV = 110;
p.Vpcc_kV = 20;
p.VacModule_kV = 0.660;
p.Vpcs_kV = p.VacModule_kV;
p.Vload_kV = 0.400;
p.ZbasePCC_ohm = p.Vpcc_kV^2/p.Sbase_MVA;
p.IbasePCC_kA = p.Sbase_MVA/(sqrt(3)*p.Vpcc_kV);
p.LOAD_MW = 50;
p.loadPF = 0.98;
p.loadTransformer_X_pu = 0.06*p.Sbase_MVA/64;
p.loadTransformer_R_pu = 0.006;
p.utilityTransformer_MVA_each = 63;
p.utilityTransformer_N_parallel = 2;
p.utilityTransformer_X_on_own_base_pu = 0.10;
p.utilityTransformer_R_on_own_base_pu = 0.005;
p.gridSCR = 10;
p.weakSCR = 2;
p.gridXR = 10;

p.PCS_MVA = 60;
p.Pbatt_MW = 50;
p.Ebatt_MWh = 100;
p.nModules = 16;
p.module_MVA = p.PCS_MVA/p.nModules;
p.module_battery_MW = p.Pbatt_MW/p.nModules;
p.module_battery_MWh = p.Ebatt_MWh/p.nModules;
p.moduleZ_ohm = p.VacModule_kV^2/p.module_MVA;
p.moduleI_rms_A = p.module_MVA*1e6/(sqrt(3)*p.VacModule_kV*1e3);
p.Xxfr_pu = 0.06;
p.Rxfr_pu = 0.008;
p.moduleTransformer_MVA = 4;
p.Lfilter_H = 65e-6;
p.Rfilter_ohm = 0.9e-3;
p.Xfilter_pu = p.omega*p.Lfilter_H/p.moduleZ_ohm;
p.Rfilter_pu = p.Rfilter_ohm/p.moduleZ_ohm;
p.moduleTransformerLeakage_H = p.Xxfr_pu*p.moduleZ_ohm/p.omega;
p.moduleTransformerResistance_ohm = p.Rxfr_pu*p.moduleZ_ohm;
p.fPWM_Hz = 8000;
p.Imax_pu = 1.10;
p.tripAveraged_RMS_pu = 1.35;
p.phaseTrip_A = 1.55*sqrt(2)*p.moduleI_rms_A;
p.Vdc_V = 1250;
p.VdcMin_V = 1000;
p.VdcMax_V = 1450;
p.CdcModule_F = 0.06;
p.Cdc_F = p.CdcModule_F*p.nModules;
p.ocvOffset_V = 1150;
p.ocvSlope_V = 160;
p.RbatModule_ohm = 0.010;
p.RpolarModule_ohm = 0.003;
p.Rbat_eq_ohm = p.RbatModule_ohm/p.nModules;
p.Rpolar_eq_ohm = p.RpolarModule_ohm/p.nModules;
p.tauPolar_s = 0.10;
p.module_Ah = 5000;
p.batt_Ah = p.module_Ah*p.nModules;
p.socMin = 0.20;
p.socMax = 0.90;
p.etaCharge = 0.98;
p.etaDischarge = 0.98;

% The independently recomputed 250 MW/0.98 PF case is scaled to 50 MW.
% The printed comparison receives the same 50/250 load scale factor.
p.recomputedShunt_G_pu = p.LOAD_MW/p.Sbase_MVA;
p.recomputedShunt_B_pu = p.recomputedShunt_G_pu*tan(acos(p.loadPF));
p.publishedShunt_G_pu = (100/0.243)*(p.LOAD_MW/250)/p.Sbase_MVA;
p.publishedShunt_B_pu = (100/1.47744)*(p.LOAD_MW/250)/p.Sbase_MVA;
p.benchmarkSagVoltage_pu = 0.70;
p.benchmarkSagTime_s = 0.020;
p.mVStudyTarget_pu = 0.72;
p.longFault_s = 0.100;

% Inner-loop continuous design model with grid-voltage and cross-term feedforward.
p.moduleCurrentBW_Hz = 250;
p.moduleCurrentKp_VperA = 2*pi*p.moduleCurrentBW_Hz* ...
    (p.Lfilter_H+p.moduleTransformerLeakage_H);
p.moduleCurrentKi_VperAs = 2*pi*p.moduleCurrentBW_Hz* ...
    (p.Rfilter_ohm+p.moduleTransformerResistance_ohm);
p.moduleInnerTracking_s = 1/(2*pi*p.moduleCurrentBW_Hz);
end
