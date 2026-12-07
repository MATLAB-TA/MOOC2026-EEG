function compare_results(sp, figDir)
% Compare the app (S001, R03/R07/R11) with the student's script and isolate
% the causes of the differences. SP = scratchpad root, FIGDIR = output.
init_env;
cfg = mooc_default_config();
app = load(fullfile(sp, 'out', 'app_s001.mat'));
appCar = load(fullfile(sp, 'out', 'app_s001_car.mat'));       % resampling + CAR ticked
stu = loadStudent(fullfile(sp, 'student_run'));
stuFixed = loadStudent(fullfile(sp, 'student_run_fixed'));

bands = struct('name', {'mu', 'beta'}, 'label', {'μ帯 8–13 Hz', 'β帯 13–30 Hz'}, ...
    'hz', {[8 13], [13 30]});
chans = {'C3', 'C4'}; conds = {'T1', 'T2'};
tq = (-0.7:0.025:3.7)';          % common grid (the app's FFT time range)

% ---- Curves: dB, [time x 4] per band, columns T1-C3 T1-C4 T2-C3 T2-C4 ----
cur = struct();
cur.A = appCurves(app.erdMu, app.erdBeta, tq, {app.epochEEG.chanlocs.labels});                    % app as is
cur.B = studentMethod(app.cleanEEG, tq);                         % app data, student method
cur.C = curvesFromR(stu.R, tq);                                   % student as is (clock seed)
cur.Cf = curvesFromR(stuFixed.R, tq);                             % student, rndreset off
cur.D = appMethod(stu.icaEEG, cfg, tq);                           % student data, app method
cur.E_app = studentMethod(app.filteredEEG, tq);                  % no ICA, app filtering
cur.E_stu = studentMethod(stu.preIcaEEG, tq);                    % no ICA, student filtering
cur.E_car = studentMethod(appCar.filteredEEG, tq);               % no ICA, app filtering + resampling + CAR
cur.F_app = appMethod(app.filteredEEG, cfg, tq);                  % no ICA, app method
cur.G = studentMethodBase(app.cleanEEG, tq, [-1000 0]);          % student method, app baseline
cur.H = appCurves(appCar.erdMu, appCar.erdBeta, tq, {appCar.epochEEG.chanlocs.labels});              % app with resampling + CAR
cur.I = studentMethod(appCar.cleanEEG, tq);                      % app (+CAR) data, student method
save(fullfile(sp, 'out', 'curves.mat'), 'cur', 'tq');

pairs = { ...
    'A', 'C',  'アプリ（そのまま） vs 専門学生（そのまま）'; ...
    'A', 'Cf', 'アプリ vs 専門学生（ICAの乱数をアプリと同じ固定に）'; ...
    'H', 'C',  'アプリ（間引き＋平均参照あり） vs 専門学生（そのまま）'; ...
    'A', 'H',  'アプリ：間引き＋平均参照なし vs あり'; ...
    'I', 'C',  '同じ計算方法（Morlet）・どちらも平均参照：残りの前処理だけ違う'; ...
    'I', 'Cf', '同上（専門学生のICA乱数を固定）'; ...
    'C', 'Cf', '専門学生：ICAの乱数だけ違う2回'; ...
    'A', 'B',  'アプリのデータで、計算方法だけ違う（FFT vs Morlet）'; ...
    'B', 'G',  'Morletで、基準区間だけ違う（-1.5〜-0.5 s vs -1〜0 s）'; ...
    'B', 'C',  '同じ計算方法（Morlet）で、前処理（フィルタ順・リサンプリング・ICA）だけ違う'; ...
    'A', 'D',  '同じ計算方法（アプリ）で、前処理だけ違う'; ...
    'E_car', 'E_stu', 'ICAなし・Morlet・どちらも平均参照：フィルタの順番（Runごと/結合後）とリサンプリングだけ違う'; ...
    'E_app', 'E_car', 'ICAなし・Morlet・アプリのデータ：平均参照（と間引き）なし vs あり'; ...
    'A', 'F_app', 'アプリの方法で、ICAあり vs なし'};
