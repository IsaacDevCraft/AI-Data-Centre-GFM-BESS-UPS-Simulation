function files=phase3_make_publication_figures(root)
%PHASE3_MAKE_PUBLICATION_FIGURES Generate reproducible Phase 3 result figures.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
out=fullfile(root,'08_Phase3_Results');figDir=fullfile(root,'09_Phase3_Figures');
if ~isfolder(figDir),mkdir(figDir);end
files=strings(0,1);

% Matched island/reclose comparison: same load and event, architecture differs.
m=readtable(fullfile(out,'Phase3_Architecture_Comparison.csv'),'TextType','string');
m=m(m.Scenario=="IslandReclose" & m.Load_Set=="Recomputed",:);
ctrls=["GFL","Droop","VSM","EnhancedGFM"];
archs=["Original_v0.3.1","Online_UPS"];
fig=figure('Visible','off','Color','w','Position',[80 80 1320 900]);
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
metrics={"Critical_ENS_kWh","Critical_Interruption_s", ...
    "Max_Controller_Frequency_Deviation_Hz","BESS_Peak_Current_pu"};
ylabs={"Critical energy not served (kWh)","Critical interruption (s)", ...
    "Frequency deviation (Hz; GFL undefined islanded)","BESS peak current (pu)"};
titles={"Critical-load energy not served","Critical-load interruption", ...
    "Controller frequency response","Converter current"};
for j=1:4
    nexttile;vals=nan(numel(ctrls),numel(archs));
    for ci=1:numel(ctrls)
        for ai=1:numel(archs)
            ix=m.Controller==ctrls(ci)&m.Architecture==archs(ai);
            if any(ix),vals(ci,ai)=m.(metrics{j})(find(ix,1));end
        end
    end
    bar(categorical(ctrls,ctrls),vals,'grouped');grid on;title(titles{j});ylabel(ylabs{j});
    if j==1 || j==2,ylim([0 max(1,max(vals(:),[],'omitnan')*1.12)]);end
    legend({'Original campus','Online UPS'},'Location','best');
end
sgtitle('Island/reclose comparison · recomputed load impedances');
file=fullfile(figDir,'Phase3_Architecture_Comparison.png');
exportgraphics(fig,file,'Resolution',300);close(fig);files(end+1)=file;

% Use the 250 us targeted trace so the island-transfer transient is not
% represented by the coarser 5 ms campaign export.
d=load(fullfile(out,'Phase3_Island_Topology_Correction.mat'),'result');
runs=d.result.runs;
idx=find(cellfun(@(x)x.dt_s==2.5e-4 && x.controller=="EnhancedGFM" && ...
    x.loadSet=="Recomputed",runs),1);
assert(~isempty(idx),'phase3:MissingTrace','Corrected 250 us UPS island trace is missing.');
t=runs{idx}.trace;
fig=figure('Visible','off','Color','w','Position',[80 80 1320 1000]);
tiledlayout(4,1,'TileSpacing','compact','Padding','compact');
nexttile;plot(t.Time_s,t.PCC_Voltage_pu,'LineWidth',1.1);hold on;
plot(t.Time_s,t.LV_Voltage_pu,'LineWidth',1.1);yline(0.70,'k--','0.70 pu screen');
xline(1.0,'k:','utility tie opens');xline(2.6,':','reclose requested');
ylabel('Voltage (pu)');legend('20 kV PCC','0.4 kV LV bus','Location','best');grid on;
title('Enhanced GFM with online UPS · recomputed load · 250 µs trace');
nexttile;plot(t.Time_s,t.Controller_Frequency_Hz,'LineWidth',1.1);yline(50,'k:');
ylabel('Controller frequency (Hz)');grid on;
nexttile;plot(t.Time_s,t.UPS_SOC,'LineWidth',1.1);ylabel('UPS SOC (pu)');grid on;
nexttile;plot(t.Time_s,t.Critical_Demand_MW,'LineWidth',1.0);hold on;
plot(t.Time_s,t.UPS_Critical_Served_MW,'LineWidth',1.1);
plot(t.Time_s,t.UPS_Battery_Power_MW,'LineWidth',1.0);
ylabel('Power (MW)');xlabel('Time (s)');legend('Critical demand','UPS served','UPS battery power','Location','best');grid on;
file=fullfile(figDir,'Phase3_UPS_Island_Continuity.png');
exportgraphics(fig,file,'Resolution',300);close(fig);files(end+1)=file;

