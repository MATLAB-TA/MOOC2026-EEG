%[text] # 機械学習（発展）：1人分の脳波だけで、左右の拳を当てる
%[text] `machine_learning.m` では、たくさんの人の脳波で学習し、**初めて会う人**の左右を当てました。ここでは反対に、**1人分の脳波だけ**で学習し、**同じ人の別の試行**を当てます。実際の BCI（脳波で機械を動かすしくみ）でも、使う人ごとに少し練習してもらい、その人専用のモデルを作ることがよくあります。
%[text] 1人あたりの試行は45回（左の拳 約22回、右の拳 約23回）しかありません。こんなに少ないデータでも学習できるのか、そして**どんな人だと当てやすいのか**を調べます。
%[text] - **予想**：アプリのステップ4で見た ERD（合図の後に μ波・β波が弱くなること）が、左の拳と右の拳で**きれいに分かれている人ほど、よく当たる**のではないか
%[text] - 左右の2択なので、でたらめに答えても約50%は当たります。試行が少ないと、偶然で60%くらいになることもよくあります。**偶然では説明しにくいほど高いか**も確かめます \
%[text] ## 実行のしかた
%[text] 各セクションの「**このセクションを実行**」ボタンを、**上から順に**押してください。
%[text] - セクション2〜5：選んだ人のうち**最初の1人**を詳しく調べる（EEGNet の学習に1〜3分）
%[text] - セクション6〜7：選んだ人**全員**で順に調べ、ERD と正解率の関係を見る（全員で数分） \
%[text] 変えるのは**セクション1の設定だけ**です。ほかのセクションのプログラムは、読むだけで大丈夫です。
%[text] ```
%[text] == 必要なもの ==
%[text] setup.m のセクション1〜5（EEGLAB と、機械学習用のデータ）、Deep Learning Toolbox、Signal Processing Toolbox
%[text] 先に machine_learning.m をやっておくと、EEGNet の説明が分かりやすくなります
%[text] ```
%%
%[text] ## 0. 準備
%[text] 演習のプログラムと EEGLAB を使えるようにし、Deep Learning Toolbox が入っているかを確かめます。
  %[control:button:9c01]{"position":[1,2]}

% 「現在のフォルダー」が演習フォルダかを確かめる（演習フォルダには launch_app.m がある）
projectRoot = pwd;
if ~isfile(fullfile(projectRoot, 'launch_app.m'))
    error('このファイル（machine_learning_individual.m）があるフォルダを「現在のフォルダー」にしてから実行してください。');
end

% src フォルダを MATLAB が見つけられるようにし、EEGLAB を起動する
addpath(fullfile(projectRoot, 'src'));
setup_eeglab();

% Deep Learning Toolbox が入っているかを確かめる（trainnet は学習の命令）
if ~exist('trainnet', 'file')
    error('Deep Learning Toolbox が必要です。');
end

% 機械学習用のデータの場所と、結果を書き出すファイル
datasetDir = fullfile(projectRoot, 'external', 'mooc_dataset');
resultFile = fullfile(projectRoot, 'outputs', 'ml_individual_results.csv');

% 変えない設定（machine_learning.m の最初の設定と同じ）
condition     = "imagery";   % 運動イメージ
timeWindowSec = [0 3];       % 合図から3秒後までの脳波を使う
bandHz        = [8 30];      % μ波（8〜13 Hz）と β波（13〜30 Hz）
baselineSec   = [-1 0];      % ERD の基準にする、合図の前の1秒（休憩中）
numFolds      = 5;           % 交差検証で、試行をいくつの組に分けるか（セクション4で説明）
fprintf('準備ができました。\n');
%%
%[text] ## 1. 設定
%[text] **1回目はこのまま実行してください。**
%[text] - **使う場所**（`channelGroup`）
%[text]     - 全部（`"all"`）：すべての電極（64個）
%[text]     - 運動に関わる場所（`"motor"`）：頭のてっぺん付近（C3・Cz・C4 のまわり）
%[text]     - 後頭部（`"occipital"`）：目で見たものを処理する場所
%[text] - **調べる人**（`subjects`）
%[text]     - 参加者の番号（例：`1` は S001）。セクション2〜5では、**最初の1人**を詳しく調べる
%[text]     - セクション6〜7では、選んだ人**全員**を順に調べる。ERD と正解率の関係を見るには、**全員**（`"all"`）を選ぶ \
  %[control:button:9c02]{"position":[1,2]}

channelGroup = "all"; %[control:dropdown:9d01]{"position":[16,21]}
subjects     = "all"; %[control:dropdown:9d02]{"position":[16,21]}

