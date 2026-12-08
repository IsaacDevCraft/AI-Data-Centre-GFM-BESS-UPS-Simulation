% Five-case PLECS campaign using the separate 1.25 pu virtual-impedance
% current-limiter candidate. Prior campaign data remain unchanged.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fanout_current_limit_125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,true,modelFolder,"campaign_current_limit_125pu");
