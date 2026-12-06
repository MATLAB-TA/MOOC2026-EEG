function summary_figures(numericRoot, csvFile, outDir, topSubjects)
% Figures for the lateralization report (not the student's code).
if ~isfolder(outDir), mkdir(outDir); end
T = readtable(csvFile);
sig = T.mu_q_int < 0.05 & T.mu_p_left < 0.05 & T.mu_p_right < 0.05;
sigb = T.beta_q_int < 0.05 & T.beta_p_left < 0.05 & T.beta_p_right < 0.05;

% 1) scatter: left-fist vs right-fist contralaterality
f = figure('Visible','off','Color','w','Position',[80 80 1100 500]);
tiledlayout(1,2,'TileSpacing','compact');
pairs = {'mu','8-13 Hz (\mu)',sig; 'beta','13-30 Hz (\beta)',sigb};
for p = 1:2
    nexttile; hold on;
    x = T.([pairs{p,1} '_Lleft']); y = T.([pairs{p,1} '_Lright']); s = pairs{p,3};
    lim = max(abs([x;y]))*1.1;
    patch([0 lim lim 0],[0 0 lim lim],[0.92 0.97 0.92],'EdgeColor','none');
    scatter(x(~s),y(~s),25,[0.55 0.55 0.55],'filled');
    scatter(x(s),y(s),40,[0.80 0.20 0.15],'filled');
    for i = find(s)'
        text(x(i)+lim*0.02,y(i),T.Subject{i},'FontSize',7);
    end
    for t = topSubjects(:)'
        i = find(strcmp(T.Subject,sprintf('S%03d',t)));
        if ~isempty(i), plot(x(i),y(i),'ko','MarkerSize',9,'LineWidth',1.2); end
    end
    xline(0,'k-'); yline(0,'k-');
    axis([-lim lim -lim lim]); axis square; grid on; box on;
    xlabel('Left fist (T1): C3 - C4 [dB]   (>0: C4 lower)');
    ylabel('Right fist (T2): C4 - C3 [dB]   (>0: C3 lower)');
    title(sprintf('%s   N=%d, red: significant both hands (n=%d)',pairs{p,2},height(T),sum(s)));
end
sgtitle('Contralateral ERD per subject (0.5-2.5 s). Green = contralateral for both fists');
exportgraphics(f,fullfile(outDir,'scatter_contralaterality.png'),'Resolution',150);
close(f);

% 2) per-subject band time courses, C3 vs C4 overlaid
for t = topSubjects(:)'
    sub = sprintf('S%03d',t);
    S = load(fullfile(numericRoot,sub,[sub '_ERSP_all_results.mat']),'R');
    overlayFigure(S.R, sub, fullfile(outDir,[sub '_C3_vs_C4.png']));
end
g = fullfile(numericRoot,'Grand_average','Grand_average_ERSP.mat');
if isfile(g)
    G = load(g,'G','N');
    overlayFigure(G.G, sprintf('Grand average (N=%d)',G.N), fullfile(outDir,'grand_average_C3_vs_C4.png'));
end
end

function overlayFigure(R, label, out)
f = figure('Visible','off','Color','w','Position',[80 80 1100 650]);
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
bn = {'8-13 Hz','13-30 Hz'};
cond = {'T1','T2'}; hand = {'left fist','right fist'};
for b = 1:2
    for k = 1:2
        nexttile; hold on;
        c3 = R(strcmp({R.condition},cond{k}) & strcmp({R.channel},'C3'));
        c4 = R(strcmp({R.condition},cond{k}) & strcmp({R.channel},'C4'));
        patch([500 2500 2500 500],[-20 -20 20 20],[0.95 0.95 0.95],'EdgeColor','none');
        plot(c3.times,c3.bandDb(b,:),'-','Color',[0.12 0.30 0.67],'LineWidth',1.6);
        plot(c4.times,c4.bandDb(b,:),'-','Color',[0.80 0.30 0.10],'LineWidth',1.6);
        xline(0,'--k'); yline(0,'--k');
        yl = max(3,ceil(max(abs([c3.bandDb(b,:) c4.bandDb(b,:)]))));
        ylim([-yl yl]); xlim([-2000 4000]); grid on; box on;
        xlabel('Time (ms)'); ylabel('Mean ERSP (dB)');
        title(sprintf('%s (%s), %s',cond{k},hand{k},bn{b}));
        if b==1 && k==1, legend({'','C3 (left hemisphere)','C4 (right hemisphere)'},'Location','southwest'); end
    end
end
sgtitle(sprintf('%s: C3 vs C4 band ERSP (grey = 0.5-2.5 s window)',label));
exportgraphics(f,out,'Resolution',150);
close(f);
end
