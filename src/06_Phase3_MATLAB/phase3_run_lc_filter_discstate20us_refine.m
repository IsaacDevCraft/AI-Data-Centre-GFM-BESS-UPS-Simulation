% Solver-step refinement of the 20 us controller-rate LC-filter quick check.
% The PLECS circuit base period remains 10 us and the controller rate stays
% at 20 us; only the Simulink RK4 solver base step is reduced from 5 to 2.5 us.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step2p5us_refine", ...
    1,false,20e-6,2.5e-6,"fixed_ode4",2.5e-6);
