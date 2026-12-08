function plot_phase2_design(p,bounds,out)
%PLOT_PHASE2_DESIGN Visualize the limiting reactor and DC design screens.
fig = figure('Visible','off','Color','w','Position',[0 0 1250 520]);
layout = tiledlayout(fig,1,2,'TileSpacing','compact','Padding','loose');
title(layout,'50 Hz engineering design margins and model boundaries');
labels = unique(bounds.Shunt_Set,'stable');
colors = [0.06 0.43 0.40;0.72 0.23 0.13];
ax = nexttile(layout);
hold(ax,'on');
for k = 1:numel(labels)
    row = sortrows(bounds(bounds.Shunt_Set==labels(k) & bounds.Fault_R_ohm==0,:),'Reactor_mH');
    plot(ax,row.Reactor_mH,row.Optimistic_PCC_pu,'--','Color',colors(k,:), ...
        'LineWidth',1.5,'DisplayName',labels(k)+" PCC");
    plot(ax,row.Reactor_mH,row.Optimistic_LV_pu,'o-','Color',colors(k,:), ...
        'LineWidth',1.5,'DisplayName',labels(k)+" LV");
end
yline(ax,0.70,':','LV screen','HandleVisibility','off');
xline(ax,7.5,':','Inherited physical L','LabelVerticalAlignment','bottom','HandleVisibility','off');
ylim(ax,[0.10 0.76]);
legend(ax,'Location','northwest','FontSize',8);
xlabel(ax,'Hypothetical series fault reactor (mH)');
ylabel(ax,'Static optimistic voltage ceiling (pu)');
title(ax,'Balanced island-source bolted-fault screen');
grid(ax,'on');
ax = nexttile(layout);
hold(ax,'on');
dc_V = linspace(950,1450,101);
fundamental_V = dc_V/sqrt(2);
iPhase = conj(p.module_battery_MW*1e6*(1+1i*tan(acos(p.loadPF))) ...
    /(sqrt(3)*p.VacModule_kV*1000));
z = (p.Rfilter_ohm+p.moduleTransformerResistance_ohm) ...
    +1i*p.omega*(p.Lfilter_H+p.moduleTransformerLeakage_H);
required_V = sqrt(3)*abs(p.VacModule_kV*1000/sqrt(3)+z*iPhase);
plot(ax,dc_V,fundamental_V,'LineWidth',1.8,'Color',colors(1,:), ...
    'DisplayName','Ideal linear min–max modulation');
yline(ax,required_V,'--','Rated-PF command','Color',colors(2,:), ...
    'LineWidth',1.4,'HandleVisibility','off');
xline(ax,p.VdcMin_V,':','Low DC threshold','LabelVerticalAlignment','bottom','HandleVisibility','off');
xline(ax,p.Vdc_V,':','Nominal DC voltage','LabelVerticalAlignment','bottom','HandleVisibility','off');
xlabel(ax,'Module DC voltage (V)');
ylabel(ax,'Fundamental line-to-line command (V RMS)');
title(ax,'Converter modulation headroom');
grid(ax,'on');
exportgraphics(fig,fullfile(out,'European_Design_Margins.png'),'Resolution',300);
exportgraphics(fig,fullfile(out,'European_Design_Margins.pdf'),'ContentType','vector');
close(fig);
end
