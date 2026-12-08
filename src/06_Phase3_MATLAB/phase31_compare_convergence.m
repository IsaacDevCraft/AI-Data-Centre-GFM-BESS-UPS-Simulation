% Compare genuinely refined PLECS Discrete State-Space electrical sample times.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
resultRoot = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development');
outDir = fullfile(root,'17_Phase3_1_Validation');
if ~isfolder(outDir), mkdir(outDir); end
folders = ["phase31_regression_base_rerun"; ...
           "phase31_convergence_5us"; ...
           "phase31_convergence_2p5us"];
stepUs = [10; 5; 2.5];
metricNames = ["OutputPhaseRMS_PreFault_V";"OutputPhaseRMS_PostFault_V"; ...
    "OutputPhaseRMS_PostStep_V";"OutputPhaseTotalRMS_PreFault_V"; ...
    "OutputPhaseTotalRMS_PostFault_V";"OutputPhaseTotalRMS_PostStep_V"; ...
    "OutputVoltageTHD_PreFault_pct";"OutputVoltageTHD_PostFault_pct"; ...
    "OutputVoltageTHD_PostStep_pct";"OutputPower_PreFault_W"; ...
    "OutputPower_PostStep_W";"OutputCurrent_RMS_A";"OutputCurrent_Peak_A"; ...
    "BatteryCurrent_AbsPeak_A";"BatteryPower_DischargePeak_W"; ...
    "BatteryPower_ChargePeak_W";"BatteryTerminalEnergy_J";"DCLink_Min_V"; ...
    "DCLink_Max_V";"DCEnergyResidual_J";"DCEnergyResidualFraction"; ...
    "DCCapacitorEnergyChange_J";"GridEnergy_AC_J";"LoadEnergy_AC_J"; ...
    "OutputFilterCopperLoss_J"];
metricRows = cell(3,1); traces = cell(3,1);
for k = 1:numel(folders)
    folder = fullfile(resultRoot,folders(k));
    T = readtable(fullfile(folder,'UPS_Campaign_Metrics.csv'));
    idx = T.InitialSOC==0.80 & T.FaultMode==1 & strcmp(string(T.Variant),'Averaged');
    assert(nnz(idx)==1,'phase31:MetricCase','Expected one averaged SOC 80%% sag metric row.');
    row = T(idx,:);
    assert(all(ismember(metricNames,string(row.Properties.VariableNames))), ...
        'phase31:MetricSchema','Required metric missing from campaign output.');
    row.CircuitSampleTime_us = stepUs(k);
    metricRows{k} = row;
    traces{k} = readtable(fullfile(folder,'AVG_Sag_SOC80_trace.csv'));
end
metrics = vertcat(metricRows{:});
writetable(metrics,fullfile(outDir,'Phase31_Convergence_Metrics.csv'));
metricValues = zeros(numel(stepUs),numel(metricNames));
for j=1:numel(metricNames), metricValues(:,j)=metrics.(metricNames(j)); end

% Predeclared criteria file governs the two adjacent comparisons.
metricCol = strings(0,1); pairCol = strings(0,1); coarseCol = zeros(0,1);
fineCol = zeros(0,1); deltaCol = zeros(0,1); measureCol = zeros(0,1);
limitCol = zeros(0,1); unitsCol = strings(0,1); passCol = false(0,1);
for pair=1:2
    for j=1:numel(metricNames)
        coarse=metricValues(pair,j); fine=metricValues(pair+1,j);
        delta=abs(fine-coarse);
        nm=metricNames(j);
        if contains(nm,'OutputVoltageTHD')
            mode="absolute_pp"; limit=0.1; measure=delta; units="percentage point";
        elseif nm=="DCEnergyResidualFraction"
            mode="absolute_pp"; limit=0.05; measure=100*delta; units="percentage point";
        elseif any(nm==["BatteryCurrent_AbsPeak_A","BatteryPower_DischargePeak_W", ...
                "BatteryPower_ChargePeak_W","OutputCurrent_Peak_A"])
            mode="relative_percent"; limit=1.0; measure=100*delta/max(abs(coarse),eps); units="percent";
        else
            mode="relative_percent"; limit=0.5; measure=100*delta/max(abs(coarse),eps); units="percent";
        end
        metricCol(end+1,1)=nm; %#ok<AGROW>
        pairCol(end+1,1)=sprintf('%.1f_to_%.1f_us',stepUs(pair),stepUs(pair+1)); %#ok<AGROW>
        coarseCol(end+1,1)=coarse; fineCol(end+1,1)=fine; deltaCol(end+1,1)=delta; %#ok<AGROW>
        measureCol(end+1,1)=measure; limitCol(end+1,1)=limit; unitsCol(end+1,1)=units; %#ok<AGROW>
        passCol(end+1,1)=measure<=limit; %#ok<AGROW>
    end
