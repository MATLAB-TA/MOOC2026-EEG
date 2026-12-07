function init_env()
% Same as src/setup_eeglab, but without its path check (the worktree's
% external/ folders are symlinks, so which() returns the resolved path).
root = '/Users/taku/workspace/MATLABmooc_eeglab-wt/ica-demean-verify';
addpath(genpath(fullfile(root, 'src')));
eeg = '/Users/taku/workspace/MATLABmooc_eeglab/external/eeglab';
if ~startsWith(which('eeglab'), eeg)
    addpath(eeg); eeglab('nogui');
end
bio = '/Users/taku/workspace/MATLABmooc_eeglab/external/BioSig/biosig';
addpath(fullfile(bio, 't200_FileAccess'), fullfile(bio, 't250_ArtifactPreProcessingQualityControl'));
assert(~isempty(which('pop_iclabel')) && ~isempty(which('pop_eegfiltnew')));
end
