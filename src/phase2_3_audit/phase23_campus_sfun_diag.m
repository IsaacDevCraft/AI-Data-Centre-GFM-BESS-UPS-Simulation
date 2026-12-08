function phase23_campus_sfun_diag(block)
%PHASE23_CAMPUS_SFUN Reconciled discrete positive-sequence averaged model.
% Network algebra, BESS current control, battery/DC link, UPS rectifier and
% storage, campus loads, and protection states are advanced at each sample.
setup(block);
end

function setup(block)
block.NumDialogPrms = 1;
cfg = block.DialogPrm(1).Data;
block.NumInputPorts = 0;
block.NumOutputPorts = 1;
block.OutputPort(1).Dimensions = 28;
block.OutputPort(1).DatatypeID = 0;
block.OutputPort(1).Complexity = 'Real';
block.OutputPort(1).SamplingMode = 'Sample';
block.SampleTimes = [cfg.dt 0];
block.SimStateCompliance = 'DefaultSimState';
block.RegBlockMethod('PostPropagationSetup',@postPropagationSetup);
block.RegBlockMethod('InitializeConditions',@initialize);
block.RegBlockMethod('Outputs',@outputs);
block.RegBlockMethod('Update',@update);
end

function postPropagationSetup(block)
% Level-2 MATLAB S-functions must create DWork vectors after propagation.
block.NumDworks = 1;
block.Dwork(1).Name = 'CampusState';
block.Dwork(1).Dimensions = 30;
block.Dwork(1).DatatypeID = 0;
block.Dwork(1).Complexity = 'Real';
block.Dwork(1).UsedAsDiscState = true;
end

function initialize(block)
cfg=block.DialogPrm(1).Data;
block.Dwork(1).Data=initializeCampusState(cfg);
end

function outputs(block)
cfg=block.DialogPrm(1).Data;
x=block.Dwork(1).Data;
[y,~]=campusStep(cfg,x,block.CurrentTime);
block.OutputPort(1).Data=y;
end

function update(block)
cfg=block.DialogPrm(1).Data;
x=block.Dwork(1).Data;
[~,xnext]=campusStep(cfg,x,block.CurrentTime);
block.Dwork(1).Data=xnext;
end

function [y,xn]=campusStep(cfg,x,t)
p=cfg.p; c=cfg.c; a=cfg.a; dt=cfg.dt;
bessOn=ismember(cfg.architecture,["B_GFM_BESS","D_Coordinated"]);
upsOn=ismember(cfg.architecture,["C_UPS","D_Coordinated"]);
assert(cfg.controller=="Droop",'phase23:ControllerNotReconciled', ...
    'This Phase 2.3 matched-kernel S-function currently validates Droop only.');
% State indices are documented in the model notes and README.
i1=complex(x(1),x(2)); soc=x(3); vdc=x(4); polar=x(5);
pFilt=x(6); qFilt=x(7); thetaB=x(9);
upsClosed=x(10)>0.5; uvTimer=x(11); recoveryTimer=x(12);
rampStart=x(13); upsEnergy=x(14); upsSOC=x(15); upsDCV=x(16);
gridConnected=x(17)>0.5; syncDwell=x(18); auxConnected=x(19)>0.5;
locked=x(20)>0.5; gridAngle=x(21); wasLimited=x(22)>0.5;
outerIntegral=complex(x(25),x(26));
innerIntegral=complex(x(27),x(28));
initialInternalV=x(29);
zipRms=x(30);

% Exogenous utility profile and campus demand.
gridFrequency=p.f_Hz-frequencyDip(t,a);
utilityV=1.0;
if t>=a.event_s && t<a.event_s+a.voltageSagDuration_s-1e-11
    utilityV=a.voltageSag_pu;
end
utility=utilityV*exp(1i*gridAngle);
faultOn=t>=a.event_s-1e-11 && t<a.event_s+a.faultDuration_s-1e-11;
[criticalDemand,auxDemand]=campusLoad(t,p,c,a);
dispatch=a.dispatchInitial_MW;
if t>=a.event_s-1e-11, dispatch=a.dispatchEvent_MW; end
if t>=a.secondEvent_s-1e-11, dispatch=a.dispatchSecond_MW; end
if ~bessOn, dispatch=0; end

