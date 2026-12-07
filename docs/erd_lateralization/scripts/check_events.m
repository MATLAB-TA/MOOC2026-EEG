function check_events(subs)
addpath('/Users/taku/workspace/MATLABmooc_eeglab/external/eeglab'); eeglab('nogui');
b='/Users/taku/workspace/MATLABmooc_eeglab/external/BioSig/biosig';
addpath(fullfile(b,'t200_FileAccess'),fullfile(b,'t250_ArtifactPreProcessingQualityControl'));
addpath('/Users/taku/workspace/MATLABmooc_eeglab-wt/erd-lateralization/src/io');
P='/Users/taku/workspace/MATLABmooc_eeglab/external/PhysioNet';
for s=subs
  for r=[3 7 11]
    f=fullfile(P,sprintf('S%03d',s),sprintf('S%03dR%02d.edf',s,r));
    A=pop_biosig(f); W=pop_biosig(f,'importevent','off','importannot','off');
    ev=mooc_read_wfdb_events([f '.event'],W.srate);
    ta={A.event.type}; ta=cellfun(@(x)num2str(x),ta,'uni',0);
    kA=ismember(ta,{'T0','T1','T2'}); la=[A.event(kA).latency];
    tw={ev.type}; lw=[ev.latency];
    nA=[sum(strcmp(ta,'T1')) sum(strcmp(ta,'T2'))]; nW=[sum(strcmp(tw,'T1')) sum(strcmp(tw,'T2'))];
    % match biosig T1/T2 latencies to nearest WFDB latency of same type
    dl=[];
    for t={'T1','T2'}
      a=la(strcmp(ta(kA),t{1})); w=lw(strcmp(tw,t{1}));
      for x=a, [~,i]=min(abs(w-x)); dl(end+1)=x-w(i); end %#ok<AGROW>
    end
    fprintf('S%03d R%02d biosig: nbchan=%d T1/T2=%d/%d (all events %d) | wfdb: nbchan=%d T1/T2=%d/%d pnts=%d | lat diff biosig-wfdb: %s\n', ...
      s,r,A.nbchan,nA,numel(A.event),W.nbchan,nW,W.pnts,mat2str(unique(dl)));
    if s~=subs(1) || true, fprintf('   wfdb first/last latency: %g / %g, types: %s\n',lw(1),lw(end),strjoin(unique(tw),',')); end
  end
end
end
