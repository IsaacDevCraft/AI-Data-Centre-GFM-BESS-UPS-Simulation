% One-case averaged LC-filter diagnostic using PLECS Discrete State-Space.
% The PLECS circuit base period is 10 us, so the controller period is set to
% 20 us and the RK4 solver base step to 5 us. The 25 us campaign remains intact.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step5us_quickcheck", ...
    1,false,20e-6,2.5e-6,"fixed_ode4",5e-6);