if ~isinf(a.island_s) && t>=a.island_s-1e-11
    gridConnected=false;
end
requestClose=~gridConnected && t>=a.reclose_s-1e-11;

% UPS input breaker state machine: 2 ms undervoltage delay, 100 ms
% qualified recovery dwell, and a 200 ms rectifier ramp.
if upsOn
    if upsClosed
        if zipRms<c.upsOpenThreshold_pu
            uvTimer=uvTimer+dt;
        else
            uvTimer=0;
        end
        if uvTimer>=c.upsInputOpenDelay_s-dt/3
            upsClosed=false;
            recoveryTimer=0;
            rampStart=-1e9;
        end
    else
        qualified=zipRms>=c.upsRestoreThreshold_pu && ...
            utilityV>=c.upsRestoreThreshold_pu && ...
            abs(gridFrequency-p.f_Hz)<=c.syncFreq_Hz;
        if qualified, recoveryTimer=recoveryTimer+dt; else, recoveryTimer=0; end
        if recoveryTimer>=c.upsRestoreDwell_s-dt/3
            upsClosed=true; rampStart=t; uvTimer=0; recoveryTimer=0;
        end
    end
    if ~upsClosed, rectRamp=0;
    elseif rampStart>-1e8, rectRamp=clamp((t-rampStart)/c.upsRectifierRamp_s,0,1);
    else, rectRamp=1;
    end
else
    rectRamp=0;
end

% Two-sequence network matched to the MATLAB plant for balanced and
% line-to-line disturbances, including the complex fault impedance.
yGrid=a.SCR*sqrt(1+p.gridXR^2)/(1+1i*p.gridXR);
zT=p.serviceTransformerZ_pu+p.campusDistributionZ_pu;
phase=exp(1i*2*pi/3);
toABC=[1,1;phase^2,phase;phase,phase^2];
fromABC=toABC'/3;
noFault=zeros(2);
if a.faultType==1
    faultMatrix=eye(2)/a.faultZ_pu;
