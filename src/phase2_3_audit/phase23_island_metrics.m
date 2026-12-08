function S=phase23_island_metrics(x,dt,label)
% Fails closed on nonfinite electrical signals; reports energy in kWh.
[peakI,idxI]=max(abs(x.PCS_Current_pu),[],'omitnan'); [peakRef,~]=max(abs(x.PCS_Reference_Current_pu),[],'omitnan');
lv=x.LV_Voltage_pu; lvFinite=lv(isfinite(lv)); pcc=x.PCC_Voltage_pu; pccFinite=pcc(isfinite(pcc));
underMs=sum(lv<0.70)*dt*1000; minLV=min(lvFinite); minPCC=min(pccFinite); minUps=min(x.UPS_DC_Link_V,[],'omitnan');
nonfinite=any(~isfinite(x.PCC_Voltage_pu))||any(~isfinite(x.LV_Voltage_pu))||any(~isfinite(x.PCS_Current_pu))||any(~isfinite(x.DC_Link_V))||any(~isfinite(x.UPS_DC_Link_V));
uns=x.UPS_Integrated_Unserved_MW; if any(~isfinite(uns)), ens=NaN; else, ens=trapz(x.Time_s,max(0,uns))*1000/3600; end
r=find(x.Breaker_Requested_Close>0,1,'first'); if isempty(r), angleAtReq=NaN; unsafe=false; else, angleAtReq=x.Angle_Error_deg(r); unsafe=abs(angleAtReq)>6 && ~any(x.Circuit_Closed_This_Step>0); end
S=table(string(label),peakI,x.Time_s(idxI),peakRef,minPCC,minLV,underMs,minUps,ens,any(x.Gate_Blocked>0),any(x.Circuit_Closed_This_Step>0),unsafe,~nonfinite,'VariableNames',{'Run','Peak_BESS_Current_pu','Peak_Current_Time_s','Peak_Current_Reference_pu','Min_PCC_V_pu','Min_LV_V_pu','LV_Under_070_ms','Min_UPS_DC_V','Critical_Unserved_kWh','Tripped','Any_Reclose','Unsafe_Reclose_Inhibited','Finite_Electrical_Trace'});
end