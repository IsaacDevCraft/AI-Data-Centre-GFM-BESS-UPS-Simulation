function summary = run_coupled_campaign_r8()
%RUN_COUPLED_CAMPAIGN_R2 Execute the revision 2 integrated averaged campus models.
%  This development campaign retains the Phase 2 grid-following BESS module.
%  The UPS rectifier AC interface is a measured, constant-impedance equivalent;
%  it is not a controlled PFC or semiconductor rectifier model. Results are
%  simulation evidence only and must not be presented as hardware validation.

here = fileparts(mfilename('fullpath'));
versionRoot = fileparts(here);
modelDir = fullfile(versionRoot,'models');
resultDir = fullfile(versionRoot,'results','integrated_campus_v0_4','r8');
figureDir = fullfile(versionRoot,'figures','integrated_campus_v0_4','r8');
if ~isfolder(resultDir), mkdir(resultDir); end
if ~isfolder(figureDir), mkdir(figureDir); end

plecsPath = which('plecslib');
if isempty(plecsPath)
    error('Phase32:MissingPLECS','PLECS Blockset is not on the MATLAB path.');
end
licenseStatus = plecs('checkout');
if licenseStatus ~= 1
    error('Phase32:PLECSLicense','PLECS license checkout did not succeed.');
end

scenarioLabels = ["Normal"; "SourceSag_0p06pu_50to90ms"];
scenarioFiles = ["Phase32_CampusCoupled_Averaged_Normal_r8.slx"; ...
    "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r8.slx"];
resultList = cell(numel(scenarioLabels),1);
summaryRows = cell(numel(scenarioLabels),1);
runLog = strings(0,1);

for k = 1:numel(scenarioLabels)
    modelPath = fullfile(modelDir,scenarioFiles(k));
    [~,modelName] = fileparts(modelPath);
    if ~isfile(modelPath)
        runLog(end+1) = "MISSING " + modelPath; %#ok<AGROW>
        continue
    end
    try
        if ~bdIsLoaded(modelName)
            load_system(modelPath);
        end
        solver = struct('Solver',get_param(modelName,'Solver'), ...
            'SolverType',get_param(modelName,'SolverType'), ...
            'FixedStep',get_param(modelName,'FixedStep'), ...
            'PLECSPath',plecsPath, 'PLECSLicense',licenseStatus, ...
            'MATLABRelease',version('-release'));
        simIn = Simulink.SimulationInput(modelName);
        simIn = simIn.setModelParameter('StopTime','0.15', ...
            'ReturnWorkspaceOutputs','on');
        fprintf('Running integrated %s case with solver %s, fixed step %s s.\n', ...
            scenarioLabels(k),solver.Solver,solver.FixedStep);
        simOut = sim(simIn);
        raw = simOut.get('Phase32CampusCoupledRaw');
        if isempty(raw)
            error('Phase32:MissingOutput','To Workspace output Phase32CampusCoupledRaw was not returned.');
        end
        [time,data] = unpackRaw(raw);
        names = channelNames();
        if size(data,2) ~= numel(names)
            if size(data,1) == numel(names)
                data = data.';
            else
                error('Phase32:ChannelCount','Expected %d channels, received %d.', ...
                    numel(names),size(data,2));
            end
        end
        if any(~isfinite(data(:))) || any(~isfinite(time(:)))
            error('Phase32:Nonfinite','Simulation output contains a nonfinite value.');
        end

        metrics = calculateMetrics(time,data,scenarioLabels(k));
        result = struct('scenario',scenarioLabels(k),'time_s',time, ...
            'data',data,'channel_names',{names},'solver',solver,'metrics',metrics, ...
            'source_model',modelPath,'evidence_class', ...
            'Native MATLAB/Simulink with PLECS Blockset simulation; averaged UPS rectifier represented by measured constant-impedance branches, not controlled PFC');
        resultList{k} = result;
        summaryRows{k} = metrics;
        rawTable = array2table([time(:),data], ...
            'VariableNames',[{'Time_s'},names]);
        writetable(rawTable,fullfile(resultDir,"Trace_"+scenarioLabels(k)+".csv"));
        save(fullfile(resultDir,"Raw_"+scenarioLabels(k)+".mat"), ...
            'time','data','names','solver','metrics','-v7.3');
        runLog(end+1) = "PASS_EXECUTION " + scenarioLabels(k) + ...
            " | samples=" + num2str(numel(time)) + " | channels=" + num2str(size(data,2)); %#ok<AGROW>
        plotScenario(time,data,scenarioLabels(k),figureDir);
        save(fullfile(resultDir,'Checkpoint.mat'),'resultList','summaryRows','runLog','-v7.3');
    catch ME
        detail = getReport(ME,'extended','hyperlinks','off');
        runLog(end+1) = "FAIL_EXECUTION " + scenarioLabels(k) + " | " + string(ME.message); %#ok<AGROW>
        fid = fopen(fullfile(resultDir,"Failure_r8_"+scenarioLabels(k)+".txt"),'w');
        if fid >= 0
            fprintf(fid,'%s\n',detail);
            fclose(fid);
        end
        save(fullfile(resultDir,'Checkpoint.mat'),'resultList','summaryRows','runLog','-v7.3');
    end