elseif a.faultType==2
    edge=[0;1;-1];
    faultMatrix=fromABC*(edge*edge')*toABC/a.faultZ_pu;
else
    faultMatrix=noFault;
end
if cfg.loadSet=="Recomputed"
    yRated=p.recomputedShunt_G_pu-1i*p.recomputedShunt_B_pu;
else
    yRated=p.publishedShunt_G_pu-1i*p.publishedShunt_B_pu;
end
loadPF=real(yRated)/max(abs(yRated),eps);
if upsOn
    recharging=0;
    if upsClosed && zipRms>=0.95 && upsSOC<c.upsSOCMax-1e-8
        recharging=min(c.upsChargePowerMax_MW, ...
            (c.upsSOCMax-upsSOC)*c.upsBattery_MWh*3600/c.upsRechargeTau_s);
    end
    rectReq=criticalDemand/(c.upsEtaRectifier*c.upsEtaInverter)+ ...
        recharging/c.upsEtaRectifier;
    rectLimit=c.upsNminus1_MVA*loadPF*max(c.upsInputVoltageFloor_pu,zipRms)* ...
        c.upsModuleAcCurrentLimit_pu;
    rectLimit=min(rectLimit,c.upsRectifierDCCurrentMax_A*upsDCV/1e6/c.upsEtaRectifier);
    rectP=min(rectReq,rectLimit)*rectRamp;
    if ~upsClosed,rectP=0;end
    rectQ=rectP*tan(acos(clamp(loadPF,-1,1)));
    vRect=max(1,c.upsInputVoltageFloor_pu);
    yCrit=conj((rectP+1i*rectQ)/p.Sbase_MVA)/vRect^2;
else
    yCrit=yRated*criticalDemand/p.LOAD_MW*zipScale(c.criticalZIP,zipRms,c);
end
yAux=yRated*auxDemand/p.LOAD_MW*zipScale(c.auxZIP,zipRms,c)*double(auxConnected);
yUtility=yGrid*double(gridConnected);
yLoad=yCrit+yAux;yReferred=0;faultCurrent=zeros(2,1);
actualFault=noFault;if faultOn,actualFault=faultMatrix;end
driving=[i1+yUtility*utility;0];
for it=1:40
    yLoad=yCrit+yAux;
    ratio=1+zT*yLoad;
    yReferred=yLoad/ratio;
    nodeY=yUtility+yReferred;
    if a.faultType==2 && faultOn
        vv=(nodeY*eye(2)+actualFault)\driving;
    else
        den=nodeY+actualFault(1,1);
        if abs(den)<eps,vv=[0;0];else,vv=[driving(1)/den;0];end
    end
    v1=vv(1);v2=vv(2);lv=vv/ratio;
    faultCurrent=actualFault*vv;
    if upsOn
        actualRect=p.Sbase_MVA*sum(abs(lv).^2)*real(yCrit);
        if actualRect<=rectP*(1+1e-10),break;end
        yCrit=yCrit*rectP/max(actualRect,eps);
    else
        break
    end
end
vMag=abs(v1);pccMin=min(abs(toABC*vv));lvMin=min(abs(toABC*lv));
lvRmsSquared=sum(abs(lv).^2);
% Save the solved LV measurement for breaker logic on the next sample.
lvMeasured=lvMin;
zipFilter=-expm1(-dt/c.zipTimeConstant_s);
zipRms=zipRms+zipFilter*(sqrt(lvRmsSquared)-zipRms);
iGrid=([utility;0]-vv)*yUtility;
iLoad=vv*yReferred;
sAc=v1*conj(i1);
sGrid=sum(vv.*conj(iGrid));
sLoad=lvRmsSquared*conj(yLoad);
pFault=real(sum(vv.*conj(faultCurrent)));
transformLoss=real(zT)*sum(abs(iLoad).^2);
criticalElectrical=p.Sbase_MVA*lvRmsSquared*real(yCrit);

% UPS storage, DC-link and output power share the same sample-by-sample
% energy balance; output voltage envelope is limited by served power.
upsBatteryMW=0;upsService=0;upsUnserved=0;upsResidual=0;
if upsOn
    rectifierDC=criticalElectrical*c.upsEtaRectifier;
    inverterRequest=criticalDemand/c.upsEtaInverter;
    dcCorrection=c.upsDCLinkAggregate_F*upsDCV*(c.upsDCLink_V-upsDCV)/0.010/1e6;
    batteryV=600+125*upsSOC;
    dischargeLimit=min([c.upsBatteryPower_MW, ...
        c.upsOnlineNminus1Modules*c.upsModuleBatteryDCCurrent_A*batteryV/1e6, ...
        c.upsBatteryDischargePowerMax_MW]);
    chargeLimit=min(c.upsChargePowerMax_MW, ...
        c.upsOnlineNminus1Modules*c.upsModuleBatteryChargeCurrent_A*batteryV/1e6);
    dt_h=dt/3600;
    eDis=max(0,(upsEnergy-c.upsSOCMin*c.upsBattery_MWh)*c.upsEtaDischarge/max(dt_h,eps));
    eChg=max(0,(c.upsSOCMax*c.upsBattery_MWh-upsEnergy)/(c.upsEtaCharge*max(dt_h,eps)));
    dcRequest=inverterRequest-rectifierDC+dcCorrection;
    if dcRequest>=0,pBatReq=dcRequest/c.upsEtaDischarge;
    else,pBatReq=dcRequest*c.upsEtaCharge;end
    upsBatteryMW=clamp(pBatReq,-min(chargeLimit,eChg),min(dischargeLimit,eDis));
    if upsBatteryMW>=0,batteryBus=c.upsEtaDischarge*upsBatteryMW;
    else,batteryBus=upsBatteryMW/c.upsEtaCharge;end
    available=max(0,rectifierDC+batteryBus);
    upsService=min([criticalDemand,c.upsNminus1_MW,available*c.upsEtaInverter]);
    upsUnserved=max(0,criticalDemand-upsService);
    inverterDC=upsService/c.upsEtaInverter;
    upsResidual=rectifierDC+batteryBus-inverterDC;
    eCap=0.5*c.upsDCLinkAggregate_F*upsDCV^2;
    upsDCV=sqrt(max(0,2*max(0,eCap+upsResidual*1e6*dt)/c.upsDCLinkAggregate_F));
    if upsBatteryMW>=0,upsEnergy=upsEnergy-upsBatteryMW/c.upsEtaDischarge*dt_h;
    else,upsEnergy=upsEnergy-upsBatteryMW*c.upsEtaCharge*dt_h;end
    upsEnergy=clamp(upsEnergy,c.upsSOCMin*c.upsBattery_MWh,c.upsSOCMax*c.upsBattery_MWh);
    upsSOC=upsEnergy/c.upsBattery_MWh;
else
    upsService=min(criticalDemand,criticalElectrical);
    upsUnserved=max(0,criticalDemand-upsService);
end

% BESS control ported from the MATLAB averaged plant: GFM voltage PI,
% current-reference limit, inner current PI, modulation saturation, and
% filter-current update. This matched branch is restricted to Droop until
% the VSM/GFL/EnhancedGFM states have been reconciled separately.
if bessOn && ~locked
    activeRef=dispatch/p.Sbase_MVA;
    if ~gridConnected
        activeRef=min(p.Pbatt_MW,criticalDemand+auxDemand*double(auxConnected))/p.Sbase_MVA;
    end
    converterLossReserve_MW=p.Sbase_MVA*c.Rc_pu*p.Imax_pu^2;
    acBatteryLimit_MW=max(0,p.Pbatt_MW-converterLossReserve_MW);
    allowedDischarge=acBatteryLimit_MW/p.Sbase_MVA* ...
        clamp((soc-p.socMin)/c.batterySOCGuard,0,1);
    allowedCharge=acBatteryLimit_MW/p.Sbase_MVA* ...
        clamp((p.socMax-soc)/c.batterySOCGuard,0,1);
    pError=clamp(activeRef,-allowedCharge,allowedDischarge)-pFilt;
    if wasLimited && vMag<0.65,pError=0.25*pError;end
    freqDev=clamp(p.f_Hz*c.pDroop*pError,-c.maxFrequencyShift_Hz,c.maxFrequencyShift_Hz);
    eMagnitude=initialInternalV-c.qDroop*qFilt;
    rotation=exp(-1i*thetaB);
    voltageCompensation=exp(-1i*deg2rad(c.connectedVoltageCompensation_deg));
    eVoltage=(eMagnitude-(v1+c.virtualZ_pu*i1)*rotation)*voltageCompensation;
    iRaw=(c.Kpv*eVoltage+outerIntegral)/rotation;
    [iRef,isLimited,~,powerLimit]=currentReference(iRaw,v1,p, ...
        allowedCharge,allowedDischarge,c.currentPriorityBelow_pu);
    outerAntiWindup=(iRef-iRaw)*exp(-1i*thetaB)/c.outerTracking_s;
    outerIntegral=outerIntegral+dt*(c.Kiv*eVoltage+outerAntiWindup);
    eCurrent=(iRef-i1)*exp(-1i*thetaB);
    seriesZ=c.Rc_pu+1i*c.Xc_pu;
    uRaw=v1+seriesZ*i1+(c.Kpi*eCurrent+innerIntegral)*exp(1i*thetaB);
    uLimit=max(0.05,vdc/(sqrt(2)*p.Vpcs_kV*1000)-abs(v2));
    u=uRaw*min(1,uLimit/max(abs(uRaw),eps));
    innerAntiWindup=(u-uRaw)*exp(-1i*thetaB)/c.innerTracking_s;
    innerIntegral=innerIntegral+dt*(c.Kii*eCurrent+innerAntiWindup);
    iNext=i1+dt*(2*pi*p.f_Hz/c.Xc_pu)*(u-v1-seriesZ*i1);
    inverterDC=p.Sbase_MVA*real(u*conj(i1));
else
    iRef=0;iNext=i1*exp(-dt*2*pi*c.innerBandwidth_Hz);freqDev=0;
    inverterDC=0;isLimited=false;socLimit=false;powerLimit=false;
    innerIntegral=0;
end
pAc=p.Sbase_MVA*real(v1*conj(i1));
qAc=p.Sbase_MVA*imag(v1*conj(i1));
bat=updateBattery(p,dt,soc,polar,vdc,inverterDC);
if abs(iNext)>c.currentTripRMS_pu || bat.dc<c.dcUnder_V || bat.dc>c.dcOver_V
    locked=true;
end
thetaB=wrapAngle(thetaB+2*pi*freqDev*dt);
gridAngle=wrapAngle(gridAngle+2*pi*(gridFrequency-p.f_Hz)*dt);
pFilterAlpha=-expm1(-dt/c.powerFilter_s);
pFilt=pFilt+pFilterAlpha*(pAc/p.Sbase_MVA-pFilt);
qFilt=qFilt+pFilterAlpha*(qAc/p.Sbase_MVA-qFilt);

% Safe island reclose requires voltage, frequency, angle and dwell checks.
syncAngle=wrapAngle(gridAngle-thetaB);
if requestClose
    synced=abs(vMag-utilityV)<=c.syncVoltage_pu && ...
        vMag>=c.pllMinimumV_pu && abs(freqDev)<=c.syncFreq_Hz && ...
        abs(syncAngle)<=deg2rad(c.syncAngle_deg);
    if synced,syncDwell=syncDwell+dt;else,syncDwell=0;end
    if syncDwell>=c.syncDwell_s-dt/3
        gridConnected=true;auxConnected=true;syncDwell=0;
    end
end

% Positive-sequence averaged power mismatch, explicitly reported rather than
% hidden by a result offset.
networkResidual=p.Sbase_MVA*(real(sAc+sGrid-sLoad)-pFault-transformLoss);
refMag=abs(iRef); measuredMag=abs(i1);
y=[utilityV;pccMin;lvMin;p.f_Hz+freqDev;measuredMag;refMag;bat.soc;bat.dc; ...
    bat.terminalMW;upsClosed;rectRamp;upsSOC;upsDCV;upsBatteryMW;upsService; ...
    upsUnserved;max(abs(toABC*faultCurrent));pAc;qAc;networkResidual; ...
    double(locked);double(isfinite(rampStart)&&rampStart>-1e8); ...
    max(abs(toABC*iGrid));max(abs(toABC*iLoad));upsResidual;bat.residualMW;uvTimer;zipRms];

xn=x;
xn(1)=real(iNext);xn(2)=imag(iNext);xn(3)=bat.soc;xn(4)=bat.dc;xn(5)=bat.polar;
xn(6)=pFilt;xn(7)=qFilt;xn(8)=freqDev;xn(9)=thetaB;
xn(10)=double(upsClosed);xn(11)=uvTimer;xn(12)=recoveryTimer;xn(13)=rampStart;
xn(14)=upsEnergy;xn(15)=upsSOC;xn(16)=upsDCV;xn(17)=double(gridConnected);
xn(18)=syncDwell;xn(19)=double(auxConnected);xn(20)=double(locked);
xn(21)=gridAngle;xn(23)=lvMeasured;
% MATLAB carries battery-terminal limiter events into the next sample's
% saturation-aware outer-loop logic as well as AC current/power limits.
xn(22)=double(isLimited || powerLimit || bat.powerLimited);
xn(24)=real(iRef);
xn(25)=real(outerIntegral);xn(26)=imag(outerIntegral);
xn(27)=real(innerIntegral);xn(28)=imag(innerIntegral);
xn(29)=initialInternalV;
xn(30)=zipRms;
end

function [critical,aux]=campusLoad(t,p,c,a)
start=a.loadInitial_fraction*p.LOAD_MW;
delta=(a.loadEvent_fraction-a.loadInitial_fraction)*p.LOAD_MW;
ramp=min(1,max(0,(t-a.event_s)/0.020));
cool=1-exp(-max(0,t-a.event_s));
critical=c.criticalFraction*start+0.93*delta*ramp;
aux=(1-c.criticalFraction)*start+0.07*delta*cool;
end

function f=frequencyDip(t,a)
x=t-a.event_s;
f=a.frequencyDip_Hz*max(0,min([x/0.15,1,(0.90-x)/0.30]));
end

function x=initializeCampusState(cfg)
p=cfg.p;c=cfg.c;a=cfg.a;
x=zeros(30,1);
bessOn=ismember(cfg.architecture,["B_GFM_BESS","D_Coordinated"]);
upsOn=ismember(cfg.architecture,["C_UPS","D_Coordinated"]);
if cfg.loadSet=="Recomputed"
    yRated=p.recomputedShunt_G_pu-1i*p.recomputedShunt_B_pu;
else
    yRated=p.publishedShunt_G_pu-1i*p.publishedShunt_B_pu;
end
yGrid=a.SCR*sqrt(1+p.gridXR^2)/(1+1i*p.gridXR);
zT=p.serviceTransformerZ_pu+p.campusDistributionZ_pu;
[critical0,aux0]=campusLoad(0,p,c,a);
zipRms=1;v1=1;
if bessOn,i1=a.dispatchInitial_MW/p.Sbase_MVA;else,i1=0;end
profileLoad=0;initialY=0;
for settle=1:12
    profileLoad=yRated/p.LOAD_MW*(critical0*zipScale(c.criticalZIP,zipRms,c)+ ...
        aux0*zipScale(c.auxZIP,zipRms,c));
    initialY=profileLoad/(1+zT*profileLoad);
    v1=(1*yGrid+i1)/(yGrid+initialY);
    if bessOn,i1=conj((a.dispatchInitial_MW/p.Sbase_MVA)/v1);end
    zipRms=abs(v1/(1+zT*profileLoad));
end
v1=(yGrid+i1)/(yGrid+initialY);
if bessOn && cfg.controller~="GFL"
    theta=angle(v1+c.virtualZ_pu*i1);
    internalV=abs(v1+c.virtualZ_pu*i1);
else
    theta=angle(v1);internalV=abs(v1);
end
outerIntegral=i1*exp(-1i*theta);
soc=a.initialSOC;
ocv=p.ocvOffset_V+p.ocvSlope_V*soc;
if bessOn,ibat=a.dispatchInitial_MW*1e6/ocv;else,ibat=0;end
polar=p.Rpolar_eq_ohm*ibat;
vdc=ocv-polar-p.Rbat_eq_ohm*ibat;
lv0=abs(v1/(1+zT*profileLoad));
% Match the MATLAB reference's post-settle ZIP measurement. Its last
% fixed-point voltage update occurs after the 12 load-flow iterations, so
% store the measurement from that final voltage rather than the previous
% iteration's value.
zipRms=lv0;
x(1)=real(i1);x(2)=imag(i1);x(3)=soc;x(4)=vdc;x(5)=polar;
x(6)=real(v1*conj(i1));x(7)=imag(v1*conj(i1));x(8)=0;x(9)=theta;
x(10)=double(upsOn);x(11)=0;x(12)=0;x(13)=-1e9;
x(14)=c.upsSOCInitial*c.upsBattery_MWh;x(15)=c.upsSOCInitial;x(16)=c.upsDCLink_V;
x(17)=1;x(18)=0;x(19)=1;x(20)=0;x(21)=0;x(22)=0;x(23)=lv0;x(24)=real(i1);
x(25)=real(outerIntegral);x(26)=imag(outerIntegral);x(27)=0;x(28)=0;x(29)=internalV;
x(30)=zipRms;
end

function [iReq,limited,socLimited,powerLimited]=currentReference(raw,v,p,pCharge,pDischarge,priorityThreshold)
rotation=exp(1i*angle(v));
aligned=raw/rotation;
va=max(0.25,abs(v));
unclipped=real(aligned);
id=clamp(unclipped,-pCharge/va,pDischarge/va);
iq=-imag(aligned);
powerLimited=abs(unclipped-id)>1e-9;
socLimited=powerLimited && min(pCharge,pDischarge)<p.Pbatt_MW/p.Sbase_MVA-1e-9;
if abs(v)<priorityThreshold
    iq=clamp(iq,-p.Imax_pu,p.Imax_pu);
    orthogonal=sqrt(max(0,p.Imax_pu^2-iq^2));
    id=clamp(id,-orthogonal,orthogonal);
else
    id=clamp(id,-p.Imax_pu,p.Imax_pu);
    orthogonal=sqrt(max(0,p.Imax_pu^2-id^2));
    iq=clamp(iq,-orthogonal,orthogonal);
end
iReq=(id-1i*iq)*rotation;
limited=abs(iReq-(clamp(unclipped,-pCharge/va,pDischarge/va)-1i*(-imag(aligned)))*rotation)>1e-8;
end

function y=zipScale(fr,v,c)
z=clamp(v,c.lowVoltageLoadKnee_pu,1.20);
y=fr(1)+fr(2)/z+fr(3)/z^2;
end

function b=updateBattery(p,dt,soc,polar,v,powerDC_MW)
r=p.Rbat_eq_ohm;c=p.Cdc_F;
e=p.ocvOffset_V+p.ocvSlope_V*soc-polar;
iInverter=powerDC_MW*1e6/max(v,0.5*p.Vdc_V);
gamma=dt/(r*c);target=e-r*iInverter;dv=v-target;em=exp(-gamma);
averaging=-expm1(-gamma)/gamma;
nextV=target+dv*em;
meanV=target+dv*averaging;
meanV2=target^2+2*target*dv*averaging+dv^2*(-expm1(-2*gamma))/(2*gamma);
current=(e-meanV)/r;
availablePositive=max(0,(soc-p.socMin)*p.batt_Ah*3600*p.etaDischarge/dt);
availableNegative=-max(0,(p.socMax-soc)*p.batt_Ah*3600/(p.etaCharge*dt));
socBound=clamp(current,availableNegative,availablePositive);
socLimited=abs(socBound-current)>1e-7;current=socBound;powerLimited=false;
if abs(current*meanV)>p.Pbatt_MW*1e6,powerLimited=true;end
limited=socLimited || powerLimited;
if limited
    for iteration=1:6
        trialNextV=v+dt/c*(current-iInverter);
        trialMeanV=(v+trialNextV)/2;
        maxPowerCurrent=p.Pbatt_MW*1e6/max(trialMeanV,0.5*p.Vdc_V);
        nextCurrent=clamp(current,max(availableNegative,-maxPowerCurrent), ...
            min(availablePositive,maxPowerCurrent));
        if abs(nextCurrent-current)<1e-8,current=nextCurrent;break;end
        if abs(nextCurrent-current)<abs(current)*1e-12,current=nextCurrent;break;end
        if abs(nextCurrent)<abs(current) && abs(nextCurrent*trialMeanV)< ...
                abs(current*trialMeanV)-1e-7,powerLimited=true;end
        current=nextCurrent;
    end
    nextV=v+dt/c*(current-iInverter);meanV=(v+nextV)/2;
    pTerminal=meanV*current;
    if abs(pTerminal)>p.Pbatt_MW*1e6
        current=sign(current)*p.Pbatt_MW*1e6/max(meanV,0.5*p.Vdc_V);
        nextV=v+dt/c*(current-iInverter);meanV=(v+nextV)/2;
        pTerminal=meanV*current;powerLimited=true;
    end
else
    pTerminal=(e*meanV-meanV2)/r;
end
eff=1/p.etaDischarge;if current<0,eff=p.etaCharge;end
newSOC=soc-dt*current*eff/(p.batt_Ah*3600);
nextPolar=p.Rpolar_eq_ohm*current+(polar-p.Rpolar_eq_ohm*current)*exp(-dt/p.tauPolar_s);
capacitorPower=c*(nextV-v)*(nextV+v)/(2*dt);
b=struct('soc',newSOC,'polar',nextPolar,'dc',nextV,'i',current, ...
    'terminalMW',pTerminal/1e6,'residualMW',(pTerminal-meanV*iInverter-capacitorPower)/1e6, ...
    'socLimited',socLimited,'powerLimited',powerLimited);
end

function y=clamp(x,lo,hi)
y=min(hi,max(lo,x));
end

function x=wrapAngle(x)
x=atan2(sin(x),cos(x));
end


