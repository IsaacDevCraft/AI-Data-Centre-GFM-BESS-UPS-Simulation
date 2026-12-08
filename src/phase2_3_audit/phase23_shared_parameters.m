function [p,c,meta] = phase23_shared_parameters()
%PHASE23_SHARED_PARAMETERS Single MATLAB/Simulink parameter entry point.
% This wrapper intentionally preserves the audited Phase 2.2 parameter
% function and values. Both Phase 2.3 MATLAB and Simulink build scripts call
% this entry point; the Level-2 S-function receives the resulting p/c structs
% as its model configuration, rather than maintaining a second parameter set.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'03_MATLAB'));
[p,c,meta]=phase22_parameters();
meta.phase23DatabaseId="Phase23-Shared-Parameter-DB-v0.1";
meta.phase23ParameterSource="phase22_parameters.m, preserved values";
meta.phase23SourceStatus="Inherited ratings and assumptions; no design changes";
assert(p.Sbase_MVA==60 && p.Vpcc_kV==20 && p.f_Hz==50 && ...
    p.Pbatt_MW==50 && p.PCS_MVA==60 && p.Imax_pu==1.10, ...
    'phase23:SharedParameterInvariant','Shared Phase 2.3 parameter invariant failed.');
end
