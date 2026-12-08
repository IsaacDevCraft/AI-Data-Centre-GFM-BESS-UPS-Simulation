% Full five-case PLECS campaign using corrected signal routing, power feedback and load sequencing.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fanout_candidate_10ms');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,true,modelFolder,"campaign_verified_direct_10ms");