% 調べる人の番号の一覧を作る（データがない番号は飛ばす）
files = dir(fullfile(datasetDir, condition, '*.set'));
if isempty(files)
    error('%s にデータがありません。setup.m のセクション5を実行してください。', fullfile(datasetDir, condition));
end
available = string(extractBefore({files.name}, '_'));   % 例："S001"
if isequal(subjects, "all")
    subjectIds = available;
else
    subjectIds = compose("S%03d", subjects);
    missing    = setdiff(subjectIds, available, 'stable');
    if ~isempty(missing)
        fprintf('データがないので飛ばします：%s\n', strjoin(missing, '、'));
    end
    subjectIds = intersect(subjectIds, available, 'stable');
end
if isempty(subjectIds)
    error('調べられる人がいません。subjects を変えてください。');
end
fprintf('調べる人：%d 人（詳しく調べるのは %s）\n', numel(subjectIds), subjectIds(1));
%%
%[text] ## 2. 1人分のデータを読み込む
%[text] 選んだ人のうち、最初の1人の脳波（例：`S001_imagery.set`）を EEGLAB の `pop_loadset` で読み込みます。
%[text] - 1試行は、合図の1秒前から4秒後までの「電極 × 時間」の表（1秒に128点）
%[text] - 1人あたり45試行。この45試行だけで、学習とテストの両方を行う \
  %[control:button:9c03]{"position":[1,2]}

subjectId = subjectIds(1);
[EEG, labels] = loadSubject(datasetDir, condition, subjectId);
classNames = categories(labels);
fprintf('%s を読み込みました：%d 電極 × %d 点 × %d 試行（%s %d 回、%s %d 回）\n', subjectId, ...
    EEG.nbchan, EEG.pnts, EEG.trials, classNames{1}, sum(labels == classNames{1}), ...
    classNames{2}, sum(labels == classNames{2}));
%%
%[text] ## 3. この人の ERD は、左右で分かれているか
%[text] アプリのステップ4と同じように、合図の後に μ波・β波（8〜30 Hz）の強さがどう変わるかを、**C3**（左の脳の運動の場所）と **C4**（右の脳の運動の場所）で見ます。合図の前の1秒（休憩中）と比べて、何%弱くなったか（ERD）を表します。
%[text] 体の動きは、**反対側の脳**が受け持っています。うまく分かれている人では、次のようになるはずです。
%[text] - **左の拳**のとき：右の脳の **C4** で、μ波・β波が大きく弱くなる
%[text] - **右の拳**のとき：左の脳の **C3** で、μ波・β波が大きく弱くなる \
%[text] この「分かれ方」を、1人ごとに2つの数で表します（どちらも、大きいほど左右がはっきり分かれている）。
%[text] - **ERD の左右差**（ポイント）：（左拳のときの C3 − C4 の ERD）−（右拳のときの C3 − C4 の ERD）。予想どおりに分かれていればプラスになり、逆ならマイナスになる
%[text] - **分かれ具合**：試行ごとの「C3 − C4」の、左拳と右拳での平均の差を、試行ごとのばらつき（標準偏差）で割ったもの。平均の差が同じでも、試行ごとのばらつきが大きいと、1試行ずつ見分けるのは難しくなる。そこまで考えた数 \
  %[control:button:9c04]{"position":[1,2]}

erd = erdIndex(EEG, labels, bandHz, timeWindowSec, baselineSec);
fprintf(['%s の ERD（%g〜%g 秒、合図の前と比べて何%%変わったか）\n' ...
    '  左拳：C3 %+.0f%%、C4 %+.0f%%\n  右拳：C3 %+.0f%%、C4 %+.0f%%\n' ...
    'ERD の左右差：%+.1f ポイント、分かれ具合：%+.2f\n'], subjectId, timeWindowSec, ...
    erd.percent(1, 1), erd.percent(2, 1), erd.percent(1, 2), erd.percent(2, 2), ...
    erd.lateralDifference, erd.separation);

% 時間の流れ：0.5秒ずつ平均した強さを、合図の前と比べる
figure('Name', 'ERD（' + subjectId + '）', 'Position', [100 100 1000 360]);
tiledlayout(1, 2, 'TileSpacing', 'compact');
sides = ["左の脳" "右の脳"];
for c = 1:2
    nexttile;
    hold on;
    for k = 1:2
        [~, color] = mooc_style('label', erd.labelNames(k));
        plot(erd.times, erd.timecourse(:, c, k), 'Color', color, 'LineWidth', 1.5, ...
            'DisplayName', classNames{k});
    end
    xline(0, '-', '合図', 'HandleVisibility', 'off');
    yline(0, ':', 'HandleVisibility', 'off');
    xregion(timeWindowSec(1), timeWindowSec(2), 'HandleVisibility', 'off');   % 学習に使う時間
    hold off;
    xlabel('合図からの時間（秒）');
    ylabel('μ波・β波の強さの変化（%）');
    title(erd.channelNames(c) + "（" + sides(c) + "）");
    legend('Location', 'southwest');
    grid on;
