function plot_phase2_campus(result,out)
%PLOT_PHASE2_CAMPUS Publication plots from executed campus cases.
t = result.traces;
m = result.metrics;
configuration = "Recomputed";
if ~any(t.Load_Set==configuration)
    match = unique(t.Load_Set(contains(lower(t.Load_Set),"recomput")));
    assert(isscalar(match),'phase2:PlotLoadKey','Expected one recomputed load label.');
    configuration = match;
end
t = t(t.Load_Set==configuration,:);
m = m(m.Load_Set==configuration,:);
control = unique(t.Controller,'stable');
assert(numel(control)==3,'phase2:PlotControlKey','Three controller traces are required.');
colors = [0.12 0.25 0.43;0.04 0.52 0.49;0.75 0.29 0.15];
styles = {'-','--','-.'};

fig = makeFigure(1250,820);
layout = tiledlayout(fig,3,2,'TileSpacing','compact','Padding','loose');
title(layout,'50 Hz campus control benchmark | Recomputed load configuration');
panels = ["FrequencyDip","Frequency_Hz","External frequency dip","Frequency (Hz)"; ...
    "FrequencyDip","P_MW","Active power during frequency dip","Converter P (MW)"; ...
    "LoadStepUp","PCC_Voltage_pu","Campus PCC after computing load increase","PCC voltage (pu)"; ...
    "LoadStepUp","PCS_Current_pu","Converter current after load increase","Current (pu RMS)"; ...
    "IslandReclose","LV_Voltage_pu","Island transition and reclosure","LV voltage (pu RMS)"; ...
    "IslandReclose","Critical_Served_MW","Critical demand served through islanding","Power served (MW)"];
handles = plotPanels(layout,t,panels,control,colors,styles);
addLegend(layout,handles,control);
writeFigure(fig,out,'Campus_Control_Traces');

fig = makeFigure(1250,845);
layout = tiledlayout(fig,3,2,'TileSpacing','compact','Padding','loose');
title(layout,'External fault onset, clearing and recovery | Recomputed configuration');
panels = ["ThreePhaseFault","LV_Voltage_pu","Three-phase fault · LV load bus","LV voltage (pu RMS)"; ...
    "LineToLineFault","LV_Voltage_pu","Line-to-line fault · minimum LV phase","LV voltage (pu RMS)"; ...
    "ThreePhaseFault","PCS_Current_pu","Three-phase fault · converter current","Current (pu RMS)"; ...
    "LineToLineFault","PCC_V2_pu","Line-to-line fault · negative sequence","Negative sequence (pu)"; ...
    "ThreePhaseFault","Q_MVAr","Three-phase fault · converter reactive power","Converter Q (MVAr)"; ...
    "LineToLineFault","Fault_Current_pu","Line-to-line fault · branch current","Fault current (pu RMS)"];
handles = plotPanels(layout,t,panels,control,colors,styles);
addLegend(layout,handles,control);
writeFigure(fig,out,'Campus_Fault_Ride_Through');

fig = makeFigure(1230,790);
layout = tiledlayout(fig,3,2,'TileSpacing','compact','Padding','loose');
title(layout,'Battery dispatch and simulated SOC intervention | Recomputed configuration');
panels = ["BatteryDispatch","P_MW","Grid-connected charge and discharge","Converter P (MW)"; ...
    "BatteryDispatch","DC_Link_V","Regulated storage DC bus","DC link (V)"; ...
    "LowSOC","SOC","Low initial SOC and discharge guard","SOC (%)"; ...
    "LowSOC","P_MW","Converter active power at discharge floor","Converter P (MW)"; ...
    "HighSOC","SOC","High initial SOC and charge guard","SOC (%)"; ...
    "HighSOC","P_MW","Converter active power at charge ceiling","Converter P (MW)"];
handles = plotPanels(layout,t,panels,control,colors,styles);
addLegend(layout,handles,control);
writeFigure(fig,out,'Campus_Battery_And_SOC');

