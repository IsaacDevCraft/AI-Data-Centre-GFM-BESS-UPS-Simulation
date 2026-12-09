function result = run_coupled_separateUPS_diagnostic_r14()
% Startup isolation only: UPS remains electrically separate from campus LV.
here = fileparts(mfilename('fullpath'));
versionRoot = fileparts(here);
modelName = 'Phase32_CampusCoupled_SeparateUPS_Normal_r14';
modelPath = fullfile(versionRoot,'models',[modelName '.slx']);
resultDir = fullfile(versionRoot,'results','integrated_campus_v0_4','r14_separateUPS');
if ~isfolder(resultDir), mkdir(resultDir); end
result = struct('model',modelPath,'MATLABRelease',version('-release'), ...
    'status','NOT_RUN','topology_note','UPS has its own 400 V source; this is not a campus-coupled UPS test.');
try
    if ~isfile(modelPath), error('Phase32:MissingModel','Missing model: %s',modelPath); end
    if ~bdIsLoaded(modelName), load_system(modelPath); end
    result.solver = struct('Solver',get_param(modelName,'Solver'), ...
        'SolverType',get_param(modelName,'SolverType'), ...
        'FixedStep',get_param(modelName,'FixedStep'));
    simIn = Simulink.SimulationInput(modelName);
    simIn = simIn.setModelParameter('StopTime','0.15','ReturnWorkspaceOutputs','on');
    simOut = sim(simIn);
    raw = simOut.get('Phase32CampusCoupledRaw');
    if isempty(raw), error('Phase32:MissingOutput','PLECS returned no raw output.'); end
    [time,data] = unpackRaw(raw);
    names = channelNames();
    if size(data,2) ~= 67
        error('Phase32:ChannelCount','Expected 67 diagnostic channels, received %d.',size(data,2));
    end
    if numel(time) ~= size(data,1) || any(~isfinite(time)) || any(~isfinite(data(:)))
        error('Phase32:Nonfinite','Diagnostic output has invalid time/data dimensions or nonfinite values.');
    end
    writetable(array2table([time(:),data],'VariableNames',[{'Time_s'},names]), ...
        fullfile(resultDir,'Trace_SeparateUPS_Normal.csv'));
    save(fullfile(resultDir,'Raw_SeparateUPS_Normal.mat'), ...
        'time','data','names','-v7.3');
    plotDiagnostic(time,data,resultDir);
    result.status = 'PASS_START_AND_SIM_SEPARATE_SOURCES';
    result.samples = numel(time);
    result.channels = size(data,2);
    result.UPS_source_note = 'UPS source is separate from campus LV. Passing this diagnostic would not establish integrated UPS continuity.';
catch ME
    result.status = 'FAIL_START_OR_SIM';
    result.message = ME.message;
    result.report = getReport(ME,'extended','hyperlinks','off');
end
save(fullfile(resultDir,'Checkpoint.mat'),'result','-v7.3');
fid = fopen(fullfile(resultDir,'Execution_Log.txt'),'w');
if fid >= 0
    fprintf(fid,'MATLAB %s\nStatus: %s\n',result.MATLABRelease,result.status);
    if isfield(result,'message'), fprintf(fid,'%s\n',result.report);
    else, fprintf(fid,'Solver: %s\nType: %s\nStep: %s\nSamples: %d\nChannels: %d\n%s\n', ...
            result.solver.Solver,result.solver.SolverType,result.solver.FixedStep, ...
            result.samples,result.channels,result.UPS_source_note); end
    fclose(fid);
end
disp(result);
end

function [time,data] = unpackRaw(raw)
if isa(raw,'timeseries')
    time = raw.Time; data = squeeze(raw.Data);
elseif isa(raw,'Simulink.SimulationData.Dataset')
    if raw.numElements ~= 1, error('Phase32:DatasetWidth','Expected a single vector in the Dataset.'); end
    item = raw.getElement(1).Values; time = item.Time; data = squeeze(item.Data);
elseif isstruct(raw) && isfield(raw,'time') && isfield(raw,'signals')
    time = raw.time; data = squeeze(raw.signals.values);
else
    error('Phase32:OutputType','Unrecognized raw output type %s.',class(raw));
end
time = time(:);
if ndims(data)>2, data = reshape(data,size(data,1),[]); end
if size(data,1)~=numel(time) && size(data,2)==numel(time), data=data.'; end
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

function plotDiagnostic(t,y,resultDir)
fig = figure('Visible','off','Color','w','Position',[100 100 1100 760]);
tl=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
nexttile(tl); plot(t,y(:,29:31),'LineWidth',0.9); grid on; xlabel('Time (s)'); ylabel('UPS rectifier input current (A)'); title('Standalone UPS source currents');
nexttile(tl); plot(t,y(:,32),'LineWidth',1.0); grid on; xlabel('Time (s)'); ylabel('UPS DC-link voltage (V)'); title('UPS DC link');
nexttile(tl); plot(t,y(:,34:36),'LineWidth',0.9); grid on; xlabel('Time (s)'); ylabel('Critical-load phase voltage (V)'); title('UPS critical-load output');
nexttile(tl); vpu=sqrt(mean(y(:,59:61).^2,2))/(400/sqrt(3)); plot(t,vpu,'LineWidth',1.0); yline(0.70,'k--'); grid on; xlabel('Time (s)'); ylabel('Campus LV voltage (pu RMS)'); title('Separate campus diagnostic branch');
title(tl,'r14 standalone UPS startup isolation only');
exportgraphics(fig,fullfile(resultDir,'SeparateUPS_Startup_Diagnostic.png'),'Resolution',300);
savefig(fig,fullfile(resultDir,'SeparateUPS_Startup_Diagnostic.fig')); close(fig);
end
