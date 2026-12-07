function run_app_s001(outDir, withCar)
if nargin < 2, withCar = false; end
% Run the app headlessly on S001 actual movement (R03 R07 R11), brain-only.
root = '/Users/taku/workspace/MATLABmooc_eeglab-wt/ica-demean-verify';
cd(root); init_env;
stubs = localHeadlessStubs();          % uiprogressdlg / uialert need a visible window
cleanupStubs = onCleanup(@() rmpath(stubs));
app = mooc_app('Visible', 'off');
s = app.state;
app.steps.data.loadData(1, 2);                       % 2 = movement (R03 R07 R11)
assert(isequal(s.runs, [3 7 11]));
app.steps.filter.applyFilters(struct('notch', true, 'notchHz', 60, 'lowHz', 0.5, 'highHz', 45, 'resample', withCar, 'reref', withCar));
app.steps.ica.runDemean();
t = tic; app.steps.ica.runIca(); fprintf('ICA %.1f s\n', toc(t));
app.steps.ica.runIclabel();
dd = findall(app.figure, 'Type', 'uidropdown');
dd = dd(arrayfun(@(d) iscell(d.ItemsData) && any(strcmp(d.ItemsData, 'not_brain')), dd));
dd.Value = 'not_brain';                              % 脳以外を除去 = Brain only
app.steps.ica.runSelection();
app.steps.ica.runRebuild();
app.steps.erd.cutEpochs();
app.steps.erd.computeErd();                          % default band (mu) through the UI
erdMu = s.erd;
erdBeta = mooc_compute_erd(s.epochEEG, s.trialLabels, [13 30], s.cfg.epoch.baselineSec, s.cfg);
hist = s.history.entries;
icl = s.icaEEG.etc.ic_classification.ICLabel;
A = s.icaEEG.icawinv; rejectMask = s.rejectMask;
cleanEEG = s.cleanEEG; filteredEEG = s.filteredEEG; epochEEG = s.epochEEG; trialLabels = s.trialLabels;
demeanCheck = max(abs(mean(s.icaDecomposedEEG.data, 2)));
save(fullfile(outDir, sprintf('app_s001%s.mat', repmat('_car', 1, withCar))), 'erdMu', 'erdBeta', 'hist', 'icl', 'A', 'rejectMask', ...
    'cleanEEG', 'filteredEEG', 'epochEEG', 'trialLabels', 'demeanCheck', '-v7.3');
for k = 1:numel(hist)
    fprintf('[%s] %s | %s | %s\n', hist(k).stage, hist(k).label, strjoin(hist(k).code, ' / '), hist(k).detail);
end
fprintf('kept=%d removed=%d demeaned max|mean|=%.3g\n', nnz(~rejectMask), nnz(rejectMask), demeanCheck);
delete(app.figure);
end

function folder = localHeadlessStubs()
% Stand-ins for the dialogs, used only while this script runs: the real
% uiprogressdlg needs a visible figure, and uialert should stop the run.
folder = fullfile(tempdir, 'mooc_verify_stubs');
if ~isfolder(folder), mkdir(folder); end
files = { ...
    'uiprogressdlg.m', sprintf('function d = uiprogressdlg(~, varargin)\nd = ProgressStub();\nend\n'); ...
    'uialert.m', sprintf('function uialert(~, message, title, varargin)\nerror(''verify:uialert'', ''%%s: %%s'', title, message);\nend\n'); ...
    'ProgressStub.m', sprintf('classdef ProgressStub < handle\n    properties\n        Message = ''''\n        Value = 0\n    end\nend\n')};
for k = 1:size(files, 1)
    fid = fopen(fullfile(folder, files{k, 1}), 'w');
    fprintf(fid, '%s', files{k, 2});
    fclose(fid);
end
addpath(folder);
end