fig = makeFigure(1290,800);
layout = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','loose');
title(layout,'Controller comparison | Identical scenario boundaries and synthetic loads');
selection = ["FrequencyDip","WeakGrid","ThreePhaseFault","LineToLineFault","IslandReclose"];
fields = ["Nadir_Hz","MaxAbsRoCoF_Hz_s","Min_LV_pu","Critical_ENS_kWh"];
headings = ["Frequency nadir","Maximum absolute RoCoF","Minimum service-bus voltage", ...
    "Critical-load energy not supplied"];
units = ["Frequency (Hz)","RoCoF (Hz/s)","LV voltage (pu)","Energy (kWh)"];
for j = 1:numel(fields)
    ax = nexttile(layout);
    matrix = NaN(numel(selection),numel(control));
    for a = 1:numel(selection)
        for b = 1:numel(control)
            row = m(m.Scenario==selection(a) & m.Controller==control(b),:);
            if height(row)==1
                matrix(a,b) = row.(fields(j));
            end
        end
    end
    bars = bar(ax,matrix,'grouped');
    for k = 1:numel(control)
        bars(k).FaceColor = colors(k,:);
    end
    ax.XTick = 1:numel(selection);
    ax.XTickLabel = {'Freq. dip','Weak grid','3-phase fault','LL fault','Island'};
    if j==1
        finite = matrix(isfinite(matrix));
        if ~isempty(finite)
            ylim(ax,[floor(min(finite))-0.5,max(50.5,ceil(max(finite))+0.5)]);
        end
    end
    if j==3
        yline(ax,0.70,'--','Imported study screen','HandleVisibility','off');
    end
    title(ax,headings(j));
    ylabel(ax,units(j));
    grid(ax,'on');
    ax.Layer = 'top';
    if j==1
        addLegend(layout,bars,control);
    end
end
writeFigure(fig,out,'Campus_Controller_Comparison');

plotOutage(t,m,control,colors,styles,out);
end

function plotOutage(t,m,control,colors,styles,out)
fig = makeFigure(1250,795);
layout = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','loose');
title(layout,'Campus utility loss and 50 Hz fault clearance | Recomputed load');
voltage = nexttile(layout,1);
ens = nexttile(layout,2);
short = nexttile(layout,3);
margin = nexttile(layout,4);
hold(voltage,'on');
hold(ens,'on');
hold(short,'on');
hold(margin,'on');
handles = gobjects(numel(control),1);
durations = [16;20;24;100];
caseNames = ["ThreePhaseFault_16ms";"ThreePhaseFault_20ms"; ...
    "ThreePhaseFault_24ms";"ThreePhaseFault"];
for k = 1:numel(control)
    row = t(t.Scenario=="IslandReclose" & t.Controller==control(k),:);
    handles(k) = plot(voltage,row.Time_s,row.LV_Voltage_pu, ...
        'Color',colors(k,:),'LineStyle',styles{k},'LineWidth',1.8);
    post = row(row.Time_s>=1,:);
    deficit = max(0,post.Critical_Demand_MW-post.Critical_Served_MW);
    plot(ens,post.Time_s,cumtrapz(post.Time_s,deficit)/3.6, ...
        'Color',colors(k,:),'LineStyle',styles{k},'LineWidth',1.8);
    row = t(t.Scenario=="ThreePhaseFault_20ms" & t.Controller==control(k),:);
    plot(short,1000*(row.Time_s-1),row.LV_Voltage_pu, ...
        'Color',colors(k,:),'LineStyle',styles{k},'LineWidth',1.8);
    sag = zeros(size(caseNames));
    for j = 1:numel(caseNames)
        metrics = m(m.Scenario==caseNames(j) & m.Controller==control(k),:);
        sag(j) = metrics.Longest_LV_Sag_ms;
    end
    plot(margin,durations,sag,'o','Color',colors(k,:),'LineStyle',styles{k}, ...
        'MarkerSize',5,'LineWidth',1.55);