end
%%
%[text] ## 4. 交差検証で、小さな EEGNet を試す
%[text] 1人分のデータで学習とテストをするので、45試行を「学習用」と「テスト用」に分けます。ただ、45試行しかないので、テスト用を10試行にすると、1試行当たるかどうかで正解率が10%も変わってしまいます。
%[text] そこで、**交差検証**（5分割）を使います。
%[text] 1. 45試行を5つの組（1組 約9試行）に分ける。どの組にも左拳と右拳が同じくらい入るようにする
%[text] 2. 1つの組をテスト用、残りの4組（約36試行）を学習用にして、モデルを作ってテストする
%[text] 3. テスト用の組を順に替えて5回くり返す。すると、45試行すべてが1回ずつテストに使われる
%[text] 4. 45試行での正解率を求める。どの試行も、**その試行を学習に使っていないモデル**で当てている \
%[text] **偶然の目安**：でたらめに答えても、45試行なら29回（64%）以上当たることは5%未満しか起こりません（二項分布）。正解率がこの線を超えていれば、偶然では説明しにくいと言えます。
%[text] モデルは、`machine_learning.m` の EEGNet を小さくしたもの（時間のフィルタ 8→4種類、学習で休ませるニューロン 25%→50%）です。学習用はわずか36試行なので、確認用に分ける余裕はありません。決まった回数（100エポック）だけ学習します。5回の学習で1〜3分かかります。
  %[control:button:9c05]{"position":[1,2]}

signal = selectChannels(EEG, channelGroup);       % 選んだ電極 × 時間 × 試行（合図の前も含む）
timeIndex = EEG.times >= timeWindowSec(1) * 1000 & EEG.times < timeWindowSec(2) * 1000;   % EEG.times はミリ秒
X = signal(:, timeIndex, :);                       % 電極 × 時間 × 試行

rng(2026);                                         % 組の分け方と、重みの初期値を固定する
folds     = stratifiedFolds(labels, numFolds);
threshold = chanceThreshold(numel(labels), 0.05);

tic;
YPredictedEEGNet = categorical(strings(size(labels)), classNames);
for f = 1:numFolds
    isTest = folds == f;
    YPredictedEEGNet(isTest) = eegnetPredict(X(:, :, ~isTest), labels(~isTest), X(:, :, isTest));
    fprintf('■');
end
eegnetAccuracy = mean(YPredictedEEGNet == labels) * 100;
fprintf('\n小さな EEGNet の正解率：%.1f%%（%.0f 秒）。偶然の目安：%.1f%% 以上\n', ...
    eegnetAccuracy, toc, threshold);
%%
%[text] ## 5. CSP で試す
%[text] EEGNet は、時間のフィルタや電極のフィルタまで、**すべてを学習で見つけます**。そのぶん、覚えることがたくさんあり、36試行では足りないことがよくあります（学習用の試行は当たるのに、テスト用は当たらない「過学習」）。
%[text] そこで、1人用の BCI で昔からよく使われている、**CSP**（Common Spatial Pattern）という方法も試します。人が知っていることを先に入れて、学習で決めることを少なくする方法です。
%[text] 1. **周波数は人が決める**：μ波・β波（8〜30 Hz）だけを取り出す（アプリのステップ2のフィルタ）
%[text] 2. **電極の組み合わせを計算で決める**：左拳と右拳で、強さの差が**いちばん大きくなる**電極の重みのつけ方を、学習用の試行から計算で求める（3通り × 左右 = 6通り）。EEGNet の「電極のフィルタ」にあたるが、くり返しの学習ではなく、1回の計算で決まる
%[text] 3. **強さで分類**：6通りの強さ（log）から、直線で左右を分ける（線形判別分析） \
%[text] **並べ替え検定**：正解（左右）をでたらめに並べ替えて、同じ交差検証を200回くり返します。でたらめな正解でも、どれくらいの正解率が出てしまうか（偶然のばらつき）が分かります。本当の正解率が、並べ替えた200回のほとんどより高ければ、偶然ではないと言えます。
  %[control:button:9c06]{"position":[1,2]}

XFiltered = bandpassTrials(signal, EEG.srate, bandHz);   % 合図の前も含めてフィルタし、端の乱れを避ける
XFiltered = XFiltered(:, timeIndex, :);

