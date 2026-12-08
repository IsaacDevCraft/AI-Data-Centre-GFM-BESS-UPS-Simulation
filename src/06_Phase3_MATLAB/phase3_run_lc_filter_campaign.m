% Five-case PLECS campaign using a floating-neutral, series-damped LC output
% filter candidate. The existing L-only and previous campaign files remain.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS', ...
    'float_neutral_lc22uF_rd0p5_currentlimit125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,true,modelFolder, ...
    "campaign_float_neutral_lc22uF_rd0p5_currentlimit125pu", ...
    Inf,false,25e-6,2.5e-6,"fixed_ode4");