end
% Absolute DC-link KCL energy residual screen, reported separately from convergence.
for k=1:numel(stepUs)
    fractionPct=100*abs(metrics.DCEnergyResidualFraction(k));
    metricCol(end+1,1)="DCEnergyResidualFraction_absolute"; %#ok<AGROW>
    pairCol(end+1,1)=sprintf('%.1f_us',stepUs(k)); %#ok<AGROW>
    coarseCol(end+1,1)=metrics.DCEnergyResidualFraction(k); %#ok<AGROW>
    fineCol(end+1,1)=metrics.DCEnergyResidualFraction(k); %#ok<AGROW>
    deltaCol(end+1,1)=0; measureCol(end+1,1)=fractionPct; %#ok<AGROW>
    limitCol(end+1,1)=0.20; unitsCol(end+1,1)="percent"; %#ok<AGROW>
    passCol(end+1,1)=fractionPct<=0.20; %#ok<AGROW>
end
comparison = table(metricCol,pairCol,coarseCol,fineCol,deltaCol,measureCol, ...
    limitCol,unitsCol,passCol,'VariableNames',{'Metric','StepPair','CoarseValue', ...
    'FineValue','AbsoluteChange','CriterionValue','CriterionLimit','CriterionUnits','Passed'});
writetable(comparison,fullfile(outDir,'Phase31_Convergence_Comparison.csv'));

% Full measured-port energy ledger, with electrical storage changes and
% converter residual losses derived from AC/DC terminal energy differences.
filterL_H_per_phase=250e-6; filterC_F_per_phase=22e-6;
eRectifierDC=zeros(3,1); eBatteryDC=zeros(3,1); eInverterDC=zeros(3,1);
deltaFilterEnergy=zeros(3,1); rectifierResidual=zeros(3,1);
batteryDcDcResidual=zeros(3,1); inverterFilterResidual=zeros(3,1);
systemResidual=zeros(3,1);
for k=1:3
    z=traces{k}; t=z.Time_s; vdc=z.DCLink_V;
    eRectifierDC(k)=trapz(t,vdc.*z.RectifierDCCurrent_A);
    eBatteryDC(k)=trapz(t,vdc.*z.BatteryDCCurrent_A);
    eInverterDC(k)=trapz(t,vdc.*z.InverterDCCurrent_A);
    i0=[z.LoadIA_A(1),z.LoadIB_A(1),z.LoadIC_A(1)];
    i1=[z.LoadIA_A(end),z.LoadIB_A(end),z.LoadIC_A(end)];
    v0=[z.LoadVA_V(1),z.LoadVB_V(1),z.LoadVC_V(1)];
    v1=[z.LoadVA_V(end),z.LoadVB_V(end),z.LoadVC_V(end)];
    deltaFilterEnergy(k)=0.5*filterL_H_per_phase*(sum(i1.^2)-sum(i0.^2))+ ...
        0.5*filterC_F_per_phase*(sum(v1.^2)-sum(v0.^2));
    rectifierResidual(k)=metrics.GridEnergy_AC_J(k)-eRectifierDC(k);
    batteryDcDcResidual(k)=metrics.BatteryTerminalEnergy_J(k)-eBatteryDC(k);
    inverterFilterResidual(k)=eInverterDC(k)-metrics.LoadEnergy_AC_J(k)- ...
        metrics.OutputFilterCopperLoss_J(k)-deltaFilterEnergy(k);
    systemResidual(k)=metrics.GridEnergy_AC_J(k)+metrics.BatteryTerminalEnergy_J(k)- ...
        metrics.LoadEnergy_AC_J(k)-metrics.OutputFilterCopperLoss_J(k)- ...
        rectifierResidual(k)-batteryDcDcResidual(k)-inverterFilterResidual(k)- ...
        metrics.DCCapacitorEnergyChange_J(k)-deltaFilterEnergy(k);
