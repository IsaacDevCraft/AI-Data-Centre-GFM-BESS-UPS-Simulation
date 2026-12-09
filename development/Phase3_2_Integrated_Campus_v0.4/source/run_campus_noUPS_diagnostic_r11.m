function result = run_campus_noUPS_diagnostic_r11()
%RUN_CAMPUS_NOUPS_DIAGNOSTIC_R11 Test PLECS startup without the UPS circuit.
% This is an isolation experiment only. It does not validate UPS operation or
% critical-load continuity and is not an alternative design release.

here = fileparts(mfilename('fullpath'));
versionRoot = fileparts(here);
modelName = 'Phase32_CampusCoupled_NoUPS_Normal_r11';
modelPath = fullfile(versionRoot,'models',[modelName '.slx']);
resultDir = fullfile(versionRoot,'results','integrated_campus_v0_4','r11_noUPS');
if ~isfolder(resultDir), mkdir(resultDir); end

plecsPath = which('plecslib');
licenseStatus = plecs('checkout');
result = struct('model',modelPath,'PLECSPath',plecsPath, ...
    'PLECSLicense',licenseStatus,'MATLABRelease',version('-release'), ...
    'status','NOT_RUN','message','');

try
    if ~isfile(modelPath)
        error('Phase32:MissingModel','Missing diagnostic model: %s',modelPath);
    end
    if ~bdIsLoaded(modelName), load_system(modelPath); end
    simIn = Simulink.SimulationInput(modelName);
    simIn = simIn.setModelParameter('StopTime','0.15', ...
        'ReturnWorkspaceOutputs','on');
    simOut = sim(simIn);
    raw = simOut.get('Phase32CampusCoupledRaw');
    if isempty(raw)
        error('Phase32:MissingOutput','PLECS model returned no raw output.');
    end
    [time,data] = unpackRaw(raw);
    names = channelNames();
    if size(data,2) ~= numel(names)
        error('Phase32:ChannelCount','Expected %d channels, received %d.', ...
            numel(names),size(data,2));
    end
    if any(~isfinite(time(:))) || any(~isfinite(data(:)))
        error('Phase32:Nonfinite','Diagnostic trace contains nonfinite values.');
    end
    samples = numel(time);
    channels = size(data,2);
    writetable(array2table([time(:),data], ...
        'VariableNames',[{'Time_s'},names]), ...
        fullfile(resultDir,'Trace_NoUPS_Normal.csv'));
    save(fullfile(resultDir,'Raw_NoUPS_Normal.mat'), ...
        'time','data','names','-v7.3');
    plotDiagnostic(time,data,resultDir);
    result.status = 'PASS_START_AND_SIM';
    result.samples = samples;
    result.channels = channels;
catch ME
    result.status = 'FAIL_START_OR_SIM';
    result.message = ME.message;
    result.report = getReport(ME,'extended','hyperlinks','off');
end

save(fullfile(resultDir,'Checkpoint.mat'),'result','-v7.3');
fid = fopen(fullfile(resultDir,'Execution_Log.txt'),'w');
if fid >= 0
    fprintf(fid,'MATLAB %s\nPLECS path: %s\nPLECS checkout: %d\nStatus: %s\n', ...
        result.MATLABRelease,result.PLECSPath,result.PLECSLicense,result.status);
    if isfield(result,'report'), fprintf(fid,'%s\n',result.report);
    else, fprintf(fid,'Samples: %g\nChannels: %g\n',result.samples,result.channels); end
    fclose(fid);
end
disp(result);
end

function [time,data] = unpackRaw(raw)
if isa(raw,'timeseries')
    time = raw.Time;
    data = squeeze(raw.Data);
elseif isa(raw,'Simulink.SimulationData.Dataset')
    if raw.numElements ~= 1
        error('Phase32:DatasetWidth','Expected a single vector in the Dataset.');
    end
    element = raw.getElement(1).Values;
    time = element.Time;
    data = squeeze(element.Data);
elseif isstruct(raw) && isfield(raw,'time') && isfield(raw,'signals')
    time = raw.time;
    data = squeeze(raw.signals.values);
else
    error('Phase32:OutputType','Unrecognized raw output class %s.',class(raw));
end
time = time(:);
if ndims(data) > 2, data = reshape(data,size(data,1),[]); end
if size(data,1) ~= numel(time) && size(data,2) == numel(time), data = data.'; end
end

function names = channelNames()
bess = {'BESS_Ia_A','BESS_Ib_A','BESS_Ic_A','BESS_Vdc_V','BESS_Ibattery_A', ...
    'BESS_PCC_Va_V','BESS_PCC_Vb_V','BESS_PCC_Vc_V','BESS_SOC','BESS_Trip', ...
    'BESS_Pcommand_W','BESS_PoleVa_V','BESS_PoleVb_V','BESS_PoleVc_V', ...
    'Utility_Source_Va_V','Utility_Source_Vb_V','Utility_Source_Vc_V', ...
    'BESS_Breaker_Command','BESS_Gate_AH','BESS_Gate_AL','BESS_Gate_BH', ...
    'BESS_Gate_BL','BESS_Gate_CH','BESS_Gate_CL','BESS_AvgVa_V', ...
    'BESS_AvgVb_V','BESS_AvgVc_V','BESS_AvgIdc_A'};
campus = {'Campus_LV_Va_V','Campus_LV_Vb_V','Campus_LV_Vc_V', ...
    'Campus_ServiceTransformer_Ia_A','Campus_ServiceTransformer_Ib_A', ...
    'Campus_ServiceTransformer_Ic_A','Utility_Thevenin_Ia_A', ...
    'Utility_Thevenin_Ib_A','Utility_Thevenin_Ic_A'};
names = [bess,campus];
end

function plotDiagnostic(t,y,resultDir)
vLVpu = sqrt(mean(y(:,29:31).^2,2))/(400/sqrt(3));
fig = figure('Visible','off','Color','w','Position',[100 100 1100 700]);
tl = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
nexttile(tl); plot(t,y(:,1:3),'LineWidth',1.0); grid on;
xlabel('Time (s)'); ylabel('BESS phase current (A)'); title('BESS converter currents');
legend('Phase A','Phase B','Phase C','Location','best');
nexttile(tl); plot(t,vLVpu,'LineWidth',1.3); yline(0.70,'k--'); grid on;
xlabel('Time (s)'); ylabel('Campus LV voltage (pu RMS)'); title('No-UPS campus LV bus');
nexttile(tl); plot(t,y(:,4),'LineWidth',1.2); grid on;
xlabel('Time (s)'); ylabel('BESS DC-link voltage (V)'); title('BESS DC link');
nexttile(tl); plot(t,y(:,9),'LineWidth',1.2); grid on;
xlabel('Time (s)'); ylabel('BESS SOC (pu)'); title('BESS state of charge');
title(tl,'r11 no-UPS startup isolation diagnostic');
exportgraphics(fig,fullfile(resultDir,'NoUPS_Normal_Diagnostic.png'),'Resolution',300);
savefig(fig,fullfile(resultDir,'NoUPS_Normal_Diagnostic.fig'));
close(fig);
end
