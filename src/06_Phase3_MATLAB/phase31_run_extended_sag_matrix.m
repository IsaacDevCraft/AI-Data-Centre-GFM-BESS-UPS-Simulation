% Phase 3.1 extended UPS-module sag campaign.
% Uses only the existing averaged PLECS model, with the C-Script sag law
% parameterized in memory. The native SLX is never saved or overwritten.
root=string(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'06_Phase3_MATLAB'));
tag="phase31_extended_sag_matrix_validated";
durations_ms=[15 20 24 50 100];
residuals_pu=[0.20 0.50 0.70];
modelFolder=fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
for d=durations_ms
    for r=residuals_pu
        caseID=sprintf("EXT_%03dms_%02dpct",d,round(100*r));
        fprintf('\n=== %s | residual %.2f pu ===\n',caseID,r);
        phase3_run_plecs_ups(root,false,modelFolder,tag,1,false, ...
            20e-6,2.5e-6,"fixed_ode4",2.5e-6,10e-6,caseID, ...
            d*1e-3,r);
    end
end
fprintf('\nCompleted requested 15-case module-level disturbance matrix.\n');
