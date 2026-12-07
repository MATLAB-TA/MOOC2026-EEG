# Search for subjects whose ERD clearly lateralizes by fist (EEGMMIDB actual movement)

Run on 2026-12-07. MATLAB R2026b, EEGLAB 2026.0.0 (ICLabel 1.7, dipfit 5.6). Data: PhysioNet EEGMMIDB, R03, R07 and R11 (actual movement; T1 = left fist, T2 = right fist), all 104 subjects (S088, S089, S092, S100 and S104 excluded).

> **Follow-up**: results of rerunning with the IC exclusion changed to "remove only artifact ICs with probability ≥ 0.8, keep Brain and Other" are in [README_v2.md](README_v2.md) (S042 and S007 still at the top, S093 and S029 newly added; the ipsilateral μ tendency remains).

## Conclusions

- **ERD occurs in almost everyone, but subjects whose ERD lateralizes clearly in both fists are rare.** Using the student's code unchanged, the post-cue 0.5–2.5 s average fell at all four points (C3/C4 × left/right fist) in 86 of 104 subjects for μ (8–13 Hz) and 93 for β (13–30 Hz). Subjects whose single trials showed significant contralaterality in both fists (each fist p < 0.05, plus interaction FDR q < 0.05) were **2 for μ (S007, S106) and 2 for β (S003, S049)**.
- **Recommended "good example" subjects** (top 5, details in the table below)
  1. **S042**: the left fist (T1) shows a strong drop at C4 across 8–30 Hz, and on the ERSP map the lateralization is the clearest by eye. The right fist (T2) has only a small difference (the drop at C3 lasts longer). The lateralization index (μ LI ≈ 5 dB, β LI ≈ 4 dB) was nearly the same in all 3 ICA runs and also without ICA.
  2. **S007**: β is contralateral in both fists in all 3 ICA runs (β LI 1.9–2.1 dB, p < 0.001). μ's left fist fluctuates with ICA.
  3. **S106**: μ is contralateral in both fists in all 3 runs (μ LI 2.1–2.5 dB, p < 0.001). However, the right-fist difference comes largely from C4 power rising after 2 s.
  4. **S001**: μ is contralateral in both fists in all 3 runs, also without ICA (μ LI 1.3–1.7 dB, p ≤ 0.01). The difference is small, about 0.6 dB per fist, so it is not obvious in a plot, but **it is in the app's distributed data (S001–S005)**.
  5. **S074**: μ LI is large (4.3–5.3 dB), but the left fist's C3 has many spike-like positive spikes (possible noise). Not suitable as a teaching example.
  - Clear for one fist only: **S090** (left fist, C4 drops; the effect weakens without ICA) and **S031** (right fist, C3 drops; holds up without ICA too).
- **The left-right difference disappears in the all-subject average because the direction varies by subject, and on average μ leans slightly ipsilateral.** μ LI (definition below) averaged −0.40 dB (t(103) = −2.73), with more subjects significant ipsilaterally (38, one-sided p < 0.05) than contralaterally (10). The same tendency appeared without ICA (−0.50 dB, t = −3.35), so it is not caused by ICA. For β the mean was about 0 (−0.01 dB).
- **The student's assessment ("ERD is clear, the left-right difference is not") is supported by the data.** The all-subject average is not suited to showing lateralization. To show lateralization, using individual data such as S042 (and S001, which the app can use) is more convincing.

## Method

### Running the student's code

- The student's `Calculate_ERSP_01.m` was copied to the scratchpad and made into a function that takes the subject range, output folder, and the random seed as arguments. The original file was not changed. Because distribution permission has not been confirmed, **the student's code (and the copies) are not included in this repository**.
- Changes from the original (analysis conditions — 1–40 Hz, CAR per run, no notch, Extended Infomax PCA 63, Brain-only, epochs [-2, 4] s, Morlet [3 0.8], 8–30 Hz, baseline [-1500 -500] ms — unchanged):
  1. Paths (input = `external/PhysioNet`; EEGLAB path set directly)
  2. `plugins/dipfit` → `plugins/dipfit5.6`
  3. **`pop_runica(..., 'rndreset', 'no')` added** (for the main run)
  4. `batch_summary` and the settings file renamed per process. The grand average was computed once, after all subjects, with the student's code (same procedure)
  5. **Added output only**: with the same `pop_newtimef` settings, single-trial band values for neighboring electrodes (FC3, CP3, C1, C5 / FC4, CP4, C2, C6) saved to a separate file (C3/C4 results unchanged)
