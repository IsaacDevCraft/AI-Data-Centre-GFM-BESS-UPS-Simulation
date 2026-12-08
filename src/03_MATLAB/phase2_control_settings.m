function c = phase2_control_settings(p)
%PHASE2_CONTROL_SETTINGS Study gains for the averaged, positive-sequence PCS.
% All impedance and control output quantities use the common 60 MVA base.
w = 2*pi*p.f_Hz;
c.Rc_pu = p.Rxfr_pu+p.Rfilter_pu;
c.Xc_pu = p.Xxfr_pu+p.Xfilter_pu;
c.innerBandwidth_Hz = 180;
c.Kpi = c.Xc_pu/w*(2*pi*c.innerBandwidth_Hz);
c.Kii = c.Rc_pu*(2*pi*c.innerBandwidth_Hz);
c.innerTracking_s = 0.002;
% A 22 Hz outer-voltage loop was selected from a 18/22/26 Hz sensitivity:
% 22 Hz clears the 20 ms LV sag screen in the current-saturation case for
% both GFM controllers while retaining the 180 Hz inner-loop separation.
c.outerBandwidth_Hz = 22;
% Emulated capacitance for PI shaping of the algebraic network envelope.
% This value belongs to the controller design, independently of the DC link.
c.voltageShaping_s = 0.008;
c.voltageDamping = 0.85;
wV = 2*pi*c.outerBandwidth_Hz;
c.Kpv = 2*c.voltageDamping*wV*c.voltageShaping_s;
c.Kiv = wV^2*c.voltageShaping_s;
c.outerTracking_s = 0.020;
c.connectedVoltageCompensation_deg = 68;
c.islandVoltageCompensation_deg = 14;
c.powerFilter_s = 0.025;
c.freqFilter_s = 0.020;
c.pllBandwidth_Hz = 11;
c.pllDamping = 0.90;
wPLL = 2*pi*c.pllBandwidth_Hz;
c.KpPLL = 2*c.pllDamping*wPLL;
c.KiPLL = wPLL^2;
c.pllTracking_s = 0.015;
c.pllMinimumV_pu = 0.15;
c.pDroop = 0.025;
c.qDroop = 0.05;
c.H_s = 2.5;
c.vsmDamping = 1/c.pDroop;
c.vsmTransientDamping = 70;
c.vsmDampingWashout_s = 0.16;
c.virtualZ_pu = 0.020+1i*0.045;
c.maxFrequencyShift_Hz = 4;
c.currentTripRMS_pu = p.tripAveraged_RMS_pu;
c.dcUnder_V = p.VdcMin_V;
c.dcOver_V = p.VdcMax_V;
c.reactiveSupportSlope = 1.65;
c.currentPriorityBelow_pu = 0.88;
c.lowVoltageLoadKnee_pu = 0.75;
c.zipTimeConstant_s = 0.018;
c.syncVoltage_pu = 0.10;
c.syncFreq_Hz = 0.15;
c.syncAngle_deg = 6;
c.syncDwell_s = 0.080;
c.syncAngleGain = 4;
c.syncFreqLimit_Hz = 1.5;
c.recloseBlend_s = 0.22;
c.islandLoadShedV_pu = 0.88;
c.islandLoadShedTime_s = 0.100;
c.criticalFraction = 0.78;
c.criticalZIP = [0.30,0.20,0.50];
c.auxZIP = [0.55,0.35,0.10];
c.batterySOCGuard = 0.00010;
end