end
energy = table(stepUs,metrics.GridEnergy_AC_J,eRectifierDC,rectifierResidual, ...
    metrics.BatteryTerminalEnergy_J,eBatteryDC,batteryDcDcResidual,eInverterDC, ...
    metrics.LoadEnergy_AC_J,metrics.OutputFilterCopperLoss_J, ...
    deltaFilterEnergy,inverterFilterResidual,metrics.DCCapacitorEnergyChange_J, ...
    metrics.DCEnergyResidual_J,metrics.DCEnergyResidualFraction,systemResidual, ...
    'VariableNames',{'PLECS_SampleTime_us','GridEnergy_AC_J','RectifierDCEnergy_J', ...
    'RectifierACDCResidual_J','BatteryTerminalEnergy_J','BatteryDCEnergy_J', ...
    'BatteryDCDCResidual_J','InverterDCEnergy_J','LoadEnergy_AC_J', ...
    'OutputFilterCopperLoss_J','OutputLCStoredEnergyChange_J', ...
    'InverterAndUnmeteredFilterResidual_J','DCCapacitorEnergyChange_J', ...
    'DCLink_KCL_Residual_J','DCLink_KCL_ResidualFraction','WholeSystemBalanceResidual_J'});
energy.AbsoluteMeasuredInputEnergy_J=abs(energy.GridEnergy_AC_J)+abs(energy.BatteryTerminalEnergy_J);
energy.WholeSystemResidual_pct=100*abs(energy.WholeSystemBalanceResidual_J) ./ ...
    max(energy.AbsoluteMeasuredInputEnergy_J,eps);
writetable(energy,fullfile(outDir,'Phase31_Energy_Ledger.csv'));

% Metric convergence figure.
fig=figure('Color','w','Position',[80 80 1250 780]);
tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile; plot(stepUs,metrics.OutputPhaseRMS_PostFault_V,'o-','LineWidth',1.8); ...
    set(ax,'XScale','log','XDir','reverse','XTick',sort(stepUs,'ascend')); grid(ax,'on'); ...
    xlabel(ax,'PLECS electrical sample time (us)'); ylabel(ax,'Fundamental RMS (V)'); ...
    title(ax,'Critical-load voltage during post-fault window');
ax=nexttile; plot(stepUs,metrics.BatteryCurrent_AbsPeak_A,'o-','LineWidth',1.8); ...
    set(ax,'XScale','log','XDir','reverse','XTick',sort(stepUs,'ascend')); grid(ax,'on'); ...
    xlabel(ax,'PLECS electrical sample time (us)'); ylabel(ax,'Peak battery current (A)'); ...
    title(ax,'Battery current stress');
ax=nexttile; plot(stepUs,metrics.DCLink_Min_V,'o-','LineWidth',1.8); hold(ax,'on'); ...
    plot(stepUs,metrics.DCLink_Max_V,'s-','LineWidth',1.8); ...
    set(ax,'XScale','log','XDir','reverse','XTick',sort(stepUs,'ascend')); grid(ax,'on'); ...
    xlabel(ax,'PLECS electrical sample time (us)'); ylabel(ax,'DC-link voltage (V)'); ...
    title(ax,'DC-link extrema'); legend(ax,{'Minimum','Maximum'},'Location','best');