- Split into 4 MATLAB `-batch` processes (2 threads each) run in parallel. About 70–220 s per subject.
- **Correction on `rndreset`**: in this EEGLAB's `runica`, `'rndreset','no'` means `rand('state', 0)`, **a fixed state that does not depend on `rng(randomSeed)`** (`runica.m` around line 816). The main run therefore has the ICA random state fixed at 0 (reproducible, but changing the seed does not change it). For the stability check, the student's original setting (`rndreset` default = time-of-day random state) was rerun twice (3 runs in total).
- **Subjects that failed to load (2: S030, S051)**: with the student's code, `pop_biosig` did not find the annotations in R11 and "extracted cues from the last EEG channel", which consumed one channel (63 channels), and the student's check `expected continuous 64-channel EEG` stopped. For these 2 subjects only, the loading step was replaced with the app's method (`pop_biosig(..., 'importevent','off','importannot','off')` + reading cues from `.edf.event` with `src/io/mooc_read_wfdb_events.m`), and they were rerun without changing the analysis conditions. As a check (`scripts/check_events.m`), in S001 (which loads normally), S030 and S051, the number of T1/T2 cues per run matched the BioSig reading exactly, and the latency was consistently 1 sample later than BioSig (6.25 ms; BioSig is 1 sample early). This is the same in normally loaded subjects, so it was judged negligible (the ERSP time step is about 30 ms). With this, all 104 subjects were analyzed (grand average N = 104; the student's figure had N = 103, so they probably lost one subject, which was not confirmed).

### Lateralization index

Mean of the post-cue **0.5–2.5 s** window (dB) of each subject's trial-averaged ERSP (`R(k).bandDb`; μ = 8–13 Hz, β = 13 Hz excluded–30 Hz).

| Index | Definition | Meaning |
|---|---|---|
| L_left | T1: C3 − C4 | > 0 means C4 (right hemisphere) drops more for the left fist |
| L_right | T2: C4 − C3 | > 0 means C3 (left hemisphere) drops more for the right fist |
| **LI** | L_left + L_right | Large when both fists are contralateral. Equivalently, the left-minus-right-fist difference of (C3 − C4). A per-subject, fist-independent C3/C4 bias cancels out |
| Lmin | min(L_left, L_right) | Positive only if both fists are contralateral |
| clLI | Same as LI, using averages over left (FC3, C3, CP3, C1, C5) and right (FC4, C4, CP4, C2, C6) electrode groups | Robustness check against neighboring electrodes. Correlation with LI r = 0.95 (μ), 0.94 (β) |

Statistics (single-trial values `singleEpochBandERSP_dB`, pooled-baseline dB): for each trial, d = window mean of C3 − window mean of C4.

- t_left / t_right: one-sample t of d over left-fist trials (expected > 0) and of −d over right-fist trials (expected > 0) (one-sided).
- t_int: Welch t of d(T1) vs d(T2) (interaction = test of LI; one-sided), and a permutation test shuffling fist labels 5000 times. Across 104 subjects, FDR-corrected with Benjamini–Hochberg (q_int).
- Ranking (`rank_mu` in `ranking.csv`): sorted by μ's **min(t_left, t_right)** (high only when both fists show a significant tendency).

## Top candidates