end

validRows = summaryRows(~cellfun(@isempty,summaryRows));
if ~isempty(validRows)
    summary = vertcat(validRows{:});
    writetable(summary,fullfile(resultDir,'Metrics.csv'));
else
    summary = table();
end
fid = fopen(fullfile(resultDir,'Execution_Log.txt'),'w');
if fid >= 0
    fprintf(fid,'MATLAB R%s\nPLECS path: %s\nPLECS checkout: %d\n', ...
        version('-release'),plecsPath,licenseStatus);
    fprintf(fid,'%s\n',runLog);
    fclose(fid);
end
save(fullfile(resultDir,'Campaign_Results.mat'),'resultList','summary','runLog','-v7.3');
disp(summary);
disp(runLog);
end

function [time,data] = unpackRaw(raw)
if isa(raw,'timeseries')
    time = raw.Time;
    data = squeeze(raw.Data);
elseif isa(raw,'Simulink.SimulationData.Dataset')
    if raw.numElements ~= 1
        error('Phase32:DatasetWidth','Expected a single vector output in the Dataset.');
    end
    element = raw.getElement(1).Values;
    time = element.Time;
    data = squeeze(element.Data);
elseif isstruct(raw) && isfield(raw,'time') && isfield(raw,'signals')
    time = raw.time;
    data = squeeze(raw.signals.values);
else
    error('Phase32:OutputType','Unrecognized PLECS To Workspace output class %s.',class(raw));
end
time = time(:);
if ndims(data) > 2
    data = reshape(data,size(data,1),[]);
end
end

function names = channelNames()
bess = {'BESS_Ia_A','BESS_Ib_A','BESS_Ic_A','BESS_Vdc_V','BESS_Ibattery_A', ...
    'BESS_PCC_Va_V','BESS_PCC_Vb_V','BESS_PCC_Vc_V','BESS_SOC','BESS_Trip', ...
    'BESS_Pcommand_W','BESS_PoleVa_V','BESS_PoleVb_V','BESS_PoleVc_V', ...
    'Utility_Source_Va_V','Utility_Source_Vb_V','Utility_Source_Vc_V', ...
    'BESS_Breaker_Command','BESS_Gate_AH','BESS_Gate_AL','BESS_Gate_BH', ...
    'BESS_Gate_BL','BESS_Gate_CH','BESS_Gate_CL','BESS_AvgVa_V', ...
    'BESS_AvgVb_V','BESS_AvgVc_V','BESS_AvgIdc_A'};
ups = {'UPS_Rectifier_Ia_A','UPS_Rectifier_Ib_A','UPS_Rectifier_Ic_A', ...
    'UPS_Vdc_V','UPS_BatteryCurrent_A','UPS_Critical_Va_V','UPS_Critical_Vb_V', ...
    'UPS_Critical_Vc_V','UPS_SOC','UPS_Trip','UPS_LoadCommand_W', ...
    'UPS_InverterPoleVa_V','UPS_InverterPoleVb_V','UPS_InverterPoleVc_V', ...
    'UPS_FeedbackGridVa_V','UPS_FeedbackGridVb_V','UPS_FeedbackGridVc_V', ...
    'UPS_GridCloseCommand','UPS_Gate_AH','UPS_Gate_AL','UPS_Gate_BH', ...
    'UPS_Gate_BL','UPS_Gate_CH','UPS_Gate_CL','UPS_OutputIa_A', ...
    'UPS_OutputIb_A','UPS_OutputIc_A','UPS_RectifierDcCurrent_A', ...
    'UPS_BatteryDcCurrent_A','UPS_InverterDcCurrent_A'};
campus = {'Campus_LV_Va_V','Campus_LV_Vb_V','Campus_LV_Vc_V', ...
    'Campus_ServiceTransformer_Ia_A','Campus_ServiceTransformer_Ib_A', ...
    'Campus_ServiceTransformer_Ic_A','Utility_Thevenin_Ia_A', ...
    'Utility_Thevenin_Ib_A','Utility_Thevenin_Ic_A'};
names = [bess,ups,campus];
end

function metrics = calculateMetrics(t,y,label)
vLV = y(:,59:61);
vCritical = y(:,34:36);
vLVpu = sqrt(mean(vLV.^2,2))/(400/sqrt(3));
vCriticalpu = sqrt(mean(vCritical.^2,2))/(400/sqrt(3));
dt = median(diff(t));
under = vLVpu < 0.70;
longestUV = longestRun(under)*dt;
if label == "SourceSag_0p06pu_50to90ms"
    during = t>=0.05 & t<0.09;
    minLV = min(vLVpu(during));
    after = find(t>=0.09 & vLVpu>=0.95);
    recovery = NaN;
    for j = after(:).'
        if all(vLVpu(j:end)>=0.95)
            recovery = t(j)-0.09;
            break
        end
    end
else
    minLV = min(vLVpu);
    recovery = NaN;
end

