function summary = phase2_validation_summary(out,runPlecs)
%PHASE2_VALIDATION_SUMMARY Cross-check and collate executed validation tables.
group = ["Independent analytical design";"MATLAB campus physical and performance checks"; ...
    "MATLAB campus time-step convergence";"Native Simulink averaged VSC"; ...
    "Native Simulink campus signal and balance audit"];
files = ["Design_Checks.csv";"Phase2_Averaged_Checks.csv"; ...
    "Phase2_Averaged_Convergence.csv";"Phase2_Native_VSC_Checks.csv"; ...
    "Phase2_Native_Campus_Checks.csv"];
if runPlecs
    group(end+1:end+2) = ["Native PLECS averaged converter module"; ...
        "Native PLECS switching transient and protection"];
    files(end+1:end+2) = ["PLECS_Module_Averaged_Checks.csv"; ...
        "PLECS_Module_Switching_Checks.csv"];
end
executed = zeros(numel(group),1);
passed = zeros(numel(group),1);
failedRows = cell(numel(group),1);
for k = 1:numel(group)
    % Force the comma delimiter and header row. MATLAB's automatic delimiter
    % detection can return Var1...VarN for these short, mixed-text CSV checks.
    t = readtable(fullfile(out,files(k)),'TextType','string', ...
        'Delimiter',',','ReadVariableNames',true);
    assert(height(t)>0 && all(ismember(t.Passed,[0,1])), ...
        'phase2:ValidationRows','Missing or invalid validation data for %s.',files(k));
    executed(k) = height(t);
    passed(k) = nnz(t.Passed);
    failedRows{k} = describeFailures(t(t.Passed==0,:),group(k),files(k));
end
summary = table(group,executed,passed,executed-passed,files, ...
    'VariableNames',{'Evidence','Executed','Passed','Failed','Source_CSV'});
if runPlecs
    summaryFile = 'Phase2_Validation_Summary.csv';
    failureFile = 'Phase2_Failed_Checks.csv';
else
    summaryFile = 'Phase2_Validation_Summary_Without_PLECS.csv';
    failureFile = 'Phase2_Failed_Checks_Without_PLECS.csv';
end
writetable(summary,fullfile(out,summaryFile));
writetable(vertcat(failedRows{:}),fullfile(out,failureFile));
disp(summary);
end

function rows = describeFailures(t,group,file)
names = string(t.Properties.VariableNames);
label = strings(height(t),1);
for key = intersect(["Case","Scenario","Controller","Load_Set"],names,'stable')
    label = strip(label+" "+string(t.(key)));
end
if ismember("Check",names)
    check = string(t.Check);
else
    check = string(t.Metric);
end
if ismember("Value",names)
    measured = t.Value;
elseif ismember("Difference",names)
    measured = t.Difference;
else
    measured = t.Residual;
end
if ismember("Limit",names)
    threshold = t.Limit;
else
    threshold = t.Ceiling;
end
rows = table(repmat(group,height(t),1),label,check,measured,threshold, ...
    repmat(file,height(t),1),'VariableNames',{'Evidence','Case','Check','Value','Limit','Source_CSV'});
end
