%[text] # 発展：μ波・β波の強さで左右を当てる（人が特徴を決める方法）
%[text] 本編の `machine_learning.m` では、脳波の**波形をそのまま** CNN（EEGNet）に入力し、どの周波数・どの電極を見るかも**モデルが自分で見つけ**ました。
%[text] ここでは、昔からよく使われてきた、もう1つの方法を試します。
%[text] 1. 人が「電極ごとの **μ波（8〜13 Hz）と β波（13〜30 Hz）の強さ**」を計算する（アプリのステップ4で見た ERD の考え方）
%[text] 2. その強さ（**特徴量**）から、分類のモデルで左右を当てる \
%[text] 分類のモデルは、次の3つを比べます。
%[text] - **線形分類**：特徴量に重みをかけて足し、その値が0より大きいか小さいかで左右を決める。特徴量の空間を「まっすぐな線（面）」で2つに分けることにあたる
%[text] - **小さなニューラルネットワーク**：「ニューロン」の層を1つはさみ、曲がった線でも分けられるようにしたもの
%[text] - **線形判別分析（LDA）**：脳波を使った BCI で昔からよく使われる線形分類（Statistics and Machine Learning Toolbox があるときだけ） \
%[text] 最後に、なぜ本編ではこの方法ではなく CNN を使ったのかを考えます。
%[text] ```
%[text] == 必要なもの ==
%[text] setup.m のセクション1〜5（EEGLAB と、機械学習用のデータ）、Deep Learning Toolbox、Signal Processing Toolbox
%[text] （あれば）Statistics and Machine Learning Toolbox
%[text] ```
%[text] 全部で3〜5分ほどかかります。本編と同じように、セクションを上から順に実行してください。
%%
%[text] ## 0. 準備
  %[control:button:8a01]{"position":[1,2]}

% 「現在のフォルダー」が演習フォルダかを確かめる（演習フォルダには launch_app.m がある）
projectRoot = pwd;
if ~isfile(fullfile(projectRoot, 'launch_app.m'))
    error('このファイル（machine_learning_bandpower.m）があるフォルダを「現在のフォルダー」にしてから実行してください。');
end
addpath(fullfile(projectRoot, 'src'));
setup_eeglab();
if ~exist('trainnet', 'file')
    error('Deep Learning Toolbox が必要です。');
end
% 線形判別分析（fitcdiscr）は Statistics and Machine Learning Toolbox の命令。なければ飛ばす
hasStatistics = exist('fitcdiscr', 'file') == 2 && license('test', 'Statistics_Toolbox');

datasetDir = fullfile(projectRoot, 'external', 'mooc_dataset');
resultFile = fullfile(projectRoot, 'outputs', 'ml_results.csv');   % 本編の結果（比べるために読むだけ）
fprintf('準備ができました。\n');
%%
%[text] ## 1. 設定
%[text] 本編の最初の設定に合わせています。変えてもかまいません。
  %[control:button:8a02]{"position":[1,2]}

condition        = "imagery";        % "imagery"（運動イメージ）または "movement"（実動作）
timeWindowSec    = [0 3];            % 合図から何秒後までを使うか
numTrainSubjects = 74;               % 学習に使う人数（1〜74）
bands            = [8 13; 13 30];    % μ波・β波の周波数帯（Hz）。1行が [下限 上限]
bandNames        = ["μ波" "β波"];
%%
%[text] ## 2. データを読み込み、μ波・β波の強さを求める
%[text] 1人ずつ読み込み、試行ごと・電極ごとに、μ波とβ波の強さ（`bandpower`）を求めます。64電極 × 2つの帯域 = **1試行あたり128個の数**（特徴量）になります。本編では1試行が「64 × 384個」の波形だったので、ずっと少ない数にまとめたことになります。
%[text] - 強さは人によって大きく違うので、対数をとり、**人ごとに平均0・標準偏差1にそろえます**（正解は使わないので、テスト用の人にも同じことができます）
%[text] - 104人分なので1〜2分かかります \
  %[control:button:8a03]{"position":[1,2]}

files       = dir(fullfile(datasetDir, condition, '*.set'));
numSubjects = numel(files);
if numSubjects == 0
    error('%s にデータがありません。setup.m のセクション5を実行してください。', fullfile(datasetDir, condition));
end

