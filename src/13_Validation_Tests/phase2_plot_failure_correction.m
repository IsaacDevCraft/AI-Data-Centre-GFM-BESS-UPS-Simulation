function files = phase2_plot_failure_correction(root)
%PHASE2_PLOT_FAILURE_CORRECTION Before/after plots for the campus corrections.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
r = fullfile(root,'14_Results');
baseRoot = fileparts(root);
baseFile = fullfile(baseRoot,'AI_Data_Centre_GFM_BESS_Phase2','14_Results', ...
    'Phase2_Averaged_Traces_5ms.csv');
if ~isfile(baseFile)
    error('phase2:PlotBaseline','Original v0.3 campus trace file was not found: %s',baseFile);
end
old = readtable(baseFile,'TextType','string','Delimiter',',');
now = readtable(fullfile(r,'Phase2_Averaged_Traces_5ms.csv'), ...
    'TextType','string','Delimiter',',');
fig = figure('Visible','off','Color','w','Units','inches','Position',[0.5 0.5 13 8]);
layout = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
colors = [0.10 0.38 0.72;0.88 0.31 0.18;0.10 0.55 0.42;0.48 0.31 0.65];

% Battery-terminal hard bound before and after the correction.
ax = nexttile(layout,1); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
for k = 1:2
    src = old; label = "v0.3 AC-only governor";
    if k==2, src=now; label="v0.3.1 terminal-power governor"; end
    t = pick(src,"BatteryDispatch","Droop","Recomputed");
    plot(ax,t.Time_s,t.Battery_Power_MW,'LineWidth',1.45,'Color',colors(k,:), ...
        'DisplayName',label);
end
yline(ax,50,'--k','+50 MW battery bound','LineWidth',1.0,'HandleVisibility','off');
yline(ax,-50,'--k','-50 MW battery bound','LineWidth',1.0,'HandleVisibility','off');
xlim(ax,[0.5 3.0]); xlabel(ax,'Time (s)'); ylabel(ax,'Battery terminal power (MW)');
title(ax,'Battery power limit: before and after'); legend(ax,'Location','best');

% Recomputed weak-grid sag response for droop.
ax = nexttile(layout,2); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
for k = 1:2
    src = old; label = "v0.3 · Droop · 18 Hz";
    if k==2, src=now; label="v0.3.1 · Droop · 22 Hz"; end
    t = pick(src,"CurrentSaturation","Droop","Recomputed");
    plot(ax,t.Time_s,t.LV_Voltage_pu,'LineWidth',1.45,'Color',colors(k,:), ...
        'DisplayName',label);
end
yline(ax,0.70,'--k','0.70 pu screen','LineWidth',1.0,'HandleVisibility','off');
xlim(ax,[0.8 1.6]); ylim(ax,[0.35 1.05]); xlabel(ax,'Time (s)'); ylabel(ax,'LV voltage (pu)');
title(ax,'Weak-grid sag response · Droop'); legend(ax,'Location','best');

% Recomputed weak-grid sag response for VSM.
ax = nexttile(layout,3); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
for k = 1:2
    src = old; label = "v0.3 · VSM · 18 Hz";
    if k==2, src=now; label="v0.3.1 · VSM · 22 Hz"; end
    t = pick(src,"CurrentSaturation","VSM","Recomputed");
    plot(ax,t.Time_s,t.LV_Voltage_pu,'LineWidth',1.45,'Color',colors(k,:), ...
        'DisplayName',label);
end
yline(ax,0.70,'--k','0.70 pu screen','LineWidth',1.0,'HandleVisibility','off');
xlim(ax,[0.8 1.6]); ylim(ax,[0.35 1.05]); xlabel(ax,'Time (s)'); ylabel(ax,'LV voltage (pu)');
title(ax,'Weak-grid sag response · VSM'); legend(ax,'Location','best');

% Explicit coarse and refined frequency-nadir differences.
ax = nexttile(layout,4); hold(ax,'on'); grid(ax,'on'); box(ax,'on');
s = readtable(fullfile(r,'Phase2_Campus_Bandwidth_Convergence_Sensitivity.csv'), ...
    'TextType','string','Delimiter',',');
for ic = 1:2
    controller = ["Droop","VSM"]; cc = controller(ic);
    bw = unique(s.OuterBandwidth_Hz(s.Controller==cc));
    e250 = zeros(size(bw)); e125 = zeros(size(bw));
    for k=1:numel(bw)
        group = s(s.Controller==cc & s.OuterBandwidth_Hz==bw(k),:);
        n250=group.IslandFrequencyNadir_Hz(group.IslandStep_us==250);
        n125=group.IslandFrequencyNadir_Hz(group.IslandStep_us==125);
        n62=group.IslandFrequencyNadir_Hz(group.IslandStep_us==62.5);
        e250(k)=abs(n250-n125); e125(k)=abs(n125-n62);
    end
    semilogy(ax,bw,max(e250,1e-5),'-o','Color',colors(2*ic-1,:), ...
        'LineWidth',1.4,'DisplayName',cc+" 250/125 µs");
    semilogy(ax,bw,max(e125,1e-5),'--s','Color',colors(2*ic,:), ...
        'LineWidth',1.4,'DisplayName',cc+" 125/62.5 µs");
end
yline(ax,0.15,':k','0.15 Hz acceptance','LineWidth',1.2,'HandleVisibility','off');
set(ax,'YScale','log');
ylim(ax,[5e-4 1]);
xlabel(ax,'GFM outer-loop bandwidth (Hz)'); ylabel(ax,'Absolute nadir difference (Hz)');
title(ax,'Island-reclose time-step sensitivity'); legend(ax,'Location','best');
title(layout,'Campus correction evidence · simulated results');
set(findall(fig,'-property','FontName'),'FontName','Arial');
set(findall(fig,'-property','FontSize'),'FontSize',11);

files = [string(fullfile(r,'Phase2_Campus_Failure_Correction_Before_After.png')); ...
    string(fullfile(r,'Phase2_Campus_Failure_Correction_Before_After.pdf'))];
exportgraphics(fig,files(1),'Resolution',300);
exportgraphics(fig,files(2),'ContentType','image','Resolution',300);
close(fig);
end

function t = pick(data,scenario,controller,loadSet)
mask = data.Scenario==scenario & data.Controller==controller & data.Load_Set==loadSet;
assert(nnz(mask)>1,'phase2:PlotTrace','Missing before/after trace for %s / %s.',scenario,controller);
t = data(mask,:);
end
