% Phase 3 PLECS installation and interface probe.
% This file is additive; it does not modify any baseline results or models.
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development');
if ~exist(outDir,'dir'), mkdir(outDir); end
reportPath = fullfile(outDir,'MATLAB_PLECS_Probe.txt');
fid = fopen(reportPath,'w');
cleanup = onCleanup(@() fclose(fid));
fprintf(fid,'MATLAB version: %s\n',version);
fprintf(fid,'MATLAB release: %s\n',version('-release'));
fprintf(fid,'Current folder before change: %s\n',pwd);
fprintf(fid,'Simulink license test: %d\n',license('test','Simulink'));
fprintf(fid,'PLECS library path: %s\n',which('plecslib'));
fprintf(fid,'PLECS function path: %s\n',which('plecs'));
fprintf(fid,'PLECS library file exists: %d\n',exist('plecslib','file'));
fprintf(fid,'Simulink load_system exists: %d\n',exist('load_system','file'));
fprintf(fid,'Phase 2 switched model exists: %d\n',isfile(fullfile(root,'04_PLECS_Models','Phase2_PLECS_Switching.slx')));
fprintf(fid,'Phase 3 averaged model exists: %d\n',isfile(fullfile(root,'10_Phase3_Models','Phase3_Online_UPS_Control.slx')));
fprintf('Probe wrote %s\n',reportPath);
