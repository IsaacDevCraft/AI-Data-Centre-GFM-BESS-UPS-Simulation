% Phase 2.3 diagnostic: compare the settled initial state construction.
p=cfg.p; c=cfg.c; a=cfg.a;
if cfg.loadSet=="Recomputed", yRated=p.recomputedShunt_G_pu-1i*p.recomputedShunt_B_pu; else, yRated=p.publishedShunt_G_pu-1i*p.publishedShunt_B_pu; end
zT=p.serviceTransformerZ_pu+p.campusDistributionZ_pu;
yGrid=a.SCR*sqrt(1+p.gridXR^2)/(1+1i*p.gridXR);
critical0=c.criticalFraction*a.loadInitial_fraction*p.LOAD_MW;
aux0=(1-c.criticalFraction)*a.loadInitial_fraction*p.LOAD_MW;
zip0=1; v1=1; i1=a.dispatchInitial_MW/p.Sbase_MVA;
for settle=1:12
    f1=c.criticalZIP; f2=c.auxZIP; z=min(max(zip0,c.lowVoltageLoadKnee_pu),1.20);
    y1=f1(1)+f1(2)/z+f1(3)/z^2; y2=f2(1)+f2(2)/z+f2(3)/z^2;
    profileLoad=yRated/p.LOAD_MW*(critical0*y1+aux0*y2);
    initialY=profileLoad/(1+zT*profileLoad);
    v1=(yGrid+i1)/(yGrid+initialY);
    i1=conj((a.dispatchInitial_MW/p.Sbase_MVA)/v1);
    zip0=abs(v1/(1+zT*profileLoad));
end
v1=(yGrid+i1)/(yGrid+initialY);
zip0=abs(v1/(1+zT*profileLoad));
fprintf('Initial load-flow: Vpcc=%.9f, i=%.9f%+.9fj, zip=%.9f, profileY=%.9f%+.9fj, gridY=%.9f%+.9fj\n',abs(v1),real(i1),imag(i1),zip0,real(profileLoad),imag(profileLoad),real(yGrid),imag(yGrid));
fprintf('Trace t0: MATLAB PCC=%.9f LV=%.9f; Simulink PCC=%.9f LV=%.9f ZIP=%.9f UVtimer=%.9f UPS=%g\n',matlabRef.PCC_V1_pu(1),matlabRef.LV_Voltage_pu(1),trace.PCC_V_pu(1),trace.LV_V_pu(1),trace.ZIP_RMS_pu(1),trace.UPS_UV_Timer_s(1),trace.UPS_Input_Closed(1));