end
xline(voltage,1,':','Grid opens','HandleVisibility','off','LabelVerticalAlignment','middle');
xline(voltage,2.6,':','Reclose requested','HandleVisibility','off','LabelVerticalAlignment','middle');
yline(voltage,0.70,'--','LV screen','HandleVisibility','off');
yline(short,0.70,'--','LV screen','HandleVisibility','off');
xline(short,0,':','Fault starts','HandleVisibility','off','LabelVerticalAlignment','middle');
xline(short,20,':','Fault clears','HandleVisibility','off','LabelVerticalAlignment','middle');
xlim(voltage,[0.85 3.6]);
xlim(ens,[1 4.6]);
xlim(short,[-15 80]);
yline(margin,20,'--','20 ms screen','HandleVisibility','off');
xline(margin,20,':','One 50 Hz cycle','HandleVisibility','off','LabelVerticalAlignment','middle');
xticks(margin,durations);
title(voltage,'Utility loss and island voltage');
xlabel(voltage,'Time (s)');
ylabel(voltage,'LV voltage (pu RMS)');
title(ens,'Critical load energy not supplied after opening');
xlabel(ens,'Time (s)');
ylabel(ens,'Cumulative energy (kWh)');
title(short,'One-cycle three-phase fault');
xlabel(short,'Time from fault inception (ms)');
ylabel(short,'LV voltage (pu RMS)');
title(margin,'Fault duration versus longest LV sag');
xlabel(margin,'Scheduled fault duration (ms)');
ylabel(margin,'Total time below 0.70 pu (ms)');
for ax = [voltage,ens,short,margin]
    grid(ax,'on');
    ax.Layer = 'top';
end
addLegend(layout,handles,control);
writeFigure(fig,out,'Campus_Outage_And_Clearing_Margin');
end

function handles = plotPanels(layout,t,panels,control,colors,styles)
handles = gobjects(numel(control),1);
for panel = 1:size(panels,1)
    ax = nexttile(layout);
    hold(ax,'on');
    caseName = panels(panel,1);
    field = panels(panel,2);
    for k = 1:numel(control)
        row = t(t.Scenario==caseName & t.Controller==control(k),:);
        assert(~isempty(row),'phase2:PlotCase','Required case is missing.');
        y = row.(field);
        if field=="SOC"
            y = 100*y;
        end
        h = plot(ax,row.Time_s,y,'Color',colors(k,:),'LineStyle',styles{k},'LineWidth',1.65);
        if panel==1
            handles(k) = h;
        end
    end
    xline(ax,1,':','HandleVisibility','off');
    if contains(caseName,"Fault")
        xline(ax,1.10,':','Clear','HandleVisibility','off');
        xlim(ax,[0.85 1.60]);
    end
    if field=="LV_Voltage_pu"
        yline(ax,0.70,'--','LV screen','HandleVisibility','off');
    elseif field=="PCS_Current_pu"
        yline(ax,1.10,'--','Reference cap','HandleVisibility','off');
    end
    title(ax,panels(panel,3));
    xlabel(ax,'Time (s)');
    ylabel(ax,panels(panel,4));
    grid(ax,'on');
    ax.Layer = 'top';
end
end

function fig = makeFigure(w,h)
fig = figure('Visible','off','Color','w','Position',[0 0 w h]);
end

function addLegend(layout,handles,names)
lg = legend(handles,cellstr(names),'NumColumns',numel(names),'Box','off','FontSize',10);
lg.Layout.Tile = 'south';
end

function writeFigure(fig,out,name)
exportgraphics(fig,fullfile(out,name+".png"),'Resolution',300);
exportgraphics(fig,fullfile(out,name+".pdf"),'ContentType','vector');
close(fig);
end
