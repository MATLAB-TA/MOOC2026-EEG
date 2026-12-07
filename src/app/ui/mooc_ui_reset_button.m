function [button, reset] = mooc_ui_reset_button(parent, controls, onReset)
%MOOC_UI_RESET_BUTTON 条件の入力欄を、最初の値に戻すボタン
%
%   いろいろ試した後で、入力欄を画面を開いたときの値に戻す。計算済みの
%   結果は消さない（結果は、次にボタンを押して計算し直したときに変わる）。
%     [button, reset] = mooc_ui_reset_button(parent, controls, onReset)
%       controls : 入力欄のセル配列。この関数を呼んだときの Value を覚える
%       onReset  : 戻した後に呼ぶ関数（表のチェックなど、Value 以外を戻す）
%       reset    : ボタンを押したのと同じことをする関数（テスト用）

arguments
    parent
    controls cell = {}
    onReset = []
end

defaults = cellfun(@(control) control.Value, controls, 'UniformOutput', false);
button = uibutton(parent, 'Text', '条件を最初の値に戻す', 'Tag', 'option', ...
    'Tooltip', '入力欄だけを戻します（計算した結果は消えません）', ...
    'ButtonPushedFcn', @(~, ~) resetControls());
reset = @resetControls;

    function resetControls()
        % Setting Value in code does not call ValueChangedFcn, so nothing
        % is recomputed here.
        for k = 1:numel(controls)
            controls{k}.Value = defaults{k};
        end
        if ~isempty(onReset)
            onReset();
        end
    end
end
