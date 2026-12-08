function bounds = phase2_fault_screen(p,out)
%PHASE2_FAULT_SCREEN An island-source bound for explicitly reactor-fed faults.
% This diagnostic holds balanced impedances and a 20 kV point of common
% coupling. It does not represent the utility infeed or dynamic fault cases.
Lphysical = 7.5e-3;
LsamePU = (2*pi*60*Lphysical/(34.5^2/100))*p.ZbasePCC_ohm/p.omega;
reactors_mH = sort([2.5,1000*LsamePU,7.5,9,12]);
[configuration,inductance,countR] = ndgrid(1:2,reactors_mH,[0,0.2,1]);
cfg = configuration(:);
L_mH = inductance(:);
fault_R_ohm = countR(:);
names = ["Recomputed";"Printed Eq19 comparison"];
ySecondary = [p.recomputedShunt_G_pu-1i*p.recomputedShunt_B_pu; ...
    p.publishedShunt_G_pu-1i*p.publishedShunt_B_pu];
Yload = ySecondary(cfg);
T = 1+(p.loadTransformer_R_pu+1i*p.loadTransformer_X_pu).*Yload;
YsecondaryReferred = Yload./T;
Zfault = (fault_R_ohm+1i*p.omega*L_mH/1000)/p.ZbasePCC_ohm;
Ytotal = YsecondaryReferred+1./Zfault;
Zfilter = p.Rfilter_pu+p.Rxfr_pu+1i*(p.Xfilter_pu+p.Xxfr_pu);
% Translate ideal DC maximum linear line-line RMS to the 660 V AC base.
bridgeVoltage_pu = p.Vdc_V/(sqrt(2)*p.VacModule_kV*1000);
availablePCC = min([p.Imax_pu./abs(Ytotal), ...
    sqrt((p.Pbatt_MW/p.Sbase_MVA)./real(Ytotal)), ...
    sqrt((p.PCS_MVA/p.Sbase_MVA)./abs(Ytotal)), ...
    bridgeVoltage_pu./abs(1+Zfilter.*Ytotal)],[],2);
availableLV = availablePCC./abs(T);
currentAtRequired_kA = (p.benchmarkSagVoltage_pu*abs(T)).*abs(Ytotal)*p.IbasePCC_kA;
powerAtCap_MW = p.Sbase_MVA*availablePCC.^2.*real(Ytotal);
QAtCap_MVAr = -p.Sbase_MVA*availablePCC.^2.*imag(Ytotal);
currentBound_kA = p.Imax_pu*p.IbasePCC_kA*ones(size(availablePCC));
supportLV = availableLV>=p.benchmarkSagVoltage_pu;
supportMV = availablePCC>=p.mVStudyTarget_pu;
% If the constant on-fault upper bound is below the LV threshold, the sag is
% at least the fault duration, before any post-fault recovery. No time gate
% is assumed for physically interrupting that current.
clearing_ms = [16,20,24,100];
minimumSag_ms = (~supportLV)*clearing_ms;
bounds = table(names(cfg),L_mH,fault_R_ohm,availablePCC,availableLV,currentAtRequired_kA, ...
    powerAtCap_MW,QAtCap_MVAr,currentBound_kA,supportLV,supportMV, ...
    minimumSag_ms(:,1),minimumSag_ms(:,2),minimumSag_ms(:,3),minimumSag_ms(:,4), ...
    'VariableNames',{'Shunt_Set','Reactor_mH','Fault_R_ohm','Optimistic_PCC_pu','Optimistic_LV_pu', ...
    'Current_At_Required_LV_kA','P_At_Ceiling_MW','Q_At_Ceiling_MVAr','Current_Limit_kA', ...
    'LV_Above070_Feasible','PCC_Above072_Feasible','Min_Sag_If_16ms_Fault_ms', ...
    'Min_Sag_If_20ms_Fault_ms','Min_Sag_If_24ms_Fault_ms','Min_Sag_If_100ms_Fault_ms'});
assert(height(bounds)==30 && all(isfinite(availableLV)), ...
    'phase2:FaultScreen','Expected exactly 30 finite analytical fault bounds.');
writetable(bounds,fullfile(out,'Design_50Hz_Analytical_Fault_Bounds.csv'));
end