YPredictedCSP = cspCrossValidate(XFiltered, labels, folds);
cspAccuracy   = mean(YPredictedCSP == labels) * 100;

% 並べ替え検定：正解をでたらめに並べ替えて、同じ交差検証をくり返す
numPermutations = 200;
permutedAccuracy = zeros(numPermutations, 1);
for p = 1:numPermutations
    shuffled = labels(randperm(numel(labels)));
    permutedAccuracy(p) = mean(cspCrossValidate(XFiltered, shuffled, folds) == shuffled) * 100;
end
pValue = (sum(permutedAccuracy >= cspAccuracy) + 1) / (numPermutations + 1);
fprintf(['CSP の正解率：%.1f%%（並べ替え検定：でたらめな正解で、これ以上になったのは %d / %d 回）\n' ...
    '小さな EEGNet の正解率：%.1f%%\n'], cspAccuracy, sum(permutedAccuracy >= cspAccuracy), ...
    numPermutations, eegnetAccuracy);

figure('Name', '1人分の機械学習（' + subjectId + '）', 'Position', [100 100 1000 380]);
tiledlayout(1, 2, 'TileSpacing', 'compact');
nexttile;
confusionchart(labels, YPredictedCSP, 'Title', sprintf('CSP の混同行列（正解率 %.1f%%）', cspAccuracy));
nexttile;
histogram(permutedAccuracy, 0:100 / numel(labels):100, 'FaceColor', [0.7 0.7 0.7]);
xline(cspAccuracy, 'r-', sprintf('CSP %.0f%%', cspAccuracy), 'LineWidth', 2);
xline(eegnetAccuracy, 'b-', sprintf('EEGNet %.0f%%', eegnetAccuracy), 'LineWidth', 2, ...
    'LabelVerticalAlignment', 'middle');
xline(threshold, '--', '偶然の目安', 'LabelVerticalAlignment', 'bottom');
xlim([0 100]);
xlabel('正解率（%）');
ylabel('回数');
title({'灰色：正解をでたらめに並べ替えたときの CSP の正解率', sprintf('（%d 回。p = %.3f）', numPermutations, pValue)});
%%
%[text] ## 6. 選んだ人全員で、順に調べる
%[text] セクション3〜5と同じことを、セクション1で選んだ人全員に1人ずつ行います。速さのため、モデルは **CSP** を使います（EEGNet を全員分学習すると1時間以上かかります）。
%[text] 人ごとに、次の3つを求めます。
%[text] - 交差検証の正解率（CSP）
%[text] - ERD の左右差、分かれ具合（セクション3） \
%[text] **進み具合**：1人終わるごとに ■ が1つ増え、10人ごとに改行します。全員（104人）で数分かかります。結果は `outputs/ml_individual_results.csv` にも書き出します。
  %[control:button:9c07]{"position":[1,2]}

numSubjects       = numel(subjectIds);
accuracy          = zeros(numSubjects, 1);
numTrials         = zeros(numSubjects, 1);
lateralDifference = zeros(numSubjects, 1);
separation        = zeros(numSubjects, 1);
for s = 1:numSubjects
    [EEGs, labelsS] = loadSubject(datasetDir, condition, subjectIds(s));

    % ERD の左右差と分かれ具合
    erdS = erdIndex(EEGs, labelsS, bandHz, timeWindowSec, baselineSec);
    lateralDifference(s) = erdS.lateralDifference;
    separation(s)        = erdS.separation;

    % CSP の交差検証
    signalS = selectChannels(EEGs, channelGroup);
    XS      = bandpassTrials(signalS, EEGs.srate, bandHz);
    XS      = XS(:, EEGs.times >= timeWindowSec(1) * 1000 & EEGs.times < timeWindowSec(2) * 1000, :);
    rng(2026);
    predicted    = cspCrossValidate(XS, labelsS, stratifiedFolds(labelsS, numFolds));
    accuracy(s)  = mean(predicted == labelsS) * 100;
    numTrials(s) = numel(labelsS);

    % 進み具合のメーター
    if mod(s, 10) == 0
        meter = sprintf('■  %3d / %d 人\n', s, numSubjects);
    elseif s == numSubjects
        meter = sprintf('■%s  %3d / %d 人\n', repmat('□', 1, 10 - mod(s, 10)), s, numSubjects);
    else
        meter = '■';
    end
    fprintf('%s', meter);
end

% 人ごとの、偶然の目安（試行の数で少し変わる）
thresholdPerSubject = arrayfun(@(n) chanceThreshold(n, 0.05), numTrials);
isAboveChance       = accuracy >= thresholdPerSubject;