fid = fopen(fullfile(sp, 'out', 'metrics.md'), 'w');
fprintf(fid, '| 比較 | 帯域 | r (4曲線) | RMSE dB | 0.5–2.5 s 平均の差 dB |\n|---|---|---|---|---|\n');
for p = 1:size(pairs, 1)
    for b = 1:2
        x = cur.(pairs{p, 1}).(bands(b).name); y = cur.(pairs{p, 2}).(bands(b).name);
        r = arrayfun(@(k) pearson(x(:, k), y(:, k)), 1:4);
        win = tq >= 0.5 & tq <= 2.5;
        d = mean(x(win, :)) - mean(y(win, :));
        fprintf(fid, '| %s | %s | %s | %.2f | %s |\n', pairs{p, 3}, bands(b).label, ...
            strjoin(compose('%.2f', r), ' / '), sqrt(mean((x(:) - y(:)).^2)), ...
            strjoin(compose('%+.2f', d), ' / '));
    end
end
fprintf(fid, '\n（4つの値の順：T1-C3 / T1-C4 / T2-C3 / T2-C4）\n\n');

% ---- Summary of each curve: mean dB in 0.5-2.5 s and time of the minimum --
fprintf(fid, '| 結果 | 帯域 | 0.5–2.5 s 平均 dB | 最小の時刻 s（0–4 s） |\n|---|---|---|---|\n');
for name = {'A', 'H', 'C', 'Cf', 'B', 'I', 'D'}
    for b = 1:2
        x = cur.(name{1}).(bands(b).name);
        win = tq >= 0.5 & tq <= 2.5; post = tq >= 0;
        [~, im] = min(x(post, :)); tp = tq(post);
        fprintf(fid, '| %s | %s | %s | %s |\n', name{1}, bands(b).label, ...
            strjoin(compose('%+.2f', mean(x(win, :))), ' / '), strjoin(compose('%.2f', tp(im)), ' / '));
    end
end

% ---- ICLabel: kept components and their match ----------------------------
[~, appBest] = max(app.icl.classifications, [], 2);
[~, carBest] = max(appCar.icl.classifications, [], 2);
[~, stuBest] = max(stu.P, [], 2);
[~, fixBest] = max(stuFixed.P, [], 2);
classes = app.icl.classes;
fprintf(fid, '\n| ICLabel | 成分数 | 脳 | その他 | 眼 | 筋肉 | 心臓 | 電源 | チャンネル |\n|---|---|---|---|---|---|---|---|---|\n');
order = [1 7 3 2 4 5 6];
for row = {{'アプリ（既定：平均参照なし）', appBest}, {'アプリ（平均参照あり）', carBest}, {'専門学生（時計の乱数）', stuBest}, {'専門学生（乱数固定）', fixBest}}
    counts = arrayfun(@(c) nnz(row{1}{2} == c), order);
    fprintf(fid, '| %s | %d | %s |\n', row{1}{1}, numel(row{1}{2}), strjoin(compose('%d', counts), ' | '));
end
% Map similarity: for every brain IC of the student, the best |r| among the app's ICs
for v = {{'アプリ（既定）', app}, {'アプリ（平均参照あり）', appCar}}
    matchMaps(fid, v{1}{1}, v{1}{2}, stu);
end

% ---- Cleaned signals: correlation at C3/C4 (student resampled to 128 Hz) --
s128 = pop_resample(stu.icaEEG, appCar.cleanEEG.srate);
p128 = pop_resample(stu.preIcaEEG, appCar.cleanEEG.srate);
n = min(s128.pnts, appCar.cleanEEG.pnts);
fprintf(fid, '\nアプリ（平均参照あり）と専門学生の連続波形の相関：');
for c = chans
    i = find(strcmp({appCar.cleanEEG.chanlocs.labels}, c{1}));
    fprintf(fid, '\n%s の連続波形の相関：ICA前 r=%.3f、ICA後（脳だけ） r=%.3f', c{1}, ...
        pearson(double(appCar.filteredEEG.data(i, 1:n))', double(p128.data(i, 1:n))'), ...
        pearson(double(appCar.cleanEEG.data(i, 1:n))', double(s128.data(i, 1:n))'));
end
fprintf(fid, '\nエポック数：アプリ T1=%d T2=%d、専門学生 T1=%d T2=%d\n', ...
    nnz(app.trialLabels == 'left_fist'), nnz(app.trialLabels == 'right_fist'), stu.R(1).trials, stu.R(3).trials);
