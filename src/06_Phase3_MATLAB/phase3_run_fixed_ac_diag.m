% Run a single normal operating point with fixed 50 Hz utility sources.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fixed_ac_grid_diagnostic');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder,"campaign_fixedacdiag",1);