results = table(subjectIds(:), numTrials, round(accuracy, 1), isAboveChance, ...
    round(lateralDifference, 1), round(separation, 2), ...
    'VariableNames', {'参加者', '試行数', '正解率', '偶然の目安を超えた', 'ERDの左右差', '分かれ具合'});
if ~isfolder(fileparts(resultFile))
    mkdir(fileparts(resultFile));
end
writetable(results, resultFile);

fprintf(['%d 人の正解率：平均 %.1f%%（最低 %.1f%%、最高 %.1f%%）\n' ...
    '偶然の目安を超えた人：%d / %d 人（でたらめでも約5%%の人は超える）\n'], numSubjects, ...
    mean(accuracy), min(accuracy), max(accuracy), sum(isAboveChance), numSubjects);

figure('Name', '人ごとの正解率', 'Position', [100 100 1000 360]);
[~, order] = sort(accuracy, 'descend');
b = bar(accuracy(order), 'FaceColor', 'flat');
b.CData = repmat([0.7 0.7 0.7], numSubjects, 1);
b.CData(isAboveChance(order), :) = repmat([0.20 0.63 0.17], sum(isAboveChance), 1);
b.HandleVisibility = 'off';
% 線の名前は、棒と重ならないように凡例に書く（正解率の高い順なので、右上は空いている）
yline(median(thresholdPerSubject), 'k--', 'DisplayName', sprintf('偶然の目安（%.0f%%）', median(thresholdPerSubject)));
yline(50, 'k:', 'DisplayName', 'でたらめ（50%）');
legend('Location', 'northeast');
if numSubjects <= 30
    xticks(1:numSubjects);
    xticklabels(subjectIds(order));
else
    xticks([]);
    xlabel('参加者（正解率の高い順）');
end
ylim([0 100]);
ylabel('正解率（%）');
title('1人分のデータだけで学習したときの正解率（緑：偶然の目安を超えた人）');
%%
%[text] ## 7. ERD がきれいに分かれている人ほど、よく当たるか
%[text] 横軸に ERD の左右差（または分かれ具合）、縦軸に正解率をとり、1人を1つの点で描きます。点が右上がりに並んでいれば、予想どおり「**ERD が左右で分かれている人ほど、よく当たる**」と言えます。
%[text] **相関係数** `r` は、右上がりの直線にどれだけ近く並んでいるかを表す数です（1：完全に右上がり、0：関係なし、−1：完全に右下がり）。`p` は、本当は関係がないのに、偶然これくらいの `r` になる確率です（0.05 より小さければ、偶然では説明しにくい）。
  %[control:button:9c08]{"position":[1,2]}

if numSubjects < 3
    disp('相関を調べるには3人以上が必要です。セクション1で「全員」を選んで、セクション6から実行してください。');
else
    figure('Name', 'ERD と正解率', 'Position', [100 100 1000 420]);
    tiledlayout(1, 2, 'TileSpacing', 'compact');
    indices = {lateralDifference, separation};
    names   = ["ERD の左右差（ポイント）", "分かれ具合（差 ÷ ばらつき）"];
    for i = 1:2
        [R, P] = corrcoef(indices{i}, accuracy);
        nexttile;
        scatter(indices{i}, accuracy, 36, [0.00 0.45 0.74], 'filled', 'MarkerFaceAlpha', 0.6);
        hold on;
        coefficients = polyfit(indices{i}, accuracy, 1);                    % 点にいちばん近い直線
        xs = linspace(min(indices{i}), max(indices{i}), 2);
        plot(xs, polyval(coefficients, xs), 'r-', 'LineWidth', 1.5);
        yline(50, ':');
        xline(0, ':');
        hold off;
        xlabel(names(i));
        ylabel('正解率（%）');
        title(sprintf('r = %.2f（p = %.3g）、%d 人', R(1, 2), P(1, 2), numSubjects));
        grid on;
        fprintf('%s と正解率の相関：r = %.2f（p = %.3g）\n', names(i), R(1, 2), P(1, 2));
    end