featuresPerSubject = cell(numSubjects, 1);   % 人ごとの特徴量（試行 × 特徴量）
labelsPerSubject   = cell(numSubjects, 1);   % 人ごとの正解
fprintf('%s のデータを読み込みます（■ = 1人）\n', condition);
for k = 1:numSubjects
    folder   = char(fullfile(datasetDir, condition));
    [~, EEG] = evalc("pop_loadset('filename', files(k).name, 'filepath', folder, 'verbose', 'off')");
    timeIndex = EEG.times >= timeWindowSec(1) * 1000 & EEG.times < timeWindowSec(2) * 1000;
    featuresPerSubject{k} = bandPowerFeatures(EEG.data(:, timeIndex, :), EEG.srate, bands);
    labelsPerSubject{k}   = categorical(EEG.etc.mooc.labels, ["left_fist" "right_fist"], ["左拳" "右拳"]);
    fprintf('■');
    if mod(k, 10) == 0 || k == numSubjects
        fprintf('  %3d / %d 人\n', k, numSubjects);
    end
end
channelNames = string({EEG.chanlocs.labels})';
chanlocs     = EEG.chanlocs;
numChannels  = numel(channelNames);
classNames   = categories(labelsPerSubject{1});
fprintf('1試行あたりの特徴量：%d 個（%d 電極 × %d 帯域）\n', size(featuresPerSubject{1}, 2), numChannels, size(bands, 1));
%%
%[text] ## 3. 人を分ける
%[text] 本編と同じ乱数の種（`rng(2026)`）で分けるので、**テスト用は本編と同じ20人**です。
  %[control:button:8a04]{"position":[1,2]}

rng(2026);
order              = randperm(numSubjects);
testSubjects       = order(1:20);
validationSubjects = order(21:30);
trainPool          = order(31:end);
trainSubjects      = trainPool(1:min(numTrainSubjects, numel(trainPool)));

XTrain      = vertcat(featuresPerSubject{trainSubjects});
YTrain      = vertcat(labelsPerSubject{trainSubjects});
XValidation = vertcat(featuresPerSubject{validationSubjects});
YValidation = vertcat(labelsPerSubject{validationSubjects});
XTest       = vertcat(featuresPerSubject{testSubjects});
YTest       = vertcat(labelsPerSubject{testSubjects});
fprintf('学習用：%d 人（%d 試行）、確認用：%d 人、テスト用：%d 人\n', ...
    numel(trainSubjects), numel(YTrain), numel(validationSubjects), numel(testSubjects));
%%
%[text] ## 4. 特徴量を見てみる
%[text] 左手の運動に関わるのは右の脳（C4 のあたり）、右手は左の脳（C3 のあたり）です。拳を動かそう（イメージ）とすると、反対側の μ波が弱くなります（ERD）。
%[text] そこで、C3 と C4 の μ波の強さを、横軸と縦軸にして、学習用の試行を点で描きます。左拳と右拳の点の集まりが少しずれていれば、**まっすぐな線で、ある程度は分けられる**ことになります。
  %[control:button:8a05]{"position":[1,2]}

c3 = find(lower(channelNames) == "c3");
c4 = find(lower(channelNames) == "c4");
figure('Name', 'C3 と C4 の μ波の強さ', 'Position', [100 100 560 500]);
hold on;
for k = 1:numel(classNames)                     % 左拳・右拳を色を変えて描く
    isClass = YTrain == classNames{k};
    scatter(XTrain(isClass, c3), XTrain(isClass, c4), 12, 'filled', 'MarkerFaceAlpha', 0.5, ...
        'DisplayName', classNames{k});
end
hold off;
legend;
axis equal; grid on;
xlabel('C3（左の脳）の μ波の強さ（人ごとにそろえた値）');
ylabel('C4（右の脳）の μ波の強さ（人ごとにそろえた値）');
title('学習用の試行（1点 = 1試行）');
%%
%[text] ## 5. 3つのモデルで学習し、テスト用の人で調べる
%[text] **線形分類**は、`featureInputLayer` のすぐ後に `fullyConnectedLayer(2)` を置いた、「ニューロンの層」を持たないネットワークです（ロジスティック回帰と同じ）。**小さなニューラルネットワーク**は、その間に32個のニューロンの層（`fullyConnectedLayer(32)` と `reluLayer`）をはさみます。
%[text] どちらも本編と同じように、確認用の人の正解率で、学習を止める時点を選びます。1〜2分かかります。
  %[control:button:8a06]{"position":[1,2]}

numFeatures = size(XTrain, 2);
linearLayers = [
    featureInputLayer(numFeatures)
    fullyConnectedLayer(2)            % 特徴量に重みをかけて足す（左・右の2つ）
    softmaxLayer];
mlpLayers = [
    featureInputLayer(numFeatures)
    fullyConnectedLayer(32)           % 32個の「ニューロン」
    reluLayer                         % 0より小さい値を0にする（ニューロンの発火）
    dropoutLayer(0.5)                 % 学習中に半分のニューロンを休ませ、覚えすぎを防ぐ
    fullyConnectedLayer(2)
    softmaxLayer];

