function apply_native_module_protection(modelFolder,controllerFile)
%APPLY_NATIVE_MODULE_PROTECTION Update only the isolated discrete switching copies.
arguments
    modelFolder (1,1) string
    controllerFile (1,1) string
end
source = fileread(controllerFile);
fieldNames = ["Declarations","StartFcn","OutputFcn","UpdateFcn"];
[startIndex,endIndex,tokens] = regexp(source, ...
    '(?m)^@@(Declarations|StartFcn|OutputFcn|UpdateFcn)\r?\n','start','end','tokens');
assert(numel(tokens)==numel(fieldNames),'phase2:PlecsScriptSections', ...
    'The native controller source is missing a required C-Script section.');
section = struct;
for k = 1:numel(tokens)
    key = string(tokens{k}{1});
    assert(any(fieldNames==key),'phase2:PlecsScriptSections','Unexpected section: %s',key);
    bodyStart = endIndex(k)+1;
    if k<numel(tokens), bodyEnd=startIndex(k+1)-1; else, bodyEnd=numel(source); end
    body = string(source(bodyStart:bodyEnd));
    body = regexprep(body,'\r?\n$','');
    section.(char(key)) = char(body);
end

copies = ["switching_discrete_5us","switching_discrete_2p5us"];
modelName = "Phase2_PLECS_Switching";
pathEntries = strsplit(path,pathsep);
restoreSearchPath = any(strcmpi(pathEntries,modelFolder));
if restoreSearchPath, rmpath(modelFolder); end
pathCleanup = onCleanup(@()restoreProjectModelPath(modelFolder,restoreSearchPath));
for k = 1:numel(copies)
    modelFile = fullfile(modelFolder,copies(k),modelName+".slx");
    assert(isfile(modelFile),'phase2:PlecsModelFile','Missing isolated copy: %s',modelFile);
    if bdIsLoaded(modelName), close_system(modelName,0); end
    load_system(modelFile);
    cleanup = onCleanup(@()close_system(modelName,0));
    circuitPath = modelName+"/Electrical module circuit";
    blockPath = circuitPath+"/Module controller and protection";
    assert(strcmpi(string(plecs('get',char(circuitPath),'CircuitModel')),"DiscStateSpace"), ...
        'phase2:PlecsDiscreteMode','Expected a discrete-state PLECS copy: %s',modelFile);
    for field = fieldNames
        plecs('set',char(blockPath),char(field),section.(char(field)));
    end
    plecs('set',char(blockPath),'NumDiscStates','14');
    stateCount = str2double(plecs('get',char(blockPath),'NumDiscStates'));
    assert(stateCount==14,'phase2:PlecsStateCount','Controller state count was not applied.');
    save_system(modelName,modelFile);
    fprintf('Updated deep-undervoltage protection in %s.\n',modelFile);
    clear cleanup
end
clear pathCleanup
end

function restoreProjectModelPath(folder,wasPresent)
if wasPresent && ~any(strcmpi(strsplit(path,pathsep),folder))
    addpath(folder);
end
end
