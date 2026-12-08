% Single normal case to verify source-directed direct PLECS signal branches.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fanout_direct_corrected');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder,"campaign_direct_corrected_diag",1);