% 特徴量が少なく計算が軽いので、本編（CNN）より大きな幅で、長く学習する
options = trainingOptions('adam', ...
    'MaxEpochs', 100, ...
    'MiniBatchSize', 64, ...
    'InitialLearnRate', 1e-2, ...
    'L2Regularization', 1e-3, ...
    'Shuffle', 'every-epoch', ...
    'ValidationData', {XValidation, YValidation}, ...
    'ValidationFrequency', ceil(numel(YTrain) / 64), ...
    'ValidationPatience', 8, ...
    'OutputNetwork', 'best-validation', ...
    'Verbose', false);

modelNames = strings(0, 1);
accuracy   = zeros(0, 1);

rng(2026);
linearNet  = trainnet(XTrain, YTrain, linearLayers, 'crossentropy', options);
predicted  = scores2label(minibatchpredict(linearNet, XTest), classNames);
modelNames(end + 1) = "線形分類";
accuracy(end + 1)   = mean(predicted == YTest) * 100;

rng(2026);
mlpNet     = trainnet(XTrain, YTrain, mlpLayers, 'crossentropy', options);
predicted  = scores2label(minibatchpredict(mlpNet, XTest), classNames);
modelNames(end + 1) = "小さなニューラルネットワーク";
accuracy(end + 1)   = mean(predicted == YTest) * 100;

if hasStatistics
    % 線形判別分析（LDA）。左拳・右拳の点の集まりを、それぞれ同じ形の山（正規分布）とみなして、間に線を引く
    lda       = fitcdiscr(XTrain, YTrain, 'DiscrimType', 'linear');
    predicted = predict(lda, XTest);
    modelNames(end + 1) = "線形判別分析（LDA）";
    accuracy(end + 1)   = mean(predicted == YTest) * 100;
else
    fprintf('Statistics and Machine Learning Toolbox がないので、線形判別分析は飛ばしました。\n');
end

for m = 1:numel(modelNames)
    fprintf('%-20s テスト正解率：%.1f%%\n', modelNames(m), accuracy(m));
end
%%
%[text] ## 6. 本編の CNN と比べる
%[text] 本編（`machine_learning.m`）を実行して `outputs/ml_results.csv` に結果があれば、同じ課題・同じ時間窓で、全部の電極を使ったときの最新の結果を並べます（学習人数などの設定は違うことがあるので、目安です）。
  %[control:button:8a07]{"position":[1,2]}

barNames    = modelNames;
barAccuracy = accuracy;
cnnAccuracy = readCnnAccuracy(resultFile, condition, timeWindowSec);
if ~isnan(cnnAccuracy)
    barNames(end + 1)    = "（本編）CNN";
    barAccuracy(end + 1) = cnnAccuracy;
else
    fprintf('本編の結果が見つからないので、CNN は表示しません（先に machine_learning.m を実行すると並びます）。\n');
end

figure('Name', '正解率の比較', 'Position', [100 100 640 420]);
bar(categorical(barNames, barNames), barAccuracy);
yline(50, '--', 'でたらめに答えたとき（50%）', 'LabelHorizontalAlignment', 'left');
ylim([0 100]);
ylabel('テスト用の20人での正解率（%）');
title('人が決めた特徴量（μ波・β波の強さ）と、モデルの違い');
%%
%[text] ## 7. 線形分類は、どの電極のどの波を見ていたか
%[text] 線形分類は「特徴量に重みをかけて足すだけ」なので、**重みを見れば、何を手がかりにしたかがそのまま分かります**。これは線形分類のよいところです。
%[text] 右拳の重みから左拳の重みを引いた値を、頭の図に描きます。
%[text] - 赤：その電極の波が**強い**と「右拳」と答えやすい
%[text] - 青：その電極の波が**弱い**と「右拳」と答えやすい（= 強いと「左拳」） \
%[text] 右拳を動かそうとすると、左の脳（C3 のあたり）の μ波が弱くなるので、C3 のあたりが青、C4 のあたりが赤になると予想できます。
  %[control:button:8a08]{"position":[1,2]}

