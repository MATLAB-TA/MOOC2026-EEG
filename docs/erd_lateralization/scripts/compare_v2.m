function compare_v2(v2Root, oldCsv, outCsv)
% Lateralization indices for the v2 run (1-40 Hz, one ICA, two IC policies)
% and comparison with the first run (Brain only, 1-40 Hz).
% Uses analyze_lateralization.m (same indices, same statistics).
pol = {'artifact','brain'};
T = cell(1,2);
for q = 1:2
    f = fullfile(v2Root,['lat_' pol{q} '.csv']);
    if isfile(f), T{q} = readtable(f);
    else, T{q} = analyze_lateralization(fullfile(v2Root,pol{q},'02_Numeric_results'),f); end
end
O = readtable(oldCsv);
sets = {'old (Brain only, 1-40)',O; 'v2 artifact-only removal',T{1}; 'v2 Brain only',T{2}};
fprintf('\n===== group summary =====\n');
for s = 1:3
    X = sets{s,2};
    fprintf('\n-- %s  N=%d\n',sets{s,1},height(X));
    if ismember('nBrainIC',X.Properties.VariableNames)
        fprintf('kept ICs median %g [IQR %g-%g]\n',median(X.nBrainIC),prctile(X.nBrainIC,25),prctile(X.nBrainIC,75));
    end
    for nm = {'mu','beta'}
        n = nm{1};
        erd = all([X.([n '_T1C3']) X.([n '_T1C4']) X.([n '_T2C3']) X.([n '_T2C4'])] < 0,2);
        both = X.([n '_p_left'])<.05 & X.([n '_p_right'])<.05 & X.([n '_q_int'])<.05;
        li = X.([n '_LI']);
        r = corrcoef(X.([n '_Lleft']),X.([n '_Lright']));
        fprintf('%s: ERD(all4<0)=%d  both-sig=%d [%s]  q_int<.05=%d  p_left<.05=%d p_right<.05=%d\n', ...
            n,sum(erd),sum(both),strjoin(X.Subject(both)',' '),sum(X.([n '_q_int'])<.05), ...
            sum(X.([n '_p_left'])<.05),sum(X.([n '_p_right'])<.05));
        fprintf('   LI mean %.2f (SD %.2f, t=%.2f)  LI>0: %d  r(Lleft,Lright)=%.2f\n', ...
            mean(li),std(li),mean(li)/(std(li)/sqrt(numel(li))),sum(li>0),r(1,2));
        fprintf('   mean ERSP T1C3 %.2f T1C4 %.2f T2C3 %.2f T2C4 %.2f\n',mean(X.([n '_T1C3'])), ...
            mean(X.([n '_T1C4'])),mean(X.([n '_T2C3'])),mean(X.([n '_T2C4'])));
    end
end
% ranking table (new method primary)
A = T{1}; B = T{2};
A.score_mu_min_t = min(A.mu_t_left,A.mu_t_right);
A.score_beta_min_t = min(A.beta_t_left,A.beta_t_right);
[~,ix] = sort(A.score_mu_min_t,'descend'); A = A(ix,:);
A = addvars(A,(1:height(A))','Before',1,'NewVariableNames','rank_mu');
keep = {'rank_mu','Subject','score_mu_min_t','score_beta_min_t','nT1','nT2','nBrainIC'};
for n = {'mu','beta'}
    keep = [keep strcat(n{1},{'_T1C3','_T1C4','_T2C3','_T2C4','_Lleft','_Lright','_LI', ...
        '_t_left','_p_left','_t_right','_p_right','_t_int','_p_int','_pperm_int','_q_int'})]; %#ok<AGROW>
end
A = A(:,keep);
A = renamevars(A,'nBrainIC','nKeptIC');
[~,ib] = ismember(A.Subject,B.Subject); [~,io] = ismember(A.Subject,O.Subject);
B.score_mu_min_t = min(B.mu_t_left,B.mu_t_right);
O.score_mu_min_t = min(O.mu_t_left,O.mu_t_right);
rb = rank_(-B.score_mu_min_t); ro = rank_(-O.score_mu_min_t);
A.brainV2_nKeptIC = B.nBrainIC(ib);
A.brainV2_rank_mu = rb(ib);
A.old_rank_mu = ro(io);
for n = {'mu','beta'}
    for f = {'_LI','_t_left','_t_right','_p_int','_q_int'}
        A.(['brainV2_' n{1} f{1}]) = B.([n{1} f{1}])(ib);
        A.(['old_' n{1} f{1}]) = O.([n{1} f{1}])(io);
    end
end
writetable(A,outCsv);
fprintf('\n===== top 15 (v2 artifact-only, by min(t_left,t_right) mu) =====\n');
disp(A(1:15,{'rank_mu','Subject','score_mu_min_t','mu_LI','mu_q_int','beta_LI','beta_q_int','brainV2_rank_mu','old_rank_mu','nKeptIC','brainV2_nKeptIC'}));
fprintf('\n===== previous candidates =====\n');
for s = {'S042','S007','S106','S001','S074','S090','S031'}
    i = find(strcmp(A.Subject,s{1}));
    fprintf('%s: rank new %d / brainV2 %g / old %g | muLI new %.2f brainV2 %.2f old %.2f | mu t L/R new %.2f/%.2f | q_int new %.3g | betaLI new %.2f old %.2f\n', ...
        s{1},A.rank_mu(i),A.brainV2_rank_mu(i),A.old_rank_mu(i),A.mu_LI(i),A.brainV2_mu_LI(i), ...
        A.old_mu_LI(i),A.mu_t_left(i),A.mu_t_right(i),A.mu_q_int(i),A.beta_LI(i),A.old_beta_LI(i));
end
fprintf('\nCorr of mu LI across subjects: new vs old %.2f, brainV2 vs old %.2f, new vs brainV2 %.2f\n', ...
    corr_(A.mu_LI,A.old_mu_LI),corr_(A.brainV2_mu_LI,A.old_mu_LI),corr_(A.mu_LI,A.brainV2_mu_LI));
end
function r = corr_(a,b), c = corrcoef(a,b); r = c(1,2); end
function r = rank_(x), [~,i] = sort(x); r = zeros(size(x)); r(i) = 1:numel(x); end
