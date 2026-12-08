function [simOut, manifestPath] = phase32_smoke_test(modelFile, resultsDir)
%PHASE32_SMOKE_TEST Run the short Phase 3.2 PLECS Blockset smoke test.
% Wiring/solver check only; it is not a campus-network validation.
% Restores the model StopTime and never saves model modifications.

if nargin < 1 || isempty(modelFile)
    here = fileparts(mfilename('fullpath'));
    modelFile = fullfile(fileparts(here), 'models', ...
        'Phase32_Campus_PLECS_Prototype.slx');
end
if nargin < 2 || isempty(resultsDir)
    here = fileparts(mfilename('fullpath'));
    resultsDir = fullfile(fileparts(here), 'results');
end
if ~isfile(modelFile)
    error('Phase32:MissingModel', 'Model not found: %s', modelFile);
end
if ~isfolder(resultsDir)
    mkdir(resultsDir);
end

[~, modelName] = fileparts(modelFile);
wasLoaded = bdIsLoaded(modelName);
if ~wasLoaded
    load_system(modelFile);
end
originalStopTime = get_param(modelName, 'StopTime');
cleanupObj = onCleanup(@() restoreModel(modelName, originalStopTime, wasLoaded)); %#ok<NASGU>

set_param(modelName, 'StopTime', '0.06');
started = datetime('now', 'TimeZone', 'UTC');
simOut = sim(modelName, 'ReturnWorkspaceOutputs', 'on');
finished = datetime('now', 'TimeZone', 'UTC');

info = simOut.SimulationMetadata.ExecutionInfo;
t = simOut.tout;
if isempty(t)
    finalTime = NaN;
    minStep = NaN;
    maxStep = NaN;
    nearZeroStepCount = NaN;
    nonpositiveStepCount = NaN;
else
    finalTime = t(end);
    dt = diff(t);
    if isempty(dt)
        minStep = NaN;
        maxStep = NaN;
        nearZeroStepCount = 0;
        nonpositiveStepCount = 0;
    else
        minStep = min(dt);
        maxStep = max(dt);
        nearZeroStepCount = sum(dt < 1e-12);
        nonpositiveStepCount = sum(dt <= 0);
    end
end
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
matPath = fullfile(resultsDir, ['phase32_smoke_test_' stamp '.mat']);
manifestPath = fullfile(resultsDir, ['phase32_smoke_test_' stamp '.txt']);
manifest = struct();
manifest.model = fullfile('models', 'Phase32_Campus_PLECS_Prototype.slx');
manifest.requestedStopTime_s = 0.06;
manifest.stopEvent = info.StopEvent;
manifest.stopEventDescription = info.StopEventDescription;
manifest.finalTime_s = finalTime;
manifest.timeSampleCount = numel(t);
manifest.minimumTimeStep_s = minStep;
manifest.maximumTimeStep_s = maxStep;
manifest.nearZeroTimeStepCount_lt_1e_12_s = nearZeroStepCount;
manifest.nonpositiveTimeStepCount = nonpositiveStepCount;
manifest.errorDiagnosticCount = numel(info.ErrorDiagnostic);
manifest.warningDiagnosticCount = numel(info.WarningDiagnostics);
manifest.loggedOutputNames = simOut.who;
manifest.startedUTC = char(started);
manifest.finishedUTC = char(finished);
manifest.matlabRelease = version('-release');
manifest.note = ['Wrapper execution checkpoint only. The current model logs ' ...
    'tout only and has no logged PLECS electrical channels; inspect the native ' ...
    'PLECS Scope for the qualitative current waveform.'];
tout = t; %#ok<NASGU>
manifest.checkpointFile = ['results/' getFileName(matPath)];
save(matPath, 'tout', 'manifest');

fid = fopen(manifestPath, 'wt');
if fid < 0
    error('Phase32:ManifestWriteFailed', 'Could not write %s', manifestPath);
end
fileCleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid, 'Phase 3.2 PLECS Blockset smoke-test run\n');
fprintf(fid, 'Model: %s\n', manifest.model);
fprintf(fid, 'Stop event: %s (%s)\n', manifest.stopEvent, manifest.stopEventDescription);
fprintf(fid, 'Requested stop time: %.9g s\n', manifest.requestedStopTime_s);
fprintf(fid, 'Reached final time: %.12g s\n', manifest.finalTime_s);
fprintf(fid, 'Time samples: %d\n', manifest.timeSampleCount);
fprintf(fid, 'Time-step range: %.12g to %.12g s\n', manifest.minimumTimeStep_s, manifest.maximumTimeStep_s);
fprintf(fid, 'Intervals below 1e-12 s: %d\n', manifest.nearZeroTimeStepCount_lt_1e_12_s);
fprintf(fid, 'Nonpositive intervals: %d\n', manifest.nonpositiveTimeStepCount);
fprintf(fid, 'Error diagnostics: %d\n', manifest.errorDiagnosticCount);
fprintf(fid, 'Warning diagnostics: %d\n', manifest.warningDiagnosticCount);
fprintf(fid, 'Logged output names: %s\n', strjoin(manifest.loggedOutputNames, ', '));
fprintf(fid, 'Started UTC: %s\n', manifest.startedUTC);
fprintf(fid, 'Finished UTC: %s\n', manifest.finishedUTC);
fprintf(fid, 'MATLAB release: %s\n', manifest.matlabRelease);
fprintf(fid, 'MAT checkpoint: %s\n', manifest.checkpointFile);
fprintf(fid, '%s\n', manifest.note);
fprintf('Phase 3.2 smoke test reached %s at %.6g s (%d errors, %d warnings).\n', ...
    manifest.stopEvent, manifest.finalTime_s, manifest.errorDiagnosticCount, ...
    manifest.warningDiagnosticCount);
fprintf('MAT: %s\nManifest: %s\n', manifest.checkpointFile, ...
    ['results/' getFileName(manifestPath)]);
end

function restoreModel(modelName, originalStopTime, wasLoaded)
if bdIsLoaded(modelName)
    set_param(modelName, 'StopTime', originalStopTime);
    if ~wasLoaded
        close_system(modelName, 0);
    end
end
end

function name = getFileName(path)
[~, base, ext] = fileparts(path);
name = [base ext];
end
