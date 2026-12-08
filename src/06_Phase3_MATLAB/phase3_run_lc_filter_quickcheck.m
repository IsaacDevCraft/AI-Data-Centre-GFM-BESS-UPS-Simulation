% One-case averaged LC-filter solver diagnostic. Use this before launching
% the full five-case matrix; checkpointing remains enabled by the runner.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_discstate_25us_quickcheck", ...
    1,false,25e-6,2.5e-6,"fixed_ode4");