end
%[text]
%[text] ## 考えてみよう
%[text] - 小さな EEGNet と CSP では、どちらがよく当たりましたか。データが少ないときに、人が知っていること（μ波・β波を使う、など）を先に入れておくと有利なのはなぜでしょうか。
%[text] - 1人分のデータだけのモデル（ここ）と、たくさんの人のデータで学習したモデル（`machine_learning.m`、約75%）では、どちらがよく当たりましたか。人によって違いましたか。
%[text] - ERD がきれいに分かれている人ほど、よく当たりましたか。分かれ具合が大きいのに当たらない人や、その逆の人はいましたか。その人の ERD をセクション3で見てみましょう（セクション1で、その人の番号を選ぶ）。
%[text] - 使う場所を「後頭部」にすると、正解率はどう変わりましたか。運動の場所を使わなくても当たる人がいたら、モデルは何を手がかりにしていると考えられますか。
%[text] - 104人を調べると、本当は当てられない人でも、約5人は偶然で「偶然の目安」を超えてしまいます。たくさんのものを一度に調べるときは、どんなことに気をつければよいでしょうか。 \
%%
%[text] ## （参考）このスクリプトで使っている関数
%[text] - `loadSubject`：1人分のデータと正解を読み込む
%[text] - `selectChannels`：電極を選んで取り出す（`machine_learning.m` と同じ）
%[text] - `erdIndex`：C3・C4 の ERD と、その左右差・分かれ具合を求める
%[text] - `stratifiedFolds`：交差検証の組を、左右が同じくらいになるように分ける
%[text] - `chanceThreshold`：でたらめに答えて、これ以上当たることは5%未満、という正解率を求める（二項分布）
%[text] - `smallEEGNetLayers`・`eegnetPredict`：小さな EEGNet を作り、学習して当てる
%[text] - `bandpassTrials`・`cspCrossValidate`・`cspTrainPredict`：CSP で交差検証する \
function [EEG, labels] = loadSubject(datasetDir, condition, subjectId)
% 1人分のデータ（例：S001_imagery.set）を読み込み、正解を分類用の型（categorical）にする
fileName = char(subjectId + "_" + condition + ".set");
folder   = char(fullfile(datasetDir, condition));
% 読み込むたびに EEGLAB が出すメッセージは表示しない（evalc は、表示される文字を受け取る命令）
[~, EEG] = evalc("pop_loadset('filename', fileName, 'filepath', folder, 'verbose', 'off')");
labels   = categorical(EEG.etc.mooc.labels(:), ["left_fist" "right_fist"], ["左拳" "右拳"]);
end
%[text]
function [signal, names, chanlocs] = selectChannels(EEG, channelGroup)
% EEG          ：pop_loadset で読み込んだデータ
% channelGroup ："all"、"motor"、"occipital"
% signal       ：選んだ電極 × 時間 × 試行
% names        ：選んだ電極の名前
% chanlocs     ：選んだ電極の位置（topoplot で使う）

names      = string({EEG.chanlocs.labels})';
lowerNames = lower(names);
switch channelGroup
    case "motor"        % 中心溝のまわり（FC・C・CP で始まる電極）
        keep = startsWith(lowerNames, ["fc" "c"]);
    case "occipital"    % 頭頂の後ろ〜後頭部（P・PO・O・Iz）
        keep = startsWith(lowerNames, ["p" "o" "iz"]);
    otherwise
        keep = true(size(names));
end
signal   = EEG.data(keep, :, :);
names    = names(keep);
chanlocs = EEG.chanlocs(keep);
end
%[text]
function erd = erdIndex(EEG, labels, bandHz, windowSec, baselineSec)
% C3・C4 の μ波・β波の強さが、合図の前と比べて何%変わったか（ERD）と、その左右差を求める
% erd.percent           ：ERD（%）。行 = C3・C4、列 = 左拳・右拳。windowSec の平均
% erd.lateralDifference ：（左拳の C3 − C4）−（右拳の C3 − C4）。予想どおり分かれていればプラス
% erd.separation        ：試行ごとの「C3 − C4」の、左拳と右拳の平均の差 ÷ 試行のばらつき
% erd.timecourse        ：時間 × 電極 × 合図。0.5秒ずつ平均した強さの変化（%）
names = lower(string({EEG.chanlocs.labels}));
erd.channelNames = ["C3" "C4"];
erd.labelNames   = ["left_fist" "right_fist"];
erd.times        = EEG.times / 1000;
isBaseline = erd.times >= baselineSec(1) & erd.times < baselineSec(2);
isWindow   = erd.times >= windowSec(1) & erd.times < windowSec(2);
classes    = categories(labels);