% UPS battery autonomy sensitivity: clipped display is labelled as a lower bound.
s=readtable(fullfile(out,'Phase3_UPS_Autonomy_Sensitivity.csv'),'TextType','string');
s=s(s.Sensitivity=="EnergySOC",:);energies=unique(s.UPS_Battery_MWh);socs=unique(s.Initial_UPS_SOC);
z=nan(numel(energies),numel(socs));labels=strings(size(z));
for i=1:numel(energies)
    for j=1:numel(socs)
        ix=s.UPS_Battery_MWh==energies(i)&s.Initial_UPS_SOC==socs(j);
        if any(ix)
            v=s.Critical_Load_Autonomy_s(find(ix,1));
            if isnan(v),z(i,j)=720;labels(i,j)=">720 s";
            else,z(i,j)=min(v,720);labels(i,j)=sprintf('%.0f s',v);end
        end
    end
end
fig=figure('Visible','off','Color','w','Position',[80 80 1250 620]);
tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
nexttile;imagesc(socs,energies,z);set(gca,'YDir','normal','XTick',socs,'YTick',energies);
colormap(parula);cb=colorbar;cb.Label.String='Critical-load autonomy (s; display capped at 720 s)';
xlabel('Initial UPS SOC');ylabel('Dedicated UPS battery (MWh)');
title('Energy/SOC sensitivity · 41.55 MW critical demand');
for i=1:numel(energies),for j=1:numel(socs)
    text(socs(j),energies(i),labels(i,j),'HorizontalAlignment','center', ...
        'Color','w','FontWeight','bold');
end,end
nexttile;sp=readtable(fullfile(out,'Phase3_UPS_Autonomy_Sensitivity.csv'),'TextType','string');
sp=sp(sp.Sensitivity=="PowerLimit",:);
bar(sp.Nminus1_Power_MW,sp.Critical_Load_Autonomy_s,0.65);grid on;
xlabel('UPS N−1 active-power limit (MW)');ylabel('Time to first critical-load shortfall (s)');
title('Power-limit sensitivity · 11 MWh, 90% initial SOC');
file=fullfile(figDir,'Phase3_UPS_Autonomy_Sensitivity.png');
exportgraphics(fig,file,'Resolution',300);close(fig);files(end+1)=file;

% Dead-bus voltage restoration and battery reserve envelope.
b=readtable(fullfile(out,'Phase3_BlackStart_Envelope.csv'),'TextType','string');
fig=figure('Visible','off','Color','w','Position',[80 80 1320 900]);
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
nexttile;plot(b.Time_s,b.Campus_Voltage_pu,'LineWidth',1.2);yline(0.99,'k--','0.99 pu');
ylabel('Campus voltage (pu)');title('Dead-bus voltage build');grid on;
nexttile;yyaxis left;plot(b.Time_s,b.BESS_P_MW,'LineWidth',1.1);ylabel('BESS power (MW)');
yyaxis right;plot(b.Time_s,b.BESS_Current_pu,'LineWidth',1.1);ylabel('BESS current (pu)');
title('BESS pickup envelope');grid on;
nexttile;plot(b.Time_s,b.BESS_SOC,'LineWidth',1.1);hold on;plot(b.Time_s,b.UPS_SOC,'LineWidth',1.1);
ylabel('SOC (pu)');xlabel('Time (s)');legend('Campus BESS','UPS battery','Location','best');grid on;
nexttile;plot(b.Time_s,b.Aux_Served_MW,'LineWidth',1.1);hold on;
plot(b.Time_s,b.Critical_Load_MW,'LineWidth',1.1);plot(b.Time_s,b.UPS_Rectifier_Input_MW,'LineWidth',1.1);
ylabel('Load (MW)');xlabel('Time (s)');legend('Auxiliary','Critical IT','UPS rectifier input','Location','best');grid on;
file=fullfile(figDir,'Phase3_BlackStart_Envelope.png');
exportgraphics(fig,file,'Resolution',300);close(fig);files(end+1)=file;

% Deliver a simple figure manifest for the report and archive.
manifest=table(files,'VariableNames',{'Figure'});
writetable(manifest,fullfile(out,'Phase3_Figure_Manifest.csv'));
end
