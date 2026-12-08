function organize_phase2_plecs(modelFolder)
%ORGANIZE_PHASE2_PLECS Attach named live Simulink scopes to both native benches.
arguments
    modelFolder (1,1) string
end
models = ["Phase2_PLECS_Averaged","Phase2_PLECS_Switching","Phase2_PLECS_PWM_Equivalent"];
models = models(isfile(fullfile(modelFolder,models+".slx")));
scopeNames = ["Converter phase currents (A)","DC link voltage (V)", ...
    "Battery current (A)","PCC phase voltages (V)","Battery SOC", ...
    "Protection trip latch","Active command (W)","Bridge pole voltages (V)", ...
    "Utility phase voltages (V)","Breaker close command","PWM gate commands", ...
    "Ideal bridge voltage commands (V)","Ideal bridge DC current (A)"];
for k=1:numel(models)
    mdl = models(k);
    load_system(fullfile(modelFolder,mdl+".slx"));
    cleaner = onCleanup(@()close_system(mdl,0));
    if isempty(find_system(mdl,'LookUnderMasks','none','SearchDepth',1, ...
            'Name','Electrical module circuit'))
        set_param(mdl+"/Eq19 Fault Network",'Name','Electrical module circuit', ...
            'Position',[80,110,300,205]);
        old = mdl+"/PCC voltage scope";
        blockPorts = get_param(old,'PortHandles');
        delete_line(get_param(blockPorts.Inport,'Line'));
        delete_block(old);
        set_param(mdl+"/Log PCC voltage",'Name','Log native electrical waveforms', ...
            'VariableName','Phase2NativeRaw','Position',[365,232,550,267]);
        add_block('simulink/Signal Routing/Demux',mdl+"/Electrical channel groups", ...
            'Position',[348,330,362,758],'Outputs','[3 1 1 3 1 1 1 3 3 1 6 3 1]');
        add_line(mdl,'Electrical module circuit/1','Electrical channel groups/1', ...
            'autorouting','on');
        for s=1:numel(scopeNames)
            y = 320+34*(s-1);
            add_block('simulink/Sinks/Scope',mdl+"/"+scopeNames(s), ...
                'Position',[560,y,620,y+25]);
            add_line(mdl,"Electrical channel groups/"+s,scopeNames(s)+"/1",'autorouting','on');
        end
    end
    set_param(mdl,'StopTime','0.38','Solver','ode45','RelTol','1e-6','AbsTol','1e-7', ...
        'MaxStep','2.5e-5','ReturnWorkspaceOutputs','on');
    if ~endsWith(mdl,"Averaged")
        set_param(mdl,'MaxStep','1.25e-6');
    end
    save_system(mdl);
    fprintf('%s saved with %d named live Scope blocks.\n',mdl,numel(scopeNames));
    clear cleaner
end
end