The top 5 by `rank_mu` (μ's min(t_left, t_right)) are S007, S106, S001, S074, S042. The recommendation order in the conclusions also takes the visual check and stability into account.

Each value is "main run (ICA state 0) [range over 3 ICA runs]". p_int is the interaction's one-sided p (main run). The "no ICA" column is a diagnostic: CAR only, same filter and same ERSP otherwise.

| Subject | μ LI (dB) | μ t_left / t_right | μ p_int | β LI (dB) | β t_left / t_right | β p_int | No ICA μ / β LI | Visual check |
|---|---|---|---|---|---|---|---|---|
| **S042** | 4.98 [4.75–5.09] | 6.4 / 1.4 | < 0.001 | 4.22 [4.22–4.33] | 10.2 / 0.7 | < 0.001 | 4.17 / 3.94 | Left fist very clear. Right fist weak |
| **S007** | 1.66 [1.04–1.79] | 1.9 / 3.1 | < 0.001 | 2.12 [1.92–2.12] | 6.6 / 1.5 | < 0.001 | 1.87 / 2.68 | Both fists in β. Traces are noisy |
| **S106** | 2.30 [2.14–2.47] | 3.5 / 1.9 | < 0.001 | 0.91 [0.91–1.13] | 0.9 / 2.8 | 0.005 | 1.61 / 0.34 | Right fist partly due to C4 rise |
| **S001** | 1.25 [1.25–1.73] | 2.3 / 1.6 | 0.006 | 0.83 [0.79–0.94] | 1.0 / 2.3 | 0.010 | 1.39 / 0.82 | Stable, but differences ~0.6 dB and not very visible |
| S074 | 5.26 [4.31–5.26] | 1.5 / 3.8 | 0.004 | 3.57 [3.16–3.57] | 0.3 / 1.1 | 0.18 | 3.92 / 3.92 | Spike-like noise on the left fist's C3 |
| S090 (left fist only) | 3.25 [2.55–3.25] | 6.6 / 0.4 | < 0.001 | 0.73 | 4.9 / −1.8 | 0.006 | 0.68 / −0.27 | Left fist clear. Weakens without ICA |
| S031 (right fist only) | 1.80 [1.24–1.80] | 0.7 / 3.8 | < 0.001 | 0.68 | −1.4 / 2.7 | 0.15 | 1.41 / 0.75 | Right fist clear (C3 drops 0.5–1.5 s) |

- ICA-run stability: for the 12 candidates (S001, S003, S006, S007, S031, S032, S042, S063, S074, S090, S103, S106), 2 extra random ICA runs were done. **S042, S001, S106, S007 (β), S031 and S074 stayed in the same direction and significant (p_int < 0.05) in all 3 runs.** S006 and S063 dropped to near 0 with a different ICA (μ LI 1.1 → 0.2–0.3), and S003 fluctuated around 0 in μ. The left fist's μ t of S007 and S090 swings with ICA (S007: −1.2 to 1.9).
- Number of Brain ICs kept: median 13 for all subjects (min 3). S042 has many (35–38); S106 (8–9) and S063 (5–8) have few.

### Figures

- `figures/S042_student_ERSP_map.png` etc.: student-style plots (`Plot_ERSP_02.m` with only paths and subjects changed) — ERSP maps (±5 dB) and μ/β traces (`*_student_mu_trace.png`, `*_student_beta_trace.png`). S042, S007, S106, S001, S074.
- `figures/S0xx_C3_vs_C4.png`: C3 (blue) and C4 (orange) overlaid in one panel for μ/β × left/right fist. Gray is the 0.5–2.5 s window used for the index.

![S042](figures/S042_C3_vs_C4.png)

![S042 ERSP map](figures/S042_student_ERSP_map.png)

## Overall trends

![Lateralization of each subject](figures/scatter_contralaterality_ICA.png)

Figure: x axis is the left fist's C3 − C4, y axis the right fist's C4 − C3. The green upper-right region means "contralateral in both fists". Red points are significant in both fists, circles are top candidates.

| | μ (8–13 Hz) | β (13–30 Hz) |
|---|---|---|
| Fell at all 4 points (ERD present) | 86 / 104 | 93 / 104 |
| Both fists contralateral in the average (L_left > 0 and L_right > 0) | 17 | 15 |
| LI > 0 | 38 | 53 |
| Interaction contralaterally significant (p < 0.05 / FDR q < 0.05) | 10 / 5 | 20 / 10 |
| Interaction ipsilaterally significant (one-sided p < 0.05) | 38 | 29 |
| Both fists p < 0.05 and q < 0.05 | 2 (S007, S106) | 2 (S003, S049) |
| Mean LI (t(103)) | −0.40 dB (−2.73) | −0.01 dB (−0.09) |
| Mean LI without ICA (t(103)) | −0.50 dB (−3.35) | −0.09 dB (−0.65) |

All-subject average (0.5–2.5 s, dB): μ is T1: C3 −2.56 / C4 −2.38, T2: C3 −2.16 / C4 −2.38; β is T1: C3 −2.32 / C4 −2.41, T2: C3 −2.05 / C4 −2.15. In μ, both fists drop slightly more on the **same side** (ipsilateral), with differences of 0.2 dB or less.

![Grand average C3 vs C4](figures/grand_average_C3_vs_C4.png)

Why the left-right difference fades in the all-subject average (facts and inferences kept separate):

1. **(Fact) The direction of lateralization varies by subject.** The SD of LI (μ 1.5 dB, β 1.0 dB) is several times the mean. Contralateral and ipsilateral subjects mix, so averaging cancels them out.
2. **(Fact) In μ, the group as a whole leans slightly ipsilateral.** It is significant even without ICA, so it is not caused by ICA component selection. **The cause is unconfirmed.** Possible reasons (unverified): the influence of the average reference (CAR), a large bilateral μ decrease, or effects of where the cue appears on the screen (left or right).
3. **(Fact) ICA (Brain only) adds a "fist-independent C3/C4 bias" per subject.** With ICA, the correlation across subjects between L_left and L_right was negative (μ −0.27, β −0.51), and without ICA it was nearly 0 (−0.04, −0.11). Which ICs are kept (median 13) changes the reconstructed C3 and C4 asymmetrically, so a subject-specific bias such as "C3 drops more for both fists" appears. Viewing only one fist (e.g. only T1 C3 vs C4) can make this bias look like lateralization or hide it. LI cancels it.
4. **(Fact) With 21–24 trials per fist, the SD of single-trial differences is large.** Even when individual subjects show a difference of about 1 dB, many are not significant.
5. (Reference) Without ICA, slightly more subjects were contralaterally significant (μ q < 0.05: 5 → 10; β 10 → 14). Keeping only Brain ICs may be removing some of the lateralization (unverified).

Notes for the reply to the student:
- "Not visualizing the left-right difference much" is reasonable for the all-subject average. If you show the difference, presenting individual data such as S042 (left fist) and S031 (right fist), noting that "there is individual variation", fits the data.
- In the student's code, `rng(randomSeed)` does not fix ICA. With `pop_runica(..., 'rndreset','no')` it becomes reproducible, but the state is then fixed at 0 and changing the seed has no effect (EEGLAB 2026.0.0's `runica`).
- In S030 and S051, `pop_biosig` fails to load the cues (it uses the last channel as cues and ends up with 63 channels). The student's figure (N = 103) is likely to have excluded those subjects.