ax=nexttile; plot(stepUs,100*metrics.DCEnergyResidualFraction,'o-','LineWidth',1.8); ...
    set(ax,'XScale','log','XDir','reverse','XTick',sort(stepUs,'ascend')); grid(ax,'on'); ...
    xlabel(ax,'PLECS electrical sample time (us)'); ylabel(ax,'KCL energy residual (%)'); ...
    title(ax,'Normalized DC-link energy residual');
sgtitle(fig,'Averaged UPS module numerical refinement | 20 us controller period');
exportgraphics(fig,fullfile(outDir,'Phase31_Convergence_Metrics.png'),'Resolution',300);
exportgraphics(fig,fullfile(outDir,'Phase31_Convergence_Metrics.pdf'),'ContentType','vector');

% Align traces on physical time and overlay the disturbance window.
fig2=figure('Color','w','Position',[80 80 1250 780]);
tiledlayout(fig2,2,2,'TileSpacing','compact','Padding','compact');
cols=[0.1 0.35 0.7;0.85 0.3 0.15;0.15 0.6 0.35];
styles={'-','--',':'}; labels={'10 us','5 us','2.5 us'};
for k=1:3
    z=traces{k}; mask=z.Time_s>=0.035 & z.Time_s<=0.065;
    ax=nexttile(1); plot(ax,z.Time_s(mask)*1000,z.LoadVA_V(mask), ...
        'Color',cols(k,:),'LineStyle',styles{k},'LineWidth',1.3); hold(ax,'on');
    ax=nexttile(2); plot(ax,z.Time_s(mask)*1000,z.Battery_A(mask), ...
        'Color',cols(k,:),'LineStyle',styles{k},'LineWidth',1.3); hold(ax,'on');
    ax=nexttile(3); plot(ax,z.Time_s(mask)*1000,z.DCLink_V(mask), ...
        'Color',cols(k,:),'LineStyle',styles{k},'LineWidth',1.3); hold(ax,'on');
    ax=nexttile(4); plot(ax,z.Time_s*1000,z.LoadPowerCommand_W/1000, ...
        'Color',cols(k,:),'LineStyle',styles{k},'LineWidth',1.3); hold(ax,'on');
end
ax=nexttile(1); grid(ax,'on'); xlabel(ax,'Time (ms)'); ylabel(ax,'Phase-a output voltage (V)'); title(ax,'UPS critical-load voltage');
ax=nexttile(2); grid(ax,'on'); xlabel(ax,'Time (ms)'); ylabel(ax,'Battery terminal current (A)'); title(ax,'Battery current');
ax=nexttile(3); grid(ax,'on'); xlabel(ax,'Time (ms)'); ylabel(ax,'DC-link voltage (V)'); title(ax,'DC link');
ax=nexttile(4); grid(ax,'on'); xlabel(ax,'Time (ms)'); ylabel(ax,'Load command (kW)'); title(ax,'Load step context');
for j=1:4, ax=nexttile(j); xlim(ax,[35 65]); if j==4, xlim(ax,[0 120]); end; legend(ax,labels,'Location','best'); end
sgtitle(fig2,'Disturbance traces at refined PLECS electrical sample times');
exportgraphics(fig2,fullfile(outDir,'Phase31_Convergence_Traces.png'),'Resolution',300);
exportgraphics(fig2,fullfile(outDir,'Phase31_Convergence_Traces.pdf'),'ContentType','vector');

allPass=all(comparison.Passed);
save(fullfile(outDir,'Phase31_Convergence_Analysis.mat'),'metrics','comparison','energy','allPass','stepUs');
fprintf('Adjacent refinement criteria: %d/%d passed. Overall=%d\n', ...
    nnz(comparison.Passed),height(comparison),allPass);
disp(comparison(:,{'Metric','StepPair','CriterionValue','CriterionLimit','CriterionUnits','Passed'}));
disp(energy);
