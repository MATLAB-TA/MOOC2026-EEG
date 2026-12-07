function dataset_demean_effect(outFile)
% S001 with the preprocessing of build_course_dataset (6 runs, notch, band-pass,
% 128 Hz, CAR), ICA with and without pop_rmbase. Writes only OUTFILE.
init_env;
cfg = mooc_default_config();
runs = sort([cfg.data.conditions.runs]);
EEG = mooc_import_run(1, runs(1), cfg);
for run = runs(2:end)
    EEG = pop_mergeset(EEG, mooc_import_run(1, run, cfg), 0);
end
EEG = pop_chanedit(EEG, 'lookup', cfg.paths.channelLocationFile);
EEG = pop_eegfiltnew(EEG, cfg.notch.frequencyHz - cfg.notch.halfWidthHz, cfg.notch.frequencyHz + cfg.notch.halfWidthHz, [], 1);
EEG = pop_eegfiltnew(EEG, cfg.bandpass.lowHz, cfg.bandpass.highHz);
EEG = pop_resample(EEG, cfg.resample.targetHz);
EEG = pop_reref(EEG, []);
m = mean(EEG.data, 2);
fprintf('RESULT channel means before demean: max %.4g uV, median %.4g uV (median SD %.4g uV)\n', max(abs(m)), median(abs(m)), median(std(EEG.data, 0, 2)));
D = pop_rmbase(EEG, []);
fprintf('RESULT after pop_rmbase: max |mean| %.3g uV; largest change %.4g uV\n', max(abs(mean(D.data, 2))), max(abs(D.data(:) - EEG.data(:))));
run1 = pop_runica(EEG, 'icatype', 'runica', 'extended', 1, 'rndreset', 'off', 'interrupt', 'off');
run2 = pop_runica(D, 'icatype', 'runica', 'extended', 1, 'rndreset', 'off', 'interrupt', 'off');
run1 = pop_iclabel(run1, 'default'); run2 = pop_iclabel(run2, 'default');
R = abs(pearson(run1.icawinv, run2.icawinv));
best = max(R, [], 2);
fprintf('RESULT ICs %d vs %d; best |r| of maps: min %.4f, median %.4f, >0.99: %d\n', size(R, 1), size(R, 2), min(best), median(best), nnz(best > 0.99));
fprintf('RESULT max |W1 - W2| / max |W1| = %.3g\n', max(abs(run1.icaweights(:) - run2.icaweights(:))) / max(abs(run1.icaweights(:))));
[~, b1] = max(run1.etc.ic_classification.ICLabel.classifications, [], 2);
[~, b2] = max(run2.etc.ic_classification.ICLabel.classifications, [], 2);
names = run1.etc.ic_classification.ICLabel.classes;
fprintf('RESULT ICLabel counts (without / with demean):\n');
for c = 1:numel(names)
    fprintf('RESULT   %-14s %2d / %2d\n', names{c}, nnz(b1 == c), nnz(b2 == c));
end
% Kept by the dataset rule (Brain or Other) and the reconstruction
k1 = ismember(b1, [1 7]); k2 = ismember(b2, [1 7]);
C1 = pop_subcomp(run1, find(~k1)', 0); C2 = pop_subcomp(run2, find(~k2)', 0);
for ch = {'C3', 'C4'}
    i = find(strcmp({EEG.chanlocs.labels}, ch{1}));
    fprintf('RESULT %s cleaned (brain+other kept %d vs %d): r = %.4f\n', ch{1}, nnz(k1), nnz(k2), pearson(double(C1.data(i, :))', double(C2.data(i, :))'));
end
save(outFile, 'b1', 'b2', 'R');
end

function r = pearson(x, y)
x = double(x) - mean(x, 1); y = double(y) - mean(y, 1);
r = (x' * y) ./ (sqrt(sum(x.^2, 1))' * sqrt(sum(y.^2, 1)));
end
