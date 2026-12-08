function summary = run_phase2_campus_correction(root)
%RUN_PHASE2_CAMPUS_CORRECTION Rerun the MATLAB campus suite and native audits.
arguments
    root (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end
addpath(fullfile(root,'03_MATLAB'),fullfile(root,'05_Simulink_Models'), ...
    fullfile(root,'13_Validation_Tests'));
out = fullfile(root,'14_Results');
checkpoints = fullfile(out,'CampusCorrectionCheckpoints');
p = phase2_parameters();
fprintf(['Running the 22 Hz GFM correction, resuming unchanged case checkpoints, ', ...
    'and refining the two island/reclose GFM cases at 125/62.5 us.\n']);
campus = phase2_simulate(p,out,checkpoints);
plot_phase2_campus(campus,out);
fprintf('Rerunning the changed native Simulink campus audit; retaining the unchanged VSC bench evidence.\n');
vscFile = fullfile(out,'Phase2_Native_VSC_Results.mat');
vsc = load(vscFile,'result');
native = vsc.result;
native.campus = phase2_native_campus(fullfile(root,'05_Simulink_Models'),out,campus.traces);
summary = phase2_validation_summary(out,true);
save(fullfile(out,'Phase2_Campus_Correction_Rerun.mat'), ...
    'campus','native','summary','p','-v7.3');
end
