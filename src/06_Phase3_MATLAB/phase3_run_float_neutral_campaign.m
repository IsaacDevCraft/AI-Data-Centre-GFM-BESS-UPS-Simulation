% Five-case PLECS campaign using the floating-neutral inverter topology and
% the separate 1.25 pu software current limiter. All prior runs are retained.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','float_neutral_current_limit_125pu');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,true,modelFolder,"campaign_float_neutral_current_limit_125pu");