fclose(fid);

% ---- Figure: both bands, C3/C4 x T1/T2 ------------------------------------
f = figure('Visible', 'off', 'Color', 'w', 'Position', [50 50 1500 820]);
tl = tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
titles = {'T1 左拳 – C3', 'T1 左拳 – C4', 'T2 右拳 – C3', 'T2 右拳 – C4'};
for b = 1:2
    for k = 1:4
        ax = nexttile(tl); hold(ax, 'on');
        plot(ax, tq, cur.A.(bands(b).name)(:, k), 'Color', [0.85 0.33 0.1], 'LineWidth', 2);
        plot(ax, tq, cur.C.(bands(b).name)(:, k), 'Color', [0 0.45 0.74], 'LineWidth', 2);
        plot(ax, tq, cur.Cf.(bands(b).name)(:, k), ':', 'Color', [0 0.45 0.74], 'LineWidth', 1.5);
        plot(ax, tq, cur.H.(bands(b).name)(:, k), '--', 'Color', [0.85 0.33 0.1], 'LineWidth', 1.2);
        plot(ax, tq, cur.B.(bands(b).name)(:, k), '--', 'Color', [0.47 0.67 0.19], 'LineWidth', 1.5);
        xline(ax, 0, 'k--'); yline(ax, 0, 'k-');
        xlim(ax, tq([1 end])); ylim(ax, [-5.5 3.5]); grid(ax, 'on');
        title(ax, sprintf('%s  %s', titles{k}, bands(b).label));
        if k == 1, ylabel(ax, '基準からの変化 (dB)'); end
        if b == 2, xlabel(ax, '合図からの時間 (s)'); end
    end
end
lg = legend(ax, {'アプリ（FFT 0.5 s、基準 -1〜0 s）', '専門学生（Morlet、基準 -1.5〜-0.5 s）', ...
    '専門学生（ICA乱数を固定）', 'アプリ（間引き＋平均参照あり）', 'アプリのデータ＋専門学生の計算方法'}, 'Orientation', 'horizontal');
lg.Layout.Tile = 'south';
title(tl, 'S001 実動作（R03・R07・R11）：C3/C4 の μ帯・β帯の時間変化');
exportgraphics(f, fullfile(figDir, 's001_erd_app_vs_student.png'), 'Resolution', 130);
close(f);
end

% ---- Helpers ---------------------------------------------------------------
function s = loadStudent(root)
num = fullfile(root, '02_Numeric_results', 'S001');
s = load(fullfile(num, 'S001_ERSP_all_results.mat'), 'R', 'P', 'keptComponents');
v = load(fullfile(num, 'S001_verify_EEG.mat'), 'preIcaEEG', 'icaEEG');
s.preIcaEEG = v.preIcaEEG; s.icaEEG = v.icaEEG;
end

function c = curvesFromR(R, tq)
% Student's own band traces (mean of the dB ERSP over the band's bins).
for b = 1:2
    m = zeros(numel(tq), 4);
    for k = 1:4
        m(:, k) = interp1(R(k).times / 1000, R(k).bandDb(b, :), tq);
    end
    c.(pick(b)) = m;
end
end

function c = appCurves(erdMu, erdBeta, tq, labels)
erdMu.chanLabels = labels; erdBeta.chanLabels = labels;
c.mu = erdDb(erdMu, tq); c.beta = erdDb(erdBeta, tq);
end

function m = erdDb(erd, tq)
% percent -> dB (10 log10 of power / baseline power), columns T1-C3 T1-C4 T2-C3 T2-C4
chanIdx = @(name) find(strcmp(erd.chanLabels, name));
m = zeros(numel(tq), 4); k = 0;
for cls = {'left_fist', 'right_fist'}
    ci = find(strcmp(erd.classes, cls{1}));
    for ch = {'C3', 'C4'}
        k = k + 1;
        m(:, k) = interp1(erd.times, 10 * log10(1 + squeeze(erd.percent(chanIdx(ch{1}), :, ci)) / 100), tq);
    end
end
end