vdc = y(:,32);
irect = y(:,56);
ibatDc = y(:,57);
iInvDc = y(:,58);
pRect = vdc.*irect;
pBatDc = vdc.*ibatDc;
pInv = vdc.*iInvDc;
energyResidual = cumtrapz(t,pRect+pBatDc-pInv) - 0.5*0.24*(vdc.^2-vdc(1)^2);
energyThroughput = trapz(t,abs(pRect)+abs(pBatDc)+abs(pInv));
energyErrorPct = 100*max(abs(energyResidual))/max(energyThroughput,1);

upsIbat = y(:,33);
upsSoc = y(:,37);
upsSocPred = upsSoc(1)-cumtrapz(t,upsIbat)/(3600*982.8);
socEquationError = max(abs(upsSoc-upsSocPred));
upsVdc = vdc;
upsTrip = max(y(:,38));
upsIoutPeak = max(max(abs(y(:,53:55))));
upsRatedRmsA = 3.0e6/(sqrt(3)*400);
upsIoutPuPeak = upsIoutPeak/(sqrt(2)*upsRatedRmsA);
upsIgridPeak = max(max(abs(y(:,29:31))));
upsIgridPuPeak = upsIgridPeak/(sqrt(2)*upsRatedRmsA);
upsBatteryDischargeA = max(upsIbat);
upsBatteryChargeA = max(-upsIbat);
bessPeak = max(max(abs(y(:,1:3))));
bessRatedRmsA = 3.75e6/(sqrt(3)*660);
bessCurrentPu = bessPeak/(sqrt(2)*bessRatedRmsA);
bessTrip = max(y(:,10));

metrics = table(label,min(vLVpu),minLV,longestUV*1000,recovery*1000, ...
    min(vCriticalpu),max(vCriticalpu),min(upsVdc),max(upsVdc), ...
    max(abs(upsIbat)),upsBatteryDischargeA,upsBatteryChargeA, ...
    min(upsSoc),max(upsSoc),upsTrip,upsIoutPuPeak,upsIgridPuPeak, ...
    bessCurrentPu,bessTrip,energyErrorPct,socEquationError, ...
    'VariableNames',{'Scenario','Min_CampusLV_pu','Min_CampusLV_DuringSag_pu', ...
    'Longest_Campus_UV_ms','CampusLV_RecoveryTo095_ms','Min_CriticalOutput_pu', ...
    'Max_CriticalOutput_pu','Min_UPS_Vdc_V','Max_UPS_Vdc_V','Peak_UPS_Battery_A', ...
    'Max_UPS_Discharge_A','Max_UPS_Charge_A','Min_UPS_SOC','Max_UPS_SOC', ...
    'UPS_Trip','Peak_UPS_OutputCurrent_pu','Peak_UPS_RectifierCurrent_pu', ...
    'Peak_BESSCurrent_pu','BESS_Trip','UPS_DC_EnergyBalance_Error_pct', ...
    'UPS_SOC_Equation_Max_Error'});
end

function count = longestRun(mask)
edges = diff([false;mask(:);false]);
starts = find(edges==1);
stops = find(edges==-1)-1;
if isempty(starts)
    count = 0;
else
    count = max(stops-starts+1);
end
end

function plotScenario(t,y,label,figureDir)
vLVpu = sqrt(mean(y(:,59:61).^2,2))/(400/sqrt(3));
vCriticalpu = sqrt(mean(y(:,34:36).^2,2))/(400/sqrt(3));
fig = figure('Visible','off','Color','w','Position',[100 100 1200 800]);
tl = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
nexttile(tl);
plot(t,vLVpu,'LineWidth',1.5); hold on;
plot(t,vCriticalpu,'LineWidth',1.5);
yline(0.70,'k--','Campus screen 0.70 pu');
xline(0.05,':','Sag start'); xline(0.09,':','Sag clear');
grid on; xlabel('Time (s)'); ylabel('RMS voltage (pu)');
title('Campus LV bus and isolated UPS critical output');
legend('Campus LV bus','UPS critical output','Location','best');
nexttile(tl);
plot(t,y(:,32),'LineWidth',1.5); grid on;
xlabel('Time (s)'); ylabel('UPS DC-link voltage (V)');
title('UPS DC-link response');
nexttile(tl);
plot(t,y(:,33),'LineWidth',1.4); grid on;
xlabel('Time (s)'); ylabel('UPS battery current (A)');
title('UPS battery current');
nexttile(tl);
plot(t,y(:,37),'LineWidth',1.5); hold on;
plot(t,y(:,9),'LineWidth',1.5);
grid on; xlabel('Time (s)'); ylabel('State of charge (pu)');
title('UPS and BESS state of charge');
legend('UPS battery','BESS battery','Location','best');
title(tl,"Integrated campus PLECS model: " + label,'FontWeight','bold');
exportgraphics(fig,fullfile(figureDir,"Campus_UPS_Response_"+label+".png"),'Resolution',300);
savefig(fig,fullfile(figureDir,"Campus_UPS_Response_"+label+".fig"));
close(fig);
end

