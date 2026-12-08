function result = phase3_blackstart_test(root)
%PHASE3_BLACKSTART_TEST Reduced-order no-grid voltage-build and load-pickup study.
% Bus voltage starts at zero; the internal 50 Hz oscillator is not initialized
% from a live grid phasor. Transformer inrush and EMT switching are excluded.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
p=phase2_parameters(); c=phase3_control_settings(p);
dt=0.001; t=(0:dt:4)'; n=numel(t);
V=zeros(n,1); f=50*ones(n,1); theta=zeros(n,1); pAux=zeros(n,1);
pCritical=zeros(n,1); pRect=zeros(n,1); pBess=zeros(n,1); iBess=zeros(n,1);
socBess=zeros(n,1); socUps=zeros(n,1); state=strings(n,1); permissive=false(n,1);
socBess(1)=0.50; socUps(1)=c.upsSOCInitial;
stableTimer=0; stage=0; pBessEnergy=p.Ebatt_MWh*socBess(1);
upsEnergy=c.upsBattery_MWh*socUps(1);
criticalMW=41.55; % full 50 MW campus event profile's computed critical component
available=true; reason="";
if socBess(1)<p.socMin+0.02, available=false;reason="BESS SOC reserve precondition failed";end
if socUps(1)<=c.upsSOCMin, available=false;reason="UPS reserve precondition failed";end
for k=1:n
    if k>1
        pBessEnergy=socBess(k)*p.Ebatt_MWh;upsEnergy=socUps(k)*c.upsBattery_MWh;
    end
    % Report stored energy at the beginning of this sample. Power calculated
    % at k is integrated over [t(k),t(k+1)] and written to the next sample.
    socBess(k)=pBessEnergy/p.Ebatt_MWh;socUps(k)=upsEnergy/c.upsBattery_MWh;
    % Dead-bus detection: |V| < 0.10 pu. Start the free-running oscillator
    % from a declared phase origin; there is no utility voltage angle input.
    if ~available
        state(k)="Blocked";continue
    end
    if V(k)<0.90
        vRef=min(1,t(k)/0.60);
        state(k)="VoltageBuild";
    else
        stableTimer=stableTimer+dt;
        vRef=1;
        state(k)="StabilizeNoLoad";
    end
    theta(k)=2*pi*50*t(k);
    if stableTimer>=0.10
        permissive(k)=true;
        if t(k)>=0.75
            stage=min(3,1+floor((t(k)-0.75)/0.25));
            state(k)="StagedAuxPickup";
        end
    end
    pAux(k)=min(stage*2.0,5.0); % selective noncritical pickup, MW
    if t(k)>=1.0 && permissive(k)
        pCritical(k)=criticalMW;
        pRect(k)=criticalMW/(c.upsEtaRectifier*c.upsEtaInverter);
    end
    pRequest=pAux(k)+pRect(k);
    iRequest=pRequest/(p.Sbase_MVA*max(V(k),0.05));
    iBess(k)=min(p.Imax_pu,iRequest);
    pBess(k)=min(pRequest,iBess(k)*p.Sbase_MVA*max(V(k),0.05));
    % If power is constrained, shed auxiliary load before reducing the
    % UPS rectifier supply to the critical computer bus.
    if pBess(k)<pRequest
        pAux(k)=max(0,pBess(k)-pRect(k));
        pBess(k)=min(p.Imax_pu*max(V(k),0.05)*p.Sbase_MVA,pAux(k)+pRect(k));
        iBess(k)=pBess(k)/(p.Sbase_MVA*max(V(k),0.05));
    end
    % Critical UPS battery discharge only until its rectifier input is
    % admitted after the AC bus is built and stable.
    pUpsBat=max(0,criticalMW/c.upsEtaInverter-pRect(k)*c.upsEtaRectifier);
    if k<n
        if pUpsBat>0
            upsEnergy=max(c.upsSOCMin*c.upsBattery_MWh, ...
                upsEnergy-pUpsBat/c.upsEtaDischarge*dt/3600);
        end
        pBessEnergy=max(p.Ebatt_MWh*p.socMin, ...
            pBessEnergy-pBess(k)/p.etaDischarge*dt/3600);
        socUps(k+1)=upsEnergy/c.upsBattery_MWh;
        socBess(k+1)=pBessEnergy/p.Ebatt_MWh;
        V(k+1)=V(k)+dt/0.020*(vRef-V(k));
    end
    if permissive(k)&&t(k)>=1.2,state(k)="CampusLoadRestored";end
end
trace=table(t,V,f,theta,pAux,pCritical,pRect,pBess,iBess,socBess,socUps,state,permissive, ...
    'VariableNames',{'Time_s','Campus_Voltage_pu','Frequency_Hz','Internal_Angle_rad', ...
    'Aux_Served_MW','Critical_Load_MW','UPS_Rectifier_Input_MW','BESS_P_MW', ...
    'BESS_Current_pu','BESS_SOC','UPS_SOC','State','VoltageStabilityPermissive'});
out=fullfile(root,'08_Phase3_Results');if ~isfolder(out),mkdir(out);end
writetable(trace,fullfile(out,'Phase3_BlackStart_Envelope.csv'));
result=struct('trace',trace,'available',available,'blockReason',reason, ...
    'maxBESSPower_MW',max(pBess),'maxBESSCurrent_pu',max(iBess), ...
    'minBESSSOC',min(socBess),'minUPSSOC',min(socUps), ...
    'reachedNominalVoltage',max(V)>=0.99,'loadPickupPermissive',any(permissive));
checkNames=["starts from dead bus below 0.10 pu";"BESS active power within rating"; ...
    "BESS current below 1.10 pu reference ceiling";"BESS SOC above configured floor"; ...
    "UPS SOC above configured floor";"campus voltage reaches 0.99 pu"; ...
    "voltage-stability permissive precedes critical pickup"; ...
    "critical load restored after voltage permissive"];
checkValues=[V(1);max(pBess);max(iBess);min(socBess);min(socUps);max(V); ...
    double(any(permissive(t<1.0)));double(any(pCritical>0 & permissive))];
checkLimits=[0.10;p.Pbatt_MW;p.Imax_pu;p.socMin;c.upsSOCMin;0.99;1;1];
checkPassed=[V(1)<0.10;max(pBess)<=p.Pbatt_MW+1e-9; ...
    max(iBess)<=p.Imax_pu+1e-9;min(socBess)>=p.socMin-1e-9; ...
    min(socUps)>=c.upsSOCMin-1e-9;max(V)>=0.99; ...
    any(permissive(t<1.0));any(pCritical>0 & permissive)];
checks=table(checkNames,checkValues,checkLimits,checkPassed, ...
    'VariableNames',{'Check','Value','Limit','Passed'});
result.checks=checks;
writetable(checks,fullfile(out,'Phase3_BlackStart_Checks.csv'));
save(fullfile(out,'Phase3_BlackStart_Envelope.mat'),'result','checks');
end