W      = linearNet.Layers(2).Weights;                  % 2（左拳・右拳）× 特徴量の数
weight = W(2, :) - W(1, :);                            % 右拳 − 左拳
limit  = max(abs(weight));
marked = find(ismember(lower(channelNames), ["c3" "cz" "c4"]));
figure('Name', '線形分類の重み', 'Position', [100 100 900 420]);
tiledlayout(1, size(bands, 1), 'TileSpacing', 'compact');
tiles = gobjects(size(bands, 1), 1);
for b = 1:size(bands, 1)
    tiles(b) = nexttile;
    topoplot(weight((b - 1) * numChannels + (1:numChannels)), chanlocs, 'electrodes', 'on', ...
        'maplimits', [-limit limit], 'emarker2', {marked, 'o', 'k', 8, 1});
    title(sprintf('%s（%d〜%d Hz）', bandNames(b), bands(b, 1), bands(b, 2)));
end
for b = 1:numel(tiles)
    colormap(tiles(b), mooc_style('colormap'));   % 青（マイナス）〜白〜赤（プラス）の色
end
colorbar(tiles(end));
%[text]
%[text] ## なぜ、本編では CNN を使ったのか
%[text] セクション5の結果では、**線形分類と小さなニューラルネットワークの正解率は、ほとんど変わらない**ことが多いはずです。μ波・β波の強さという「よい特徴量」を人が先に作ってしまうと、あとはまっすぐな線で分けるだけで十分で、ニューラルネットワークの「曲がった線でも分けられる」力はあまり役に立たないのです。
%[text] - **この方法（人が特徴量を決める）**：計算が速く、重みから判断の理由が分かる。ただし、どの周波数・どの時間・どの電極の組み合わせを見るかを、人が前もって決めなければならず、決めなかった情報は使えない
%[text] - **本編の CNN（EEGNet）**：波形をそのまま入力し、どの周波数（時間のフィルタ）・どの電極の組み合わせ（電極のフィルタ）を見るかまで、学習で自分で見つける。ニューラルネットワークを使う意味があるのは、こちらの方 \
%[text] そのため本編では、ニューラルネットワークとして CNN だけを使い、この方法はここで「こんな解析もできる」例として紹介しました。
%[text] ## 試してみよう
%[text] - `bands` に、θ波（`[4 8]`）や γ波（`[30 45]`）を加えると、正解率は変わりますか。
%[text] - `numTrainSubjects` を 5 や 20 に減らすと、線形分類と CNN（本編）のどちらが大きく下がりますか。
%[text] - セクション7の重みの図は、アプリのステップ4で見た ERD の図と似ていますか。 \
%%
%[text] ## （参考）このスクリプトで使っている関数
%[text] - `bandPowerFeatures`：電極ごとのμ波・β波の強さを求め、人ごとにそろえる
%[text] - `readCnnAccuracy`：本編の結果のファイルから、CNN の正解率を読む \
function features = bandPowerFeatures(X, srate, bands)
% X        ：1人分の脳波（電極 × 時間 × 試行）
% srate    ：1秒あたりのサンプル数
% bands    ：周波数帯（1行が [下限 上限] Hz）
% features ：試行 × （電極の数 × 帯域の数）。log(強さ) を、この人の試行の間で平均0・標準偏差1にそろえたもの
%            列の順番は、μ波の64電極、β波の64電極、…
numChannels = size(X, 1);
numTrials   = size(X, 3);
features    = zeros(numTrials, numChannels * size(bands, 1));
for b = 1:size(bands, 1)
    for c = 1:numChannels
        % bandpower（Signal Processing Toolbox）：その周波数帯の強さを試行ごとに求める
        power = bandpower(double(reshape(X(c, :, :), size(X, 2), numTrials)), srate, bands(b, :));
        features(:, (b - 1) * numChannels + c) = log(power(:));
    end
end
% 人によって脳波の大きさが違うので、人ごとにそろえる
features = (features - mean(features, 1)) ./ std(features, 0, 1);
end
%[text]
function accuracy = readCnnAccuracy(resultFile, condition, timeWindowSec)
% 本編の outputs/ml_results.csv から、同じ課題・時間窓で全部の電極を使った最新の正解率を返す（なければ NaN）
accuracy = NaN;
if ~isfile(resultFile)
    return
end
results  = readtable(resultFile, 'TextType', 'string', 'VariableNamingRule', 'preserve');
required = ["電極" "課題" "時間窓_秒" "テスト正解率"];
if ~all(ismember(required, string(results.Properties.VariableNames)))
    return
end
isMatch = results.("電極") == "all" & results.("課題") == condition & ...
    results.("時間窓_秒") == string(mat2str(timeWindowSec));
if any(isMatch)
    accuracy = results.("テスト正解率")(find(isMatch, 1, 'last'));
end
end

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline"}
%---
%[control:button:8a01]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a02]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a03]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a04]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a05]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a06]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a07]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
%[control:button:8a08]
%   data: {"label":"このセクションを実行","run":"Section"}
%---
