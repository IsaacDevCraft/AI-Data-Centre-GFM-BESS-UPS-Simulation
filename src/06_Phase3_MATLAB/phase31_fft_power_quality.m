% PHASE31_FFT_POWER_QUALITY
% Recalculate phase-voltage distortion from the saved switching-level trace.
% One exact 50 Hz cycle after the 15 ms sag and the 80 ms load step is used. This is a project
% waveform comparison, not an IEC-compliant instrument test.

here = fileparts(mfilename('fullpath'));
root = fileparts(here);
traceFile = fullfile(root,'08_Phase3_Results','Phase3_PLECS_UPS_Development', ...
    'phase31_regression_base_rerun','SW_Sag_SOC80_trace.csv');
outDir = fullfile(root,'17_Phase3_1_Validation');
assert(isfile(traceFile),'phase31:MissingSwitchTrace','Missing switching trace: %s',traceFile);
T = readtable(traceFile);
t = T.Time_s;
dt = median(diff(t));
fs = 1/dt;
f0 = 50;
window_s = [0.100 0.120]; % one-cycle steady window after the 80 ms load step
use = t >= window_s(1) & t < window_s(2);
tw = t(use);
assert(numel(tw) >= 100,'phase31:FFTWindow','Insufficient samples in selected FFT window.');
N = numel(tw);
assert(abs((tw(end)-tw(1)+dt)-1/f0) < 10*eps(1/f0), ...
    'phase31:FFTWindowLength','Selected window is not one nominal cycle.');
assert(max(abs(diff(tw)-dt)) < 1e-8*dt,'phase31:NonuniformSamples', ...
    'FFT window must have uniform samples.');

phaseNames = {'LoadVA_V','LoadVB_V','LoadVC_V'};
phaseRms = nan(3,1); fundamentalRms = nan(3,1);
thd2to50_pct = nan(3,1); residualAllBins_pct = nan(3,1);
harmonic = (2:50)';
spectra = nan(numel(harmonic),3);
for p = 1:3
    x = T{use,phaseNames{p}};
    x = x - mean(x); % remove DC offset before distortion calculation
    X = fft(x);
    amp = 2*abs(X(1:floor(N/2)+1))/N;
    amp(1) = abs(X(1))/N;
    if rem(N,2)==0, amp(end)=abs(X(N/2+1))/N; end
    kFund = round(f0*N/fs); % zero-based DFT bin
    assert(abs(kFund*fs/N-f0) < 1e-9, ...
        'phase31:NoncoherentFundamental','50 Hz is not coherent with selected record.');
    fundamentalRms(p) = amp(kFund+1)/sqrt(2);
    phaseRms(p) = rms(x);
    usable = harmonic(harmonic < floor(fs/(2*f0)));
    hAmp = 2*abs(X(usable*kFund+1))/N;
    spectra(1:numel(usable),p) = hAmp/sqrt(2);
    thd2to50_pct(p) = 100*sqrt(sum(hAmp.^2)/2)/fundamentalRms(p);
    residualAllBins_pct(p) = 100*sqrt(max(phaseRms(p)^2-fundamentalRms(p)^2,0))/fundamentalRms(p);
end

result = table(string(phaseNames(:)),repmat(fs,3,1),repmat(dt,3,1), ...
    repmat(window_s(1),3,1),repmat(window_s(2),3,1),repmat(N,3,1), ...
    repmat(f0,3,1),fundamentalRms,phaseRms,thd2to50_pct,residualAllBins_pct, ...
    'VariableNames',{'PhaseChannel','SamplingFrequency_Hz','SampleInterval_s', ...
    'WindowStart_s','WindowEnd_s','SampleCount','Fundamental_Hz', ...
    'FundamentalRMS_V','TotalRMS_V','HarmonicTHD_2to50_pct', ...
    'BroadbandResidualRMS_pct'});
writetable(result,fullfile(outDir,'Phase31_FFT_THD_Results.csv'));
save(fullfile(outDir,'Phase31_FFT_PowerQuality.mat'),'result','fs','dt','f0','window_s','N','harmonic','spectra');

fig = figure('Color','w','Position',[80 80 1200 700]);
tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
nexttile;
plot((tw-window_s(1))*1e3,T{use,phaseNames},'LineWidth',0.8);
grid on; xlabel('Time within analysis window (ms)'); ylabel('Phase voltage (V)');
title(sprintf('Switching-model phase voltages, steady 50 Hz window after sag/load step (%d samples)',N));
legend({'Phase A','Phase B','Phase C'},'Location','best');
nexttile;
freq=(0:floor(N/2))'*fs/N;
for p=1:3
    x=T{use,phaseNames{p}}-mean(T{use,phaseNames{p}});
    X=fft(x); amp=2*abs(X(1:floor(N/2)+1))/N;
    semilogy(freq, max(amp,eps), 'LineWidth',1.0); hold on;
end
xlim([0 5000]); grid on; xlabel('Frequency (Hz)'); ylabel('Single-sided amplitude (V peak)');
title(sprintf('FFT spectrum; harmonic THD (2nd–50th) A/B/C = %.3f / %.3f / %.3f%%',thd2to50_pct));
legend({'Phase A','Phase B','Phase C'},'Location','best');
exportgraphics(fig,fullfile(outDir,'Phase31_FFT_PowerQuality.png'),'Resolution',300);
exportgraphics(fig,fullfile(outDir,'Phase31_FFT_PowerQuality.pdf'),'ContentType','vector');
fprintf('FFT window %.6f–%.6f s, N=%d, Fs=%.3f kHz, df=%.3f Hz\n', ...
    window_s(1),window_s(2),N,fs/1e3,fs/N);
disp(result);