## Implications for the practice app

- Of the candidates, **only S001 is in the app's distributed data (S001–S005)**. S001 is consistently contralateral in both fists, but by about 0.6 dB, which is hard to see in a plot.
- To use S042 (or S007, S106, S031) in the app, set `additionalSubjects = [42];` (e.g. `[7 31 42 106]`) in **section 4 of `setup.m`** and run that section; those subjects are downloaded from PhysioNet. The app code itself was not changed.
- The app's default settings (notch, 0.5–45 Hz, no average reference, FFT) differ from the student's code, so the same lateralization is not guaranteed. **This was not checked in the app.**

## Unverified items and caveats

- The ICA stability check covers only 12 candidates × 3 runs. The other 92 subjects were run only once (ICA state 0).
- The analysis window is fixed at 0.5–2.5 s. A different window (e.g. 0.5–1.5 s) may change the ranking. In S090 the left fist's C4 already drops before the cue (about −1 s), so the baseline period (−1.5 to −0.5 s) may be affected.
- The single-trial statistics use the student's pooled-baseline dB (`singleEpochBandERSP_dB`). This is not identical to the trial-averaged ERSP (`bandDb`) used for LI (e.g. S001's β left fist: LI is slightly negative while t is positive).
- Electrodes are only C3/C4 and neighbors (5 on each side). Lateralization at other locations (e.g. CP5/CP6) was not checked.
- The cause of the ipsilateral μ tendency was not examined.
- The no-ICA diagnostic used the WFDB loading for all subjects (latencies 1 sample later than BioSig).

## Files

- `ranking.csv`: all 104 subjects, sorted by `rank_mu`. Each fist and electrode's 0.5–2.5 s mean, L_left/L_right/LI/Lmin, t and p values, permutation p, FDR q, electrode-group LI, no-ICA LI and p, and for the 12 candidates the extra-ICA-run LI and p (`icaRun2_*`, `icaRun3_*`).
- `figures/`: the figures above. The no-ICA scatter and grand average are `*_noICA.png`.
- `scripts/`: scripts written for this analysis (`analyze_lateralization.m`: indices and statistics; `summary_figures.m`: scatter and overlay plots; `check_events.m`: BioSig vs WFDB cue comparison). The student's code and its copies (the batch version, the grand-average step and the plotting step) are not included. Intermediate files (per-subject .mat, about 1 GB) are in the scratchpad and not committed.
