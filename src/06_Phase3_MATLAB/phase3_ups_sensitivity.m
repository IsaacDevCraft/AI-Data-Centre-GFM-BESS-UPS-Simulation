function result=phase3_ups_sensitivity(root,dt)
%PHASE3_UPS_SENSITIVITY Dedicated storage autonomy and UPS power envelope.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
    dt (1,1) double {mustBePositive} = 0.1
end
p=phase2_parameters();base=phase3_control_settings(p);
t=(0:dt:720)'; demand=41.55*ones(size(t)); ac=zeros(size(t));
baseTrace=table(t,demand,ac,'VariableNames',{'Time_s','Critical_Demand_MW','Critical_Electrical_MW'});
rows=cell(0,1);idx=0;
for energy=[8.5,11,13]
    for initialSOC=[0.21,0.50,0.90]
        c=base;c.upsBattery_MWh=energy;c.upsSOCInitial=initialSOC;
        tr=phase3_ups_support(baseTrace,c,dt);
        idx=idx+1;rows{idx,1}=summarize("EnergySOC",energy,initialSOC,c.upsNminus1_MW,tr,dt);
    end
end
for power=[40,42.5,44.55]
    c=base;c.upsSOCInitial=0.90;c.upsNminus1_MW=power;c.upsBatteryPower_MW=power;
    tr=phase3_ups_support(baseTrace,c,dt);
    idx=idx+1;rows{idx,1}=summarize("PowerLimit",c.upsBattery_MWh,c.upsSOCInitial,power,tr,dt);
end
tableOut=vertcat(rows{:});
out=fullfile(root,'08_Phase3_Results');if ~isfolder(out),mkdir(out);end
writetable(tableOut,fullfile(out,'Phase3_UPS_Autonomy_Sensitivity.csv'));
result=struct('table',tableOut,'dt_s',dt,'load_MW',41.55);
save(fullfile(out,'Phase3_UPS_Autonomy_Sensitivity.mat'),'result');
end

function m=summarize(kind,energy,soc0,power,tr,dt)
idx=find(tr.UPS_Critical_Unserved_MW>0.01,1);
autonomy=NaN;if ~isempty(idx),autonomy=tr.Time_s(idx);end
continuity=NaN;
if any(tr.UPS_Essential_Unserved_MW>0.01)
    continuity=tr.Time_s(find(tr.UPS_Essential_Unserved_MW>0.01,1));
else
    continuity=tr.Time_s(end);
end
m=table(kind,energy,soc0,power,autonomy,continuity, ...
    trapz(tr.Time_s,tr.UPS_Critical_Unserved_MW)/3.6, ...
    trapz(tr.Time_s,tr.UPS_GPU_Load_Shed_MW)/3.6, ...
    min(tr.UPS_SOC),max(tr.UPS_Inverter_Current_pu), ...
    max(abs(tr.UPS_DC_Power_Residual_MW)), ...
    'VariableNames',{'Sensitivity','UPS_Battery_MWh','Initial_UPS_SOC','Nminus1_Power_MW', ...
    'Critical_Load_Autonomy_s','Essential_Load_Continuity_s','Critical_ENS_kWh', ...
    'GPU_Shed_Energy_kWh','Minimum_UPS_SOC','Peak_Inverter_Current_pu','Max_DC_Power_Residual_MW'});
end
