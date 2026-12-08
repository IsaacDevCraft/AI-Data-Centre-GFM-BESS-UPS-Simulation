function c = phase3_control_settings(p)
%PHASE3_CONTROL_SETTINGS Phase 3 settings, anchored to the v0.3.1 baseline.
% Existing droop/VSM settings are inherited unchanged. Enhanced GFM fields
% are separate, explicitly labelled engineering assumptions.
c = phase2_control_settings(p);
c.upsEnabled = true;
c.upsRating_MVA = 48;                 % assumed aggregate online UPS nameplate
c.upsNminus1_MVA = 45;                % 16 x 3 MVA, one module unavailable
c.upsPowerFactor = 0.99;              % assumed rectifier/inverter capability
c.upsNminus1_MW = c.upsNminus1_MVA*c.upsPowerFactor;
c.upsBattery_MWh = 11;                % energy sized from 10-min reserve target
c.upsBatteryPower_MW = c.upsNminus1_MW;
c.upsEssentialShare = 0.10;            % engineering assumption: control/network load
c.upsGpuShare = 0.90;                   % synthetic interruptible compute share
c.upsSOCInitial = 0.90;
c.upsSOCMin = 0.20;
c.upsSOCMax = 0.90;
c.upsEtaRectifier = 0.985;             % assumption pending vendor-specific data
c.upsEtaInverter = 0.985;              % assumption pending vendor-specific data
c.upsEtaDischarge = 0.98;              % inherited battery efficiency hypothesis
c.upsEtaCharge = 0.98;
c.upsRectifierRamp_s = 0.20;           % assumed reconnection soft-start
c.upsInputVoltageFloor_pu = 0.05;      % current-limit regularizer, not trip setting

% Enhanced GFM: adaptive virtual impedance is added only when current rises.
c.enhancedVirtualZMax_pu = 0.08 + 1i*0.18; % assumed on the existing 60 MVA base
c.enhancedVirtualIth_pu = 0.80*p.Imax_pu;
c.enhancedVirtualZT_s = 0.010;
c.enhancedReactivePriorityVoltage_pu = 0.95;
c.enhancedReactiveSupportSlope = 1.65; % pu current / pu voltage deviation
c.enhancedOuterTracking_s = 0.008;     % anti-windup back-calculation time

% Preserve v0.3.1 boundaries and synchronism permissives exactly.
assert(p.Pbatt_MW==50 && p.Imax_pu==1.10,'phase3:BaselineLimit','BESS power/current limit changed.');
assert(c.syncVoltage_pu==0.10 && c.syncFreq_Hz==0.15 && c.syncAngle_deg==6 && ...
    c.syncDwell_s==0.080,'phase3:SyncWindow','Baseline synchronism permissives changed.');
end
