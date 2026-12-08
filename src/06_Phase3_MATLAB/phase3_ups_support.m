function trace = phase3_ups_support(trace,c,dt)
%PHASE3_UPS_SUPPORT Reduced-order online UPS DC-energy and service model.
% Input Critical_Electrical_MW is the AC rectifier input resolved by the
% campus phasor plant. The output inverter is continuously on-line.
n = height(trace);
soc = zeros(n,1); energy = zeros(n,1); pBat = zeros(n,1);
pRect = zeros(n,1); pServed = zeros(n,1); pUnserved = zeros(n,1);
pEssential = zeros(n,1); pEssentialUnserved=zeros(n,1);
pGpuDemand=zeros(n,1); pGpuServed=zeros(n,1); pGpuShed=zeros(n,1);
vOut = ones(n,1); iPu = zeros(n,1); pResidual = zeros(n,1);
eResidual = zeros(n,1); soc(1) = c.upsSOCInitial;
energy(1) = soc(1)*c.upsBattery_MWh;
dt_h = dt/3600;
for k=1:n
    demand=max(0,trace.Critical_Demand_MW(k));
    acAvailable=max(0,trace.Critical_Electrical_MW(k));
    rectDc=acAvailable*c.upsEtaRectifier;
    pRect(k)=acAvailable;
    pDisEnergy=max(0,(energy(k)-c.upsSOCMin*c.upsBattery_MWh)*c.upsEtaDischarge/max(dt_h,eps));
    pChargeEnergy=max(0,(c.upsSOCMax*c.upsBattery_MWh-energy(k))/c.upsEtaCharge/max(dt_h,eps));
    pDisMax=min(c.upsBatteryPower_MW,pDisEnergy);
    pChgMax=min(c.upsBatteryPower_MW,pChargeEnergy);
    pAvailable=min(c.upsNminus1_MW,max(0,(rectDc+pDisMax)*c.upsEtaInverter));
    essentialDemand=c.upsEssentialShare*demand;
    gpuDemand=(1-c.upsEssentialShare)*demand;
    pEssential(k)=min(essentialDemand,pAvailable);
    pGpuDemand(k)=gpuDemand;
    pGpuServed(k)=min(gpuDemand,max(0,pAvailable-pEssential(k)));
    pServed(k)=pEssential(k)+pGpuServed(k);
    pBatReq=pServed(k)/c.upsEtaInverter-rectDc;
    pBat(k)=min(pDisMax,max(-pChgMax,pBatReq));
    pAvailable=min(c.upsNminus1_MW,max(0,(rectDc+pBat(k))*c.upsEtaInverter));
    pEssential(k)=min(essentialDemand,pAvailable);
    pGpuServed(k)=min(gpuDemand,max(0,pAvailable-pEssential(k)));
    pServed(k)=pEssential(k)+pGpuServed(k);
    pUnserved(k)=max(0,demand-pServed(k));
    pEssentialUnserved(k)=max(0,essentialDemand-pEssential(k));
    pGpuShed(k)=max(0,gpuDemand-pGpuServed(k));
    if pEssentialUnserved(k)>max(1e-6,1e-4*essentialDemand)
        vOut(k)=pEssential(k)/max(essentialDemand,eps); % service envelope, not EMT voltage
    end
    iPu(k)=pServed(k)/c.upsNminus1_MVA; % on available N-1 apparent-power base
    pDcUsed=pServed(k)/c.upsEtaInverter;
    pResidual(k)=pDcUsed-rectDc-pBat(k);
    if k<n
        if pBat(k)>=0
            energy(k+1)=energy(k)-pBat(k)/c.upsEtaDischarge*dt_h;
        else
            energy(k+1)=energy(k)-pBat(k)*c.upsEtaCharge*dt_h;
        end
        energy(k+1)=min(c.upsSOCMax*c.upsBattery_MWh,max(c.upsSOCMin*c.upsBattery_MWh,energy(k+1)));
        soc(k+1)=energy(k+1)/c.upsBattery_MWh;
        if pBat(k)>=0
            ledger=(energy(k+1)-energy(k))+pBat(k)/c.upsEtaDischarge*dt_h;
        else
            ledger=(energy(k+1)-energy(k))+pBat(k)*c.upsEtaCharge*dt_h;
        end
        eResidual(k)=ledger;
    end
end
trace.UPS_Rectifier_Input_MW=pRect;
trace.UPS_Battery_Power_MW=pBat;
trace.UPS_SOC=soc;
trace.UPS_Energy_MWh=energy;
trace.UPS_Critical_Served_MW=pServed;
trace.UPS_Critical_Unserved_MW=pUnserved;
trace.UPS_Essential_Served_MW=pEssential;
trace.UPS_Essential_Unserved_MW=pEssentialUnserved;
trace.UPS_GPU_Demand_MW=pGpuDemand;
trace.UPS_GPU_Served_MW=pGpuServed;
trace.UPS_GPU_Load_Shed_MW=pGpuShed;
trace.UPS_Output_Voltage_Envelope_pu=vOut;
trace.UPS_Inverter_Current_pu=iPu;
trace.UPS_DC_Power_Residual_MW=pResidual;
trace.UPS_Energy_Ledger_Residual_MWh=eResidual;
trace.UPS_Rectifier_DC_Power_MW=max(0,trace.UPS_Rectifier_Input_MW*c.upsEtaRectifier);
trace.UPS_Inverter_DC_Power_MW=trace.UPS_Critical_Served_MW/c.upsEtaInverter;
end
