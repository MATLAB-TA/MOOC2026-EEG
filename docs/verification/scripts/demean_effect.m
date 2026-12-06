function demean_effect(sp)
% Does pop_rmbase before pop_runica change the decomposition? (S001 movement)
init_env;
a = load(fullfile(sp, 'out', 'app_s001.mat'), 'filteredEEG', 'A', 'icl', 'rejectMask', 'cleanEEG');
F = a.filteredEEG;
m = mean(F.data, 2);
fprintf('channel means of the filtered data: max |mean| = %.4g uV, median |mean| = %.4g uV, median SD = %.4g uV\n', ...
    max(abs(m)), median(abs(m)), median(std(F.data, 0, 2)));
D = pop_rmbase(F, []);
fprintf('after pop_rmbase: max |mean| = %.3g uV; max per-run offset removed = %.4g uV\n', ...
    max(abs(mean(D.data, 2))), max(abs(D.data(:) - F.data(:))));
E = pop_runica(F, 'icatype', 'runica', 'extended', 1, 'rndreset', 'off', 'interrupt', 'off');
R = abs(pearson(E.icawinv, a.A));
fprintf('components: with demean %d, without %d; best |r| of maps: min %.4f median %.4f\n', ...
    size(a.A, 2), size(E.icawinv, 2), min(max(R, [], 2)), median(max(R, [], 2)));
E = pop_iclabel(E, 'default');
[~, b1] = max(a.icl.classifications, [], 2);
[~, b2] = max(E.etc.ic_classification.ICLabel.classifications, [], 2);
fprintf('brain ICs: with demean %d, without %d\n', nnz(b1 == 1), nnz(b2 == 1));
C = pop_subcomp(E, find(b2 ~= 1), 0);
i = find(strcmp({F.chanlocs.labels}, 'C3'));
fprintf('C3 cleaned signal, with vs without demean: r = %.5f\n', pearson(double(C.data(i, :))', double(a.cleanEEG.data(i, :))'));
end

function r = pearson(x, y)
% Pearson correlation between the columns of X and Y (no Statistics Toolbox needed).
x = double(x) - mean(x, 1); y = double(y) - mean(y, 1);
r = (x' * y) ./ (sqrt(sum(x.^2, 1))' * sqrt(sum(y.^2, 1)));
end
