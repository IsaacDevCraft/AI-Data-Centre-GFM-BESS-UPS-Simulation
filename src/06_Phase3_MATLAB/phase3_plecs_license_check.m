% Non-destructive PLECS license and native model load check.
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development');
if ~exist(outDir,'dir'), mkdir(outDir); end
reportPath = fullfile(outDir,'PLECS_License_Load_Check.txt');
fid = fopen(reportPath,'w');
cleanup = onCleanup(@() fclose(fid));
fprintf(fid,'MATLAB: %s (%s)\n',version,version('-release'));
status = NaN;
try
    status = plecs('checkout');
    fprintf(fid,'PLECS checkout result: %d\n',status);
catch ME
    fprintf(fid,'PLECS checkout error: %s\n',getReport(ME,'extended','hyperlinks','off'));
end
mdl = 'Phase2_PLECS_Switching';
try
    load_system(fullfile(root,'04_PLECS_Models',[mdl '.slx']));
    fprintf(fid,'Existing PLECS switching model load: PASS\n');
    circuitPath = [mdl '/Electrical module circuit'];
    try
        fprintf(fid,'Existing circuit mode: %s\n',string(plecs('get',circuitPath,'CircuitModel')));
    catch ME
        fprintf(fid,'Circuit property query error: %s\n',ME.message);
    end
    close_system(mdl,0);
catch ME
    fprintf(fid,'Existing PLECS switching model load: FAIL\n%s\n',getReport(ME,'extended','hyperlinks','off'));
    if bdIsLoaded(mdl), close_system(mdl,0); end
end
fprintf(fid,'Report: %s\n',reportPath);
fprintf('PLECS load check wrote %s\n',reportPath);
