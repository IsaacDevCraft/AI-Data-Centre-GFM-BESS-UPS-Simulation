root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'06_Phase3_MATLAB'));
modelFolder = fullfile(root,'10_Phase3_Models','PLECS_UPS','float_neutral_lc22uF_rd0p5_currentlimit125pu');
mdl='Phase3_PLECS_Online_UPS_Averaged';
load_system(fullfile(modelFolder,[mdl '.slx']));
fprintf('MODEL %s\n',mdl);
blks=find_system(mdl,'LookUnderMasks','all','FollowLinks','on','Type','Block');
for k=1:numel(blks)
  try
    bt=get_param(blks{k},'BlockType');
    if contains(lower(blks{k}),'plecs') || contains(lower(bt),'s-function')
      fprintf('BLOCK %s TYPE=%s\n',blks{k},bt);
      p=get_param(blks{k},'ObjectParameters'); disp(fieldnames(p));
      try, fprintf('MaskType=%s\n',get_param(blks{k},'MaskType'));end
      try, fprintf('MaskNames=%s\n',strjoin(get_param(blks{k},'MaskNames'),','));end
      try, fprintf('MaskValues=%s\n',strjoin(get_param(blks{k},'MaskValues'),','));end
      try, fprintf('SampleTime=%s\n',get_param(blks{k},'SampleTime'));end
      try, fprintf('FunctionName=%s\n',get_param(blks{k},'FunctionName'));end
    end
  catch ME, fprintf('ERR %s\n',ME.message); end
end
close_system(mdl,0);