function c = appMethod(EEG, cfg, tq)
% The app's step 4 on continuous EEG: epochs [-1 4] s, FFT 0.5 s, baseline [-1 0] s.
ep = pop_epoch(EEG, {'T1', 'T2'}, cfg.epoch.windowSec, 'epochinfo', 'yes');
isLeft = ~isnan(eeg_getepochevent(ep, 'type', 'T1', 'timewin', [0 0]));
labels = categorical(isLeft(:), [true false], {'left_fist', 'right_fist'});
ep = pop_select(ep, 'channel', {'C3', 'C4'});
bandList = {[8 13], [13 30]};
for b = 1:2
    erd = mooc_compute_erd(ep, labels, bandList{b}, cfg.epoch.baselineSec, cfg);
    erd.chanLabels = {ep.chanlocs.labels};
    c.(pick(b)) = erdDb(erd, tq);
end
end

function c = studentMethod(EEG, tq)
c = studentMethodBase(EEG, tq, [-1500 -500]);
end

function c = studentMethodBase(EEG, tq, baselineMs)
% The student's ERSP: epochs [-2 4] s, Morlet [3 0.8], 8-30 Hz, 200 times,
% band trace = mean of the dB ERSP over the band's bins (beta: 13 < f <= 30).
c.mu = zeros(numel(tq), 4); c.beta = c.mu; k = 0;
for cond = {'T1', 'T2'}
    ep = pop_epoch(EEG, cond, [-2 4], 'epochinfo', 'yes');
    for ch = {'C3', 'C4'}
        k = k + 1;
        i = find(strcmpi({ep.chanlocs.labels}, ch{1}));
        [ersp, ~, ~, times, freqs] = pop_newtimef(ep, 1, i, [ep.times(1) ep.times(end)], [3 0.8], ...
            'freqs', [8 30], 'baseline', baselineMs, 'timesout', 200, 'padratio', 1, ...
            'plotersp', 'off', 'plotitc', 'off', 'verbose', 'off');
        c.mu(:, k) = interp1(times / 1000, mean(ersp(freqs >= 8 & freqs <= 13, :), 1), tq);
        c.beta(:, k) = interp1(times / 1000, mean(ersp(freqs > 13 & freqs <= 30, :), 1), tq);
    end
end
end

function n = pick(b)
names = {'mu', 'beta'}; n = names{b};
end

function matchMaps(fid, name, a, stu)
% The student's icaEEG keeps only its brain ICs (columns = keptComponents).
[~, appBest] = max(a.icl.classifications, [], 2);
assert(isequal({a.cleanEEG.chanlocs.labels}, {stu.icaEEG.chanlocs.labels}));
R = abs(pearson(stu.icaEEG.icawinv, a.A));       % kept student ICs x all app ICs
classes = a.icl.classes;
fprintf(fid, '\n専門学生の「脳」成分ごとに、%sの成分で頭皮分布が最も似たもの\n\n| 専門学生の成分 | P(脳) | アプリの成分 | 分布の相関 abs(r) | アプリでの判定 | P(脳) |\n|---|---|---|---|---|---|\n', name);
for i = 1:numel(stu.keptComponents)
    k = stu.keptComponents(i);
    [rmax, j] = max(R(i, :));
    fprintf(fid, '| %d | %.2f | %d | %.2f | %s | %.2f |\n', k, stu.P(k, 1), j, rmax, ...
        classes{appBest(j)}, a.icl.classifications(j, 1));
end
appBrain = find(appBest == 1)';
best = max(R, [], 2);
[~, bestIdx] = max(R, [], 2);
fprintf(fid, '\n専門学生の「脳」成分 %d 個のうち、%sに分布の相関 0.9 超の成分があるもの：%d 個（そのうちアプリでも「脳」：%d 個）\n', ...
    numel(stu.keptComponents), name, nnz(best > 0.9), nnz(best > 0.9 & ismember(bestIdx, appBrain)));
fprintf(fid, '%sの「脳」成分 %d 個のうち、専門学生の「脳」成分に分布の相関 0.9 超で対応するもの：%d 個\n', ...
    name, numel(appBrain), nnz(max(R(:, appBrain), [], 1) > 0.9));
end

function r = pearson(x, y)
% Pearson correlation between the columns of X and Y (no Statistics Toolbox needed).
x = double(x) - mean(x, 1); y = double(y) - mean(y, 1);
r = (x' * y) ./ (sqrt(sum(x.^2, 1))' * sqrt(sum(y.^2, 1)));
end
