% Full filtered UPS scenario campaign using the validated PLECS discrete-state setup.
% Each scenario is checkpointed independently by phase3_run_plecs_ups.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,true,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_discstate_ctrl20us_step2p5us_full", ...
    Inf,false,20e-6,2.5e-6,"fixed_ode4",2.5e-6);
