% One normal-operation case to isolate corrected signal routing from controlled-grid source behavior.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','fanout_corrected_fixedac');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder,"campaign_fanout_fixedacdiag",1);
