% Run an additive diagnostic campaign using measured utility phase feedback.
thisFile = string(mfilename('fullpath'));
root = string(fileparts(fileparts(thisFile)));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','utility_command_diagnostic');
clear phase3_run_plecs_ups
rehash
phase3_run_plecs_ups(root,false,modelFolder,"campaign_utilitycommanddiag");
