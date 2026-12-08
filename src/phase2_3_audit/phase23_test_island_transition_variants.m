% Controlled ablation study of island-transfer corrections.
scriptPath=mfilename('fullpath'); matlabDir=fileparts(scriptPath); root=fileparts(matlabDir); addpath(matlabDir);
baseFile=fullfile(root,'06_Results','Fresh_Integrated','phase22_integrated_all_250us_20261207_r1','Checkpoints','IslandReclose__D_Coordinated__EnhancedGFM__Recomputed.mat');
outDir=fullfile(root,'06_Results','Phase23_Island_Transition_Variants'); if ~exist(outDir,'dir'), mkdir(outDir); end
S=load(baseFile,'tr','p','c','a'); baseline=S.tr; p=S.p; c=S.c; a=S.a; dt=250e-6;
baseSummary=phase23_island_metrics(baseline,dt,"Phase2.2 baseline");
variants=table(["Smooth+PI+Shed";"Smooth only+Shed";"Instant PI+Shed";"Smooth+PI no shed"],[1/p.f_Hz;1/p.f_Hz;0;1/p.f_Hz],[true;false;false;true],[true;true;true;false], ...
 'VariableNames',{'Name','CompRamp_s','Bumpless','FastAuxShed'});
results=baseSummary; traces=struct(); traces.Baseline=baseline;
for k=1:height(variants)
 ctest=c; ctest.islandCompensationRamp_s=variants.CompRamp_s(k); ctest.islandBumplessEnable=variants.Bumpless(k); ctest.islandFastAuxShed=variants.FastAuxShed(k);
 x=phase23_run_integrated_case(p,ctest,a,"D_Coordinated","EnhancedGFM","Recomputed",dt); traces.(matlab.lang.makeValidName(char(variants.Name(k))))=x;
 results=[results;phase23_island_metrics(x,dt,variants.Name(k))];
end
writetable(variants,fullfile(outDir,'Variant_Definitions.csv')); writetable(results,fullfile(outDir,'Variant_Metrics.csv'));
save(fullfile(outDir,'Phase23_Island_Transition_Variants.mat'),'baseline','traces','variants','results','p','c','a','dt','-v7.3');
fig=figure('Color','w','Position',[120 80 1400 950]); tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
names=["Baseline","Smooth+PI+Shed","Smooth only+Shed","Instant PI+Shed","Smooth+PI no shed"]; colors=lines(numel(names));
nexttile; hold on; for k=1:numel(names), x=traces.(matlab.lang.makeValidName(char(names(k)))); plot(x.Time_s,x.PCC_Voltage_pu,'Color',colors(k,:),'LineWidth',1.0); end; xline(a.island_s,'k:'); yline(.7,'k--'); xlim([0 2.8]); ylim([0 1.8]); grid on; ylabel('PCC voltage (pu)'); legend(names,'Location','eastoutside'); title('Island-transfer controller ablation');
nexttile; hold on; for k=1:numel(names), x=traces.(matlab.lang.makeValidName(char(names(k)))); plot(x.Time_s,x.PCS_Current_pu,'Color',colors(k,:),'LineWidth',1.0); end; yline(p.Imax_pu,'k:','current reference ceiling'); yline(p.tripAveraged_RMS_pu,'k--','RMS trip'); xline(a.island_s,'k:'); xlim([0 2.8]); grid on; ylabel('BESS current (pu)');
nexttile; hold on; for k=1:numel(names), x=traces.(matlab.lang.makeValidName(char(names(k)))); plot(x.Time_s,x.UPS_DC_Link_V,'Color',colors(k,:),'LineWidth',1.0); end; xline(a.island_s,'k:'); xlim([0 2.8]); grid on; ylabel('UPS DC-link (V)'); xlabel('Time (s)');
exportgraphics(fig,fullfile(outDir,'Phase23_Island_Transition_Variants.png'),'Resolution',300); savefig(fig,fullfile(outDir,'Phase23_Island_Transition_Variants.fig')); disp(results);