erdPerTrial = zeros(EEG.trials, 2);                % 試行 × 電極（C3・C4）
erd.timecourse = zeros(EEG.pnts, 2, 2);
for c = 1:2
    channel = find(names == lower(erd.channelNames(c)), 1);
    if isempty(channel)
        error('電極 %s がデータにありません。', erd.channelNames(c));
    end
    % μ波・β波だけを取り出し、2乗して強さにする（時間 × 試行）
    power = squeeze(bandpassTrials(EEG.data(channel, :, :), EEG.srate, bandHz)) .^ 2;
    % 合図の前の強さ（全試行の平均）を基準に、何%変わったか
    reference = mean(power(isBaseline, :), 'all');
    erdPerTrial(:, c) = (mean(power(isWindow, :), 1)' - reference) / reference * 100;
    smoothed = movmean(power, round(EEG.srate / 2), 1);    % 0.5秒ずつ平均する
    for k = 1:2
        erd.timecourse(:, c, k) = (mean(smoothed(:, labels == classes{k}), 2) - reference) / reference * 100;
    end
end

isLeft  = labels == classes{1};
erd.percent = [mean(erdPerTrial(isLeft, :), 1); mean(erdPerTrial(~isLeft, :), 1)]';   % 電極 × 合図
lateral = erdPerTrial(:, 1) - erdPerTrial(:, 2);           % 試行ごとの C3 − C4
erd.lateralDifference = mean(lateral(isLeft)) - mean(lateral(~isLeft));
pooledSD = sqrt(((sum(isLeft) - 1) * var(lateral(isLeft)) + (sum(~isLeft) - 1) * var(lateral(~isLeft))) ...
    / (numel(lateral) - 2));
erd.separation = erd.lateralDifference / pooledSD;
end
%[text]
function folds = stratifiedFolds(labels, numFolds)
% 試行ごとに、どの組（1〜numFolds）に入れるかを決める。左拳・右拳が、どの組にも同じくらい入るようにする
folds   = zeros(numel(labels), 1);
classes = categories(labels);
start   = 0;
for k = 1:numel(classes)
    members = find(labels == classes{k});
    members = members(randperm(numel(members)));         % 順番をばらばらにする
    folds(members) = mod(start + (0:numel(members) - 1), numFolds) + 1;
    start = start + numel(members);                      % 次の合図は、続きの組から入れる（組の大きさをそろえる）
end
end
%[text]
function threshold = chanceThreshold(numTrials, alpha)
% でたらめに答えた（1試行ごとに50%で当たる）とき、これ以上当たる確率が alpha 未満になる正解率（%）
k    = 0:numTrials;
prob = exp(gammaln(numTrials + 1) - gammaln(k + 1) - gammaln(numTrials - k + 1) - numTrials * log(2));   % ちょうど k 回当たる確率
atLeast   = flip(cumsum(flip(prob)));                    % k 回以上当たる確率
threshold = (find(atLeast < alpha, 1) - 1) / numTrials * 100;
end
%[text]
function layers = smallEEGNetLayers(numChannels, numTimes)
% machine_learning.m の EEGNet を小さくしたもの（時間のフィルタ F1 = 8 → 4、dropout 0.25 → 0.5）
F1 = 4;
D  = 2;
F2 = F1 * D;
layers = [
    imageInputLayer([numChannels numTimes 1], 'Normalization', 'none')
    % 1. 時間方向のフィルタ（0.5秒 = 64点の長さ）を4種類
    convolution2dLayer([1 64], F1, 'Padding', 'same', 'BiasLearnRateFactor', 0)
    batchNormalizationLayer
    % 2. 電極を組み合わせる空間フィルタ（時間フィルタ1つにつき2種類）
    groupedConvolution2dLayer([numChannels 1], D, 'channel-wise', 'BiasLearnRateFactor', 0)
    batchNormalizationLayer
    eluLayer
    averagePooling2dLayer([1 4], 'Stride', [1 4])    % 時間を1/4にまとめる
    dropoutLayer(0.5)
    % 3. もう一度、時間方向にまとめて特徴を作る
    groupedConvolution2dLayer([1 16], 1, 'channel-wise', 'Padding', 'same')
    convolution2dLayer(1, F2)
    batchNormalizationLayer
    eluLayer
    averagePooling2dLayer([1 8], 'Stride', [1 8])    % 時間をさらに1/8にまとめる
    dropoutLayer(0.5)
    fullyConnectedLayer(2)                           % 左・右の2つ
    softmaxLayer];
end
%[text]
function predicted = eegnetPredict(XTrain, YTrain, XTest)
% 学習用の試行（電極 × 時間 × 試行）で小さな EEGNet を学習し、テスト用の試行を当てる
scale   = std(XTrain(:));                                % 脳波の大きさ（µV）をそろえる
toInput = @(X) permute(single(X) / scale, [1 2 4 3]);    % 電極 × 時間 × 1 × 試行
options = trainingOptions('adam', ...
    'MaxEpochs', 100, ...                        % 決まった回数だけ学習する（確認用に分ける試行がないため）
    'MiniBatchSize', 8, ...                      % 8試行ずつ見せる
    'InitialLearnRate', 1e-3, ...
    'L2Regularization', 1e-3, ...
    'Shuffle', 'every-epoch', ...
    'Plots', 'none', ...
    'Verbose', false);
layers    = smallEEGNetLayers(size(XTrain, 1), size(XTrain, 2));
net       = trainnet(toInput(XTrain), YTrain, layers, 'crossentropy', options);
predicted = scores2label(minibatchpredict(net, toInput(XTest)), categories(YTrain));
predicted = predicted(:);
end
%[text]
function X = bandpassTrials(X, srate, bandHz)
% 電極 × 時間 × 試行の脳波から、bandHz の周波数だけを取り出す（4次のバターワースフィルタ、前後から2回かけて遅れをなくす）
[b, a] = butter(4, bandHz / (srate / 2), 'bandpass');
sizeX  = size(X);
X      = reshape(permute(double(X), [2 1 3]), sizeX(2), []);   % 時間 × （電極と試行）
X      = filtfilt(b, a, X);
X      = permute(reshape(X, sizeX(2), sizeX(1), []), [2 1 3]);
end
%[text]
function predicted = cspCrossValidate(X, labels, folds)
% 交差検証：組を1つずつテスト用にして CSP で当て、全試行の答えを返す
predicted = labels;
for f = 1:max(folds)
    isTest = folds == f;
    predicted(isTest) = cspTrainPredict(X(:, :, ~isTest), labels(~isTest), X(:, :, isTest));
end
end
%[text]
function predicted = cspTrainPredict(XTrain, YTrain, XTest)
% CSP（Common Spatial Pattern）＋線形判別分析
% XTrain・XTest：μ波・β波を取り出した脳波（電極 × 時間 × 試行）
classes     = categories(YTrain);
numChannels = size(XTrain, 1);
numFilters  = 3;                                        % 左右それぞれ3通り

% 1. 合図ごとに、電極どうしの似かた（共分散行列）を平均する
C = cell(1, 2);
for k = 1:2
    Xk   = XTrain(:, :, YTrain == classes{k});
    covs = pagemtimes(Xk, 'none', Xk, 'transpose');
    covs = covs ./ sum(covs .* eye(numChannels), [1 2]);   % 試行ごとに大きさをそろえる（全体の強さで割る）
    C{k} = mean(covs, 3);
    % ICA で成分を除いたので、そのままでは逆行列が求められない。対角に少し足して安定させる
    C{k} = C{k} + 0.01 * trace(C{k}) / numChannels * eye(numChannels);
end

% 2. 左拳で強く・右拳で弱くなる重み（と、その逆）を求める（一般化固有値問題）
[W, D] = eig(C{1}, C{1} + C{2});
[~, order] = sort(diag(D));
W = W(:, [order(1:numFilters); order(end - numFilters + 1:end)]);

% 3. 重みをつけて足した信号の強さ（log）を特徴にする（試行 × 6）
features = @(X) log(squeeze(mean(pagemtimes(W', X) .^ 2, 2)))';
FTrain   = features(XTrain);
FTest    = features(XTest);

% 4. 線形判別分析：2つの合図の平均の真ん中で、ばらつきを考えて直線で分ける
mu = [mean(FTrain(YTrain == classes{1}, :), 1); mean(FTrain(YTrain == classes{2}, :), 1)];
centered = [FTrain(YTrain == classes{1}, :) - mu(1, :); FTrain(YTrain == classes{2}, :) - mu(2, :)];
S = cov(centered);
S = S + 0.1 * trace(S) / size(S, 1) * eye(size(S, 1));   % 試行が少ないので、少し丸める
w = S \ (mu(2, :) - mu(1, :))';
score = (FTest - mean(mu, 1)) * w;                       % プラスなら2つ目の合図
predicted = categorical(repmat(string(classes{1}), size(score)), classes);
predicted(score > 0) = classes{2};
end

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline"}
%---
%[control:button:9c01]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c02]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:dropdown:9d01]
%   data: {"defaultValue":"\"all\"","itemLabels":["全部","運動に関わる場所","後頭部"],"items":["\"all\"","\"motor\"","\"occipital\""],"label":"使う場所","run":"Nothing"}
%---
%[control:dropdown:9d02]
%   data: {"defaultValue":"\"all\"","itemLabels":["全員（104人）","S001","S002","S003","S001〜S010","S001〜S020"],"items":["\"all\"","1","2","3","1:10","1:20"],"label":"調べる人","run":"Nothing"}
%---
%[control:button:9c03]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c04]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c05]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c06]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c07]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:9c08]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
