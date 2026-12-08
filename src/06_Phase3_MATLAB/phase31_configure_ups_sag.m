function phase31_configure_ups_sag(cscript,duration_s,residual_pu)
%PHASE31_CONFIGURE_UPS_SAG Patch only the loaded C-Script sag law in memory.
% Uses the exact embedded model implementation and leaves the SLX unchanged.
arguments
    cscript (1,1) string
    duration_s (1,1) double {mustBePositive,mustBeLessThanOrEqual(duration_s,0.100)}
    residual_pu (1,1) double {mustBeGreaterThanOrEqual(residual_pu,0),mustBeLessThanOrEqual(residual_pu,1)}
end
block=plecs('get',char(cscript));
decl=char(block.Declarations);
startAt=strfind(decl,'static double source_pu(');
assert(numel(startAt)==1,'phase31:EmbeddedSagSource','Expected one embedded source_pu function.');
closeRel=strfind(decl(startAt:end),sprintf('\n}'));
assert(~isempty(closeRel),'phase31:EmbeddedSagSource','Could not locate end of embedded source_pu function.');
endAt=startAt+closeRel(1);
replacement=sprintf(['static double source_pu(double t, double faultMode)\n' ...
    '{\n    return (faultMode > 0.5 && t >= 0.040 && t < (0.040 + %.17g)) ? %.17g : 1.0;\n}'], ...
    duration_s,residual_pu);
decl=[decl(1:startAt-1),replacement,decl(endAt+2:end)];
plecs('set',char(cscript),'Declarations',decl);
verify=plecs('get',char(cscript));
assert(contains(verify.Declarations,sprintf('0.040 + %.17g',duration_s)) && ...
    contains(verify.Declarations,sprintf('? %.17g : 1.0',residual_pu)), ...
    'phase31:EmbeddedSagReadback','Updated sag constants did not read back from PLECS.');
end
