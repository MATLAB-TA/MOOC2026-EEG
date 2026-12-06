function T = analyze_lateralization(numericRoot, outCsv, win, nPerm)
% Per-subject lateralization of ERSP (student's pipeline output).
% win: analysis window [ms] (default [500 2500]).
% Indices (dB, mean over window, from the trial-averaged ERSP bandDb):
%   L_left  = T1:C3 - T1:C4   (>0: left fist -> right hemisphere C4 lower)
%   L_right = T2:C4 - T2:C3   (>0: right fist -> left hemisphere C3 lower)
%   LI      = L_left + L_right  (both hands contralateral -> large)
%   Lmin    = min(L_left, L_right) (weaker hand; >0 only if BOTH contralateral)
% Single-trial statistics (singleEpochBandERSP_dB, pooled baseline dB):
%   per trial d = mean_win(C3) - mean_win(C4)
%   t_left  : one-sample t of d over T1 trials (expected >0)
%   t_right : one-sample t of -d over T2 trials (expected >0)
%   t_int   : Welch t of d(T1) vs d(T2) (expected d(T1) > d(T2)), with
%             a one-sided permutation p (labels shuffled, nPerm times).
% Cluster version (robustness): left = mean(FC3,C3,CP3,C1,C5),
%   right = mean(FC4,C4,CP4,C2,C6) of the trial-averaged band dB.
if nargin < 3 || isempty(win), win = [500 2500]; end
if nargin < 4 || isempty(nPerm), nPerm = 5000; end
d = dir(fullfile(numericRoot,'S*'));
d = d([d.isdir]);
bands = {'mu',1;'beta',2};
rows = {};
rs = RandStream('mt19937ar','Seed',1);
for i = 1:numel(d)
    sub = d(i).name;
    f = fullfile(numericRoot,sub,[sub '_ERSP_all_results.mat']);
    if ~isfile(f), continue; end
    S = load(f,'R','keptComponents','trialCounts');
    R = S.R;
    tm = R(1).times(:)';
    w = tm >= win(1) & tm <= win(2);
    fx = fullfile(numericRoot,sub,[sub '_extra_channels.mat']);
    X = [];
    if isfile(fx), X = load(fx); X = X.X; end
    row = struct('Subject',sub,'nT1',S.trialCounts(1),'nT2',S.trialCounts(2), ...
        'nBrainIC',numel(S.keptComponents));
    for bb = 1:2
        b = bands{bb,2}; nm = bands{bb,1};
        m = zeros(1,4);
        for k = 1:4, m(k) = mean(R(k).bandDb(b,w)); end   % T1C3 T1C4 T2C3 T2C4
        Lleft = m(1)-m(2); Lright = m(4)-m(3);
        dT1 = squeeze(mean(R(1).singleEpochBandERSP_dB(w,:,b),1) - ...
                      mean(R(2).singleEpochBandERSP_dB(w,:,b),1));
        dT2 = squeeze(mean(R(3).singleEpochBandERSP_dB(w,:,b),1) - ...
                      mean(R(4).singleEpochBandERSP_dB(w,:,b),1));
        [tl,pl] = t1(dT1(:)); [tr,pr] = t1(-dT2(:));
        [ti,pi_] = welch(dT1(:),dT2(:));
        allD = [dT1(:);dT2(:)]; n1 = numel(dT1);
        obs = mean(dT1)-mean(dT2); cnt = 0;
        for p = 1:nPerm
            ix = randperm(rs,numel(allD));
            cnt = cnt + (mean(allD(ix(1:n1)))-mean(allD(ix(n1+1:end))) >= obs);
        end
        pperm = (cnt+1)/(nPerm+1);
        row.([nm '_T1C3']) = m(1); row.([nm '_T1C4']) = m(2);
        row.([nm '_T2C3']) = m(3); row.([nm '_T2C4']) = m(4);
        row.([nm '_Lleft']) = Lleft; row.([nm '_Lright']) = Lright;
        row.([nm '_LI']) = Lleft+Lright; row.([nm '_Lmin']) = min(Lleft,Lright);
        row.([nm '_t_left']) = tl; row.([nm '_p_left']) = pl;
        row.([nm '_t_right']) = tr; row.([nm '_p_right']) = pr;
        row.([nm '_t_int']) = ti; row.([nm '_p_int']) = pi_;
        row.([nm '_pperm_int']) = pperm;
        % cluster
        if ~isempty(X)
            cl = nan(1,4);
            sides = {{'FC3','C3','CP3','C1','C5'},{'FC4','C4','CP4','C2','C6'}};
            for k = 1:2
                cond = sprintf('T%d',k);
                for s = 1:2
                    v = [];
                    for ch = sides{s}
                        if any(strcmp(ch{1},{'C3','C4'}))
                            q = R(strcmp({R.condition},cond) & strcmp({R.channel},ch{1}));
                        else
                            q = X(strcmp({X.condition},cond) & strcmp({X.channel},ch{1}));
                        end
                        if ~isempty(q), v(end+1) = mean(q.bandDb(b,w)); end %#ok<AGROW>
                    end
                    cl((k-1)*2+s) = mean(v);
                end
            end
            row.([nm '_clLleft']) = cl(1)-cl(2);
            row.([nm '_clLright']) = cl(4)-cl(3);
            row.([nm '_clLI']) = (cl(1)-cl(2))+(cl(4)-cl(3));
        else
            row.([nm '_clLleft']) = NaN; row.([nm '_clLright']) = NaN; row.([nm '_clLI']) = NaN;
        end
    end
    rows{end+1} = row; %#ok<AGROW>
end
T = struct2table([rows{:}]);
for nm = {'mu','beta'}
    T.([nm{1} '_q_int']) = bh(T.([nm{1} '_p_int']));
end
if nargin >= 2 && ~isempty(outCsv), writetable(T,outCsv); end
end

function [t,p] = t1(x)
n = numel(x); t = mean(x)/(std(x)/sqrt(n));
p = 1 - tcdf_(t,n-1);              % one-sided (expected > 0)
end
function [t,p] = welch(a,b)
va = var(a)/numel(a); vb = var(b)/numel(b);
t = (mean(a)-mean(b))/sqrt(va+vb);
df = (va+vb)^2/(va^2/(numel(a)-1)+vb^2/(numel(b)-1));
p = 1 - tcdf_(t,df);               % one-sided
end
function c = tcdf_(t,v)
x = v./(v+t.^2);
c = 0.5*betainc(x,v/2,0.5);
if t > 0, c = 1-c; end
end
function q = bh(p)
[ps,ix] = sort(p); n = numel(p);
qs = ps.*n./(1:n)'; qs = flipud(cummin(flipud(qs))); qs = min(qs,1);
q = nan(size(p)); q(ix) = qs;
end
