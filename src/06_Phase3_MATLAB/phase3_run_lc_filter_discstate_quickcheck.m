% One-case averaged LC-filter diagnostic using PLECS Discrete State-Space.
% This is the PLECS-supported fixed-step path for non-sampled electrical
% events; it is separate from the preserved Continuous State-Space campaign.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_discstate_base5us_quickcheck", ...
    1,false,25e-6,2.5e-6,"fixed_ode4",5e-6);
