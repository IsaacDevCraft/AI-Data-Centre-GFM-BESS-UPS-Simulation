% Single normal case with optional controller debug channels enabled.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fanout_debug_loadsequenced');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder,"campaign_debug_loadsequence",1,true);
