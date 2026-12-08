% Genuine PLECS physical-model discretization refinement.
% Controller period, plant values, disturbance, topology, Simulink solver step,
% and output-filter settings are held fixed; only PLECS circuit SampleTime varies.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
addpath(fullfile(root,'06_Phase3_MATLAB'));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
steps = [5e-6; 2.5e-6];
tags = ["phase31_convergence_5us"; "phase31_convergence_2p5us"];
campaigns = cell(numel(steps),1);
clear phase3_run_plecs_ups
rehash
for k = 1:numel(steps)
    fprintf('\nPLECS circuit sample time %.3f us\n',steps(k)*1e6);
    campaigns{k} = phase3_run_plecs_ups(root,false,modelFolder,tags(k),1, ...
        false,20e-6,2.5e-6,"fixed_ode4",2.5e-6,steps(k),"AVG_Sag_SOC80");
end
outDir = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development');
save(fullfile(outDir,'Phase31_Convergence_Runs.mat'),'campaigns','steps','tags');
