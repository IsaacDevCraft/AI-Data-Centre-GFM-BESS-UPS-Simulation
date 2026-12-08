function trace = phase2_run_case(p,c,a,controller,loadSet,dt)
%PHASE2_RUN_CASE Simulate one averaged dynamic-phasor control scenario.
% Positive and negative sequence phasors use RMS and the common AC base.
% The bridge injects controlled positive-sequence current. Negative-sequence
% terminal voltage consumes modulation headroom through ideal feed-forward.
arguments
    p struct
    c struct
    a struct
    controller (1,1) string
    loadSet (1,1) string
    dt (1,1) double {mustBePositive}
end
assert(ismember(controller,["GFL","Droop","VSM"]),'phase2:Controller','Unknown controller.');
assert(ismember(loadSet,["Recomputed","Published_Eq19"]),'phase2:LoadSet','Unknown shunts.');
isGfl = controller=="GFL";
isDroop = controller=="Droop";
phase = exp(1i*2*pi/3);
toABC = [1,1;phase^2,phase;phase,phase^2];
fromABC = toABC'/3;
noFault = zeros(2);
if a.faultType==1
    faultMatrix = eye(2)/a.faultZ_pu;
elseif a.faultType==2
    edge = [0;1;-1];
    faultMatrix = fromABC*(edge*edge')*toABC/a.faultZ_pu;
else
    faultMatrix = noFault;
end
utilityY = a.SCR*sqrt(1+p.gridXR^2)/(1+1i*p.gridXR);
transformerZ = p.loadTransformer_R_pu+1i*p.loadTransformer_X_pu;
if loadSet=="Recomputed"
    yRated = p.recomputedShunt_G_pu-1i*p.recomputedShunt_B_pu;
else
    yRated = p.publishedShunt_G_pu-1i*p.publishedShunt_B_pu;
end
wBase = 2*pi*p.f_Hz;
seriesZ = c.Rc_pu+1i*c.Xc_pu;
t = (0:round(a.duration_s/dt))'*dt;
count = numel(t);
gridFrequency = p.f_Hz-frequencyProfile(t,a);
gridAngle = [0;cumsum(2*pi*(gridFrequency(1:end-1)-p.f_Hz))*dt];
utilityV = ones(count,1);
utilityV(t>=a.event_s & t<a.event_s+a.voltageSagDuration_s-1e-11) = a.voltageSag_pu;
utility = utilityV.*exp(1i*gridAngle);
faultOn = t>=a.event_s-1e-11 & t<a.event_s+a.faultDuration_s-1e-11;
[requestedCritical,requestedAux] = loadProfile(t,p,c,a);
dispatch = a.dispatchInitial_MW*ones(count,1);
dispatch(t>=a.event_s-1e-11) = a.dispatchEvent_MW;
dispatch(t>=a.secondEvent_s-1e-11) = a.dispatchSecond_MW;
v1 = 1;
zipRms = 1;
i1 = a.dispatchInitial_MW/p.Sbase_MVA;
profileLoad = 0;
for settle = 1:12
    profileLoad = yRated/p.LOAD_MW*( ...
        requestedCritical(1)*zipAdmittance(c.criticalZIP,zipRms,c)+ ...
        requestedAux(1)*zipAdmittance(c.auxZIP,zipRms,c));
    initialY = profileLoad/(1+transformerZ*profileLoad);
    v1 = (utilityY+i1)/(utilityY+initialY);
    i1 = conj((a.dispatchInitial_MW/p.Sbase_MVA)/v1);
    zipRms = abs(v1/(1+transformerZ*profileLoad));
end
v1 = (utilityY+i1)/(utilityY+initialY);
pFiltered = real(v1*conj(i1));
qFiltered = imag(v1*conj(i1));
innerIntegral = 0;
pllIntegral = 0;
pccAnglePrevious = angle(v1);
freqDeviation = 0;
vsmWashoutState = 0;
frequencyPcc = p.f_Hz;
previousFrequencyValid = true;
theta = angle(v1);
initialInternalV = abs(v1);
if ~isGfl
    theta = angle(v1+c.virtualZ_pu*i1);
    initialInternalV = abs(v1+c.virtualZ_pu*i1);
end
outerIntegral = i1*exp(-1i*theta);
zipRms = abs(v1/(1+transformerZ*profileLoad));
soc = a.initialSOC;
ocv = p.ocvOffset_V+p.ocvSlope_V*soc;
ibat = a.dispatchInitial_MW*1e6/ocv;
vPolar = p.Rpolar_eq_ohm*ibat;
vdc = ocv-vPolar-p.Rbat_eq_ohm*ibat;
isConnected = true;
closeTime = -Inf;
closeInitialPower = 0;
auxConnected = true;
syncDwell = 0;
shedDwell = 0;
lockedOut = false;
wasLimited = false;
powerFilter = -expm1(-dt/c.powerFilter_s);
frequencyFilter = -expm1(-dt/c.freqFilter_s);
loadFilter = -expm1(-dt/c.zipTimeConstant_s);
vsmDampingFilter = -expm1(-dt/c.vsmDampingWashout_s);
voltageCompensation = exp(-1i*deg2rad([c.connectedVoltageCompensation_deg,c.islandVoltageCompensation_deg]));

fieldNames = {'Mode','Grid_Connected','Breaker_Requested_Close','Frequency_Hz', ...
    'Controller_Frequency_Hz','PCC_Voltage_pu','LV_Voltage_pu','PCC_V1_pu','PCC_V2_pu', ...
    'P_MW','Q_MVAr','SOC','DC_Link_V','PCS_Current_pu','PCS_Reference_Current_pu', ...
    'Grid_Current_pu','Fault_Current_pu','Critical_Served_MW','Aux_Served_MW', ...
    'Load_P_MW','Load_Q_MVAr','Grid_P_MW','Grid_Q_MVAr','Transformer_Loss_MW', ...
    'Fault_P_MW','Power_Residual_MW','Battery_Current_A','Battery_Power_MW', ...
    'Inverter_DC_Power_MW','DC_Link_Residual_MW','Current_Limited','SOC_Limited', ...
    'Gate_Blocked','Angle_Error_deg','Circuit_Closed_This_Step','Aux_Connected', ...
    'PCC_Frequency_Valid','Modulation_Command_pu','Modulation_Limit_pu','Fault_On', ...
    'Battery_Delta_SOC','Coupling_Stored_Energy_J','Converter_Internal_Loss_MW', ...
    'Critical_Electrical_MW','Battery_Power_Limited','Power_Limited'};
data = zeros(count,numel(fieldNames));
for k = 1:count
    isConnected = isConnected && abs(t(k)-a.island_s)>dt/3;
    requestClose = ~isConnected && t(k)>=a.reclose_s-1e-11;
    justClosed = false;
    if requestClose && isGfl && abs(v1)<0.10 && utilityV(k)>0.90
        % A separate dead-bus permissive can energize the feeder from utility.
        % Grid-following gating still requires a live PCC voltage.
        isConnected = true;
        justClosed = true;
    end

    yCritical = yRated*requestedCritical(k)/p.LOAD_MW*zipAdmittance(c.criticalZIP,zipRms,c);
    yAux = yRated*requestedAux(k)/p.LOAD_MW*zipAdmittance(c.auxZIP,zipRms,c)*auxConnected;
    yLoad = yCritical+yAux;
    xfrRatio = 1+transformerZ*yLoad;
    yReferred = yLoad/xfrRatio;
    yGrid = utilityY*isConnected;
    driving = [i1+yGrid*utility(k);0];
    actualFault = noFault;
    if faultOn(k)
        actualFault = faultMatrix;
    end
    nodeY = yGrid+yReferred;
    if a.faultType==2 && faultOn(k)
        vv = (nodeY*eye(2)+actualFault)\driving;
    else
        vv = [driving(1)/(nodeY+actualFault(1,1));0];
    end
    v1 = vv(1);
    v2 = vv(2);
    lv = vv/xfrRatio;
    lvMin = min(abs(toABC*lv));
    pccMin = min(abs(toABC*vv));
    pccMagnitude = abs(v1);
    lvRmsSquared = sum(abs(lv).^2);
    zipRms = zipRms+loadFilter*(sqrt(lvRmsSquared)-zipRms);
    iLoad = vv*yReferred;
    iGrid = ([utility(k);0]-vv)*yGrid;
    iFault = actualFault*vv;
    sAc = v1*conj(i1);
    sGrid = sum(vv.*conj(iGrid));
    sLoad = lvRmsSquared*conj(yLoad);
    pFault = real(sum(vv.*conj(iFault)));
    transformLoss = real(transformerZ)*sum(abs(iLoad).^2);
    powerResidual = real(sAc+sGrid-sLoad)-pFault-transformLoss;
    criticalElectrical = p.Sbase_MVA*lvRmsSquared*real(yCritical);
    criticalServed = min(requestedCritical(k),criticalElectrical);
    auxServed = min(requestedAux(k),p.Sbase_MVA*lvRmsSquared*real(yAux));

    validFrequency = pccMagnitude>=c.pllMinimumV_pu;
    if k>1 && validFrequency && previousFrequencyValid
        rawFrequency = p.f_Hz+wrap(angle(v1)-pccAnglePrevious)/(2*pi*dt);
        frequencyPcc = frequencyPcc+frequencyFilter*(rawFrequency-frequencyPcc);
    elseif validFrequency
        frequencyPcc = p.f_Hz;
    end
    previousFrequencyValid = validFrequency;
    pccAnglePrevious = angle(v1);
    syncAngle = wrap(gridAngle(k)-angle(v1));
    syncBias = 0;
    if requestClose && ~isGfl
        syncBias = clamp((gridFrequency(k)-p.f_Hz)+c.syncAngleGain*syncAngle/(2*pi), ...
            -c.syncFreqLimit_Hz,c.syncFreqLimit_Hz);
        inWindow = abs(pccMagnitude-utilityV(k))<=c.syncVoltage_pu && validFrequency && ...
            abs(frequencyPcc-gridFrequency(k))<=c.syncFreq_Hz && ...
            abs(syncAngle)<=deg2rad(c.syncAngle_deg);
        syncDwell = double(inWindow)*(syncDwell+dt);
        if syncDwell>=c.syncDwell_s-dt/3
            % The following step sees the closed-breaker network equations.
            justClosed = true;
        end
    end
    if ~isConnected && ~isGfl
        shedDwell = double(lvMin<c.islandLoadShedV_pu)*(shedDwell+dt);
        if shedDwell>=c.islandLoadShedTime_s-dt/3
            auxConnected = false;
        end
    elseif isConnected
        auxConnected = true;
        shedDwell = 0;
    end

    pFiltered = pFiltered+powerFilter*(real(sAc)-pFiltered);
    qFiltered = qFiltered+powerFilter*(imag(sAc)-qFiltered);
    activeRef = dispatch(k)/p.Sbase_MVA;
    blend = exp(-(t(k)-closeTime)/c.recloseBlend_s);
    if isConnected && ~isGfl
        activeRef = activeRef+blend*(closeInitialPower-activeRef);
    end
    if ~isConnected && ~isGfl
        activeRef = min(p.Pbatt_MW,requestedCritical(k)+requestedAux(k)*auxConnected)/p.Sbase_MVA;
    end
    % Reserve the worst-case rated converter conduction loss before mapping
    % the battery-terminal rating to an AC active-power reference. The hard
    % battery-side limiter below remains the final protection boundary.
    converterLossReserve_MW = p.Sbase_MVA*c.Rc_pu*p.Imax_pu^2;
    acBatteryLimit_MW = max(0,p.Pbatt_MW-converterLossReserve_MW);
    allowedDischarge = acBatteryLimit_MW/p.Sbase_MVA*clamp((soc-p.socMin)/c.batterySOCGuard,0,1);
    allowedCharge = acBatteryLimit_MW/p.Sbase_MVA*clamp((p.socMax-soc)/c.batterySOCGuard,0,1);
    gated = ~(lockedOut || (isGfl && (~isConnected || ~validFrequency)));
    if isGfl
        errorPLL = validFrequency*wrap(angle(v1)-theta);
        pllRaw = c.KpPLL*errorPLL+pllIntegral;
        pllBound = clamp(pllRaw,-2*pi*c.maxFrequencyShift_Hz,2*pi*c.maxFrequencyShift_Hz);
        pllIntegral = pllIntegral+dt*(c.KiPLL*errorPLL+(pllBound-pllRaw)/c.pllTracking_s);
        freqDeviation = pllBound/(2*pi);
        qRef = c.reactiveSupportSlope*max(0,0.90-pccMagnitude);
        iRaw = (activeRef-1i*qRef)*exp(1i*theta)/max(pccMagnitude,0.25);
        eVoltage = 0;
    else
        pErr = clamp(activeRef,-allowedCharge,allowedDischarge)-pFiltered;
        if wasLimited && pccMagnitude<0.65
            % Saturation-aware oscillator mismatch attenuation for deep sag.
            pErr = 0.25*pErr;
        end
        if isDroop
            freqDeviation = p.f_Hz*c.pDroop*pErr+syncBias;
        else
            dynamicOffset = freqDeviation-syncBias;
            transientDamping = c.vsmTransientDamping*(dynamicOffset-vsmWashoutState);
            vsmWashoutState = vsmWashoutState+vsmDampingFilter*(dynamicOffset-vsmWashoutState);
            fAcc = (p.f_Hz*pErr-c.vsmDamping*dynamicOffset-transientDamping)/(2*c.H_s);
            freqDeviation = freqDeviation+dt*fAcc;
        end
        freqDeviation = clamp(freqDeviation,-c.maxFrequencyShift_Hz,c.maxFrequencyShift_Hz);
        eMagnitude = initialInternalV+blend*(1.01-initialInternalV)-c.qDroop*qFiltered;
        if ~isConnected
            eMagnitude = 1.01-c.qDroop*qFiltered;
        end
        rotation = exp(-1i*theta);
        % Rotate the voltage error to align it with the dominant local
        % current-to-voltage sensitivity in connected and island modes.
        eVoltage = (eMagnitude-(v1+c.virtualZ_pu*i1)*rotation)* ...
            voltageCompensation(1+double(~isConnected));
        iRaw = (c.Kpv*eVoltage+outerIntegral)/rotation;
    end

    [iRef,isLimited,socLimit,powerLimit] = currentReference(iRaw,v1,p,c,allowedCharge,allowedDischarge);
    if ~gated
        iRef = 0;
    end
    if ~isGfl
        aw = (iRef-iRaw)*exp(-1i*theta)/c.outerTracking_s;
        outerIntegral = outerIntegral+dt*(c.Kiv*eVoltage+aw);
    end
    eCurrent = (iRef-i1)*exp(-1i*theta);
    uRaw = v1+seriesZ*i1+(c.Kpi*eCurrent+innerIntegral)*exp(1i*theta);
    uLimit = max(0.05,vdc/(sqrt(2)*p.Vpcs_kV*1000)-abs(v2));
    u = uRaw*min(1,uLimit/max(abs(uRaw),eps));
    if ~gated
        % Open-bridge decay reproduces a blocked current state. The RMS
        % model excludes negative current commutation through freewheel paths.
        iNext = i1*exp(-dt*2*pi*c.innerBandwidth_Hz);
        innerIntegral = 0;
        inverterDC = 0;
        u = 0;
    else
        aw = (u-uRaw)*exp(-1i*theta)/c.innerTracking_s;
        innerIntegral = innerIntegral+dt*(c.Kii*eCurrent+aw);
        iNext = i1+dt*(wBase/c.Xc_pu)*(u-v1-seriesZ*i1);
        inverterDC = p.Sbase_MVA*real(u*conj(i1));
    end
    if abs(iNext)>c.currentTripRMS_pu || vdc<c.dcUnder_V || vdc>c.dcOver_V
        lockedOut = true;
    end
    bat = updateBattery(p,dt,soc,vPolar,vdc,inverterDC);
    socLimited = socLimit || bat.socLimited;
    powerLimit = powerLimit || bat.powerLimited;
    frequencyOut = NaN;
    if validFrequency
        frequencyOut = frequencyPcc;
    end
    state = 1+double(~isConnected)+double(~gated)*2;
    couplingEnergy = c.Xc_pu/wBase*abs(i1)^2*p.Sbase_MVA*1e6/2;
    data(k,:) = [state,isConnected,requestClose,frequencyOut,p.f_Hz+freqDeviation,pccMin,lvMin, ...
        pccMagnitude,abs(v2),p.Sbase_MVA*real(sAc),p.Sbase_MVA*imag(sAc),soc,vdc,abs(i1),abs(iRef), ...
        max(abs(toABC*iGrid)),max(abs(toABC*iFault)),criticalServed,auxServed,p.Sbase_MVA*real(sLoad), ...
        p.Sbase_MVA*imag(sLoad),p.Sbase_MVA*real(sGrid),p.Sbase_MVA*imag(sGrid), ...
        p.Sbase_MVA*transformLoss,p.Sbase_MVA*pFault,p.Sbase_MVA*powerResidual,bat.i,bat.terminalMW, ...
        inverterDC,bat.residualMW,isLimited,socLimited,~gated,rad2deg(syncAngle), ...
        justClosed,auxConnected,validFrequency,abs(u),uLimit,faultOn(k),bat.soc-soc,couplingEnergy, ...
        p.Sbase_MVA*c.Rc_pu*abs(i1)^2,criticalElectrical,bat.powerLimited,powerLimit];
    if justClosed
        isConnected = true;
        auxConnected = true;
        closeTime = t(k);
        closeInitialPower = pFiltered;
    end
    theta = wrap(theta+dt*2*pi*freqDeviation);
    i1 = iNext;
    soc = bat.soc;
    vPolar = bat.polar;
    vdc = bat.dc;
    wasLimited = isLimited || powerLimit;
end
trace = [table(repmat(a.name,count,1),repmat(controller,count,1),repmat(loadSet,count,1), ...
    t,gridFrequency,requestedCritical,requestedAux,dispatch,utilityV, ...
    'VariableNames',{'Scenario','Controller','Load_Set','Time_s','Grid_Frequency_Hz', ...
    'Critical_Demand_MW','Aux_Demand_MW','Dispatch_Request_MW','Grid_Source_Voltage_pu'}), ...
    array2table(data,'VariableNames',fieldNames)];
end

function v = frequencyProfile(t,a)
% Continuous ramp, hold and recovery at the exogenous utility source.
x = t-a.event_s;
v = a.frequencyDip_Hz*max(0,min([x/0.15,ones(size(x)),(0.90-x)/0.30],[],2));
end

function [critical,auxiliary] = loadProfile(t,p,c,a)
start = a.loadInitial_fraction*p.LOAD_MW;
delta = (a.loadEvent_fraction-a.loadInitial_fraction)*p.LOAD_MW;
computeRamp = min(1,max(0,(t-a.event_s)/0.020));
coolingRamp = 1-exp(-max(0,t-a.event_s)/1.0);
critical = c.criticalFraction*start+0.93*delta*computeRamp;
auxiliary = (1-c.criticalFraction)*start+0.07*delta*coolingRamp;
end

function yScale = zipAdmittance(fractions,v,c)
% The low-voltage CPL continuation becomes impedance-like below the knee.
z = clamp(v,c.lowVoltageLoadKnee_pu,1.20);
yScale = fractions(1)+fractions(2)/z+fractions(3)/z^2;
end

function [iReq,limited,socLimited,powerLimited] = currentReference(raw,v,p,c,pCharge,pDischarge)
rotation = exp(1i*angle(v));
aligned = raw/rotation;
va = max(0.25,abs(v));
unclipped = real(aligned);
id = clamp(unclipped,-pCharge/va,pDischarge/va);
iq = -imag(aligned);
powerLimited = abs(unclipped-id)>1e-9;
socLimited = powerLimited && min(pCharge,pDischarge)<p.Pbatt_MW/p.Sbase_MVA-1e-9;
if abs(v)<c.currentPriorityBelow_pu
    iq = clamp(iq,-p.Imax_pu,p.Imax_pu);
    orthogonal = sqrt(max(0,p.Imax_pu^2-iq^2));
    id = clamp(id,-orthogonal,orthogonal);
else
    id = clamp(id,-p.Imax_pu,p.Imax_pu);
    orthogonal = sqrt(max(0,p.Imax_pu^2-id^2));
    iq = clamp(iq,-orthogonal,orthogonal);
end
iReq = (id-1i*iq)*rotation;
limited = abs(iReq-(clamp(unclipped,-pCharge/va,pDischarge/va)-1i*(-imag(aligned)))*rotation)>1e-8;
end

function b = updateBattery(p,dt,soc,polar,v,powerDC_MW)
% Exact solution of the capacitor when OCV, polarization and inverter current
% are held. Polarization and SOC are updated with the average battery current.
r = p.Rbat_eq_ohm;
c = p.Cdc_F;
e = p.ocvOffset_V+p.ocvSlope_V*soc-polar;
iInverter = powerDC_MW*1e6/max(v,0.5*p.Vdc_V);
gamma = dt/(r*c);
target = e-r*iInverter;
dv = v-target;
em = exp(-gamma);
averaging = -expm1(-gamma)/gamma;
nextV = target+dv*em;
meanV = target+dv*averaging;
meanV2 = target^2+2*target*dv*averaging+dv^2*(-expm1(-2*gamma))/(2*gamma);
current = (e-meanV)/r;
availablePositive = max(0,(soc-p.socMin)*p.batt_Ah*3600*p.etaDischarge/dt);
availableNegative = -max(0,(p.socMax-soc)*p.batt_Ah*3600/(p.etaCharge*dt));
socBound = clamp(current,availableNegative,availablePositive);
socLimited = abs(socBound-current)>1e-7;
current = socBound;
powerLimited = false;
if abs(current*meanV)>p.Pbatt_MW*1e6
    powerLimited = true;
end
limited = socLimited || powerLimited;
if limited
    % Enforce the terminal MW rating using the mean battery-terminal
    % voltage. Recompute the DC-link state after limiting current so the
    % battery, DC capacitor and inverter power ledger still closes.
    for iteration = 1:6
        trialNextV = v+dt/c*(current-iInverter);
        trialMeanV = (v+trialNextV)/2;
        maxPowerCurrent = p.Pbatt_MW*1e6/max(trialMeanV,0.5*p.Vdc_V);
        nextCurrent = clamp(current,max(availableNegative,-maxPowerCurrent), ...
            min(availablePositive,maxPowerCurrent));
        if abs(nextCurrent-current)<1e-8
            current = nextCurrent;
            break
        end
        if abs(nextCurrent-current)<abs(current)*1e-12
            current = nextCurrent;
            break
        end
        if abs(nextCurrent)<abs(current) && abs(nextCurrent*trialMeanV) < ...
                abs(current*trialMeanV)-1e-7
            powerLimited = true;
        end
        current = nextCurrent;
    end
    nextV = v+dt/c*(current-iInverter);
    meanV = (v+nextV)/2;
    pTerminal = meanV*current;
    % Close any floating-point remainder on the exact terminal-power bound.
    if abs(pTerminal)>p.Pbatt_MW*1e6
        current = sign(current)*p.Pbatt_MW*1e6/max(meanV,0.5*p.Vdc_V);
        nextV = v+dt/c*(current-iInverter);
        meanV = (v+nextV)/2;
        pTerminal = meanV*current;
        powerLimited = true;
    end
else
    pTerminal = (e*meanV-meanV2)/r;
end
eff = 1/p.etaDischarge;
if current<0
    eff = p.etaCharge;
end
newSOC = soc-dt*current*eff/(p.batt_Ah*3600);
nextPolar = p.Rpolar_eq_ohm*current+(polar-p.Rpolar_eq_ohm*current)*exp(-dt/p.tauPolar_s);
capacitorPower = c*(nextV-v)*(nextV+v)/(2*dt);
b = struct('soc',newSOC,'polar',nextPolar,'dc',nextV,'i',current, ...
    'terminalMW',pTerminal/1e6,'residualMW',(pTerminal-meanV*iInverter-capacitorPower)/1e6, ...
    'socLimited',socLimited,'powerLimited',powerLimited);
end

function x = clamp(x,lo,hi)
x = min(hi,max(lo,x));
end

function x = wrap(x)
x = atan2(sin(x),cos(x));
end
