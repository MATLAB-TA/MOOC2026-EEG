# Redoing the analysis with a different ICA exclusion method (artifacts only removed vs Brain only)

Run on 2026-12-07. Same data, code base and indices as the [first report](README.md) (104 subjects, R03/R07/R11, LI, t_left/t_right, p_int, BH-FDR, window 0.5–2.5 s). **The only change is which ICs ICA removes.**

## Conclusions

- **Good-example subjects: S042 (left fist) and S007 (both fists) remain the top two.** With the new method, S007 became clearer: in β, both fists are contralateral and significant (t_left 8.2 / t_right 3.8). S042 stayed almost unchanged (μ LI 4.98 → 4.66 dB, β 4.22 → 4.31 dB).
- **New candidates: S093 and S029 (β contralateral in both fists).** S010 and S037 also made the top 10, but each is strongly contralateral in only one fist. **S106** passes the statistics (μ both fists p < 0.05) but is noisy to look at. **S001** has a small difference (μ q = 0.08, β q = 0.03).
- **The ipsilateral μ tendency in the all-subject average remains** (μ LI mean −0.40 → −0.44 dB, t(103) = −2.91). It does not depend on the IC exclusion method.
- **The negative correlation between the left and right fists (the per-subject C3/C4 bias) disappeared with the new method** (μ r = −0.27 → −0.02, β −0.51 → −0.11). This supports the earlier inference that keeping only Brain ICs adds a C3/C4 bias that does not depend on the fist.
- More subjects are contralaterally significant (μ FDR q < 0.05: 5 → 11; β 10 → 12). Ipsilaterally significant subjects also increased (μ 38 → 43). The total count of significant subjects rose in both directions.

## Settings

| Item | First run | This run |
|---|---|---|
| Band-pass | 1–40 Hz (FIR) | Same (initially planned 1–45 Hz, reverted by instruction) |
| CAR / PCA | Per-run CAR / PCA 63 | Same |
| ICA | runica extended, `'rndreset','no'` | Same, **once per subject** (no random re-runs) |
| IC exclusion | Keep only ICs whose max ICLabel class is Brain (median 13 kept) | **Remove only Eye, Muscle, Heart, Line Noise and Channel Noise ICs with probability ≥ 0.8; keep Brain and Other (median 59 kept, IQR 58–60)** |
| Comparison | — | From the same ICA, a Brain-only version was also computed |

- The Brain-only version reproduced the first run's results exactly (S001's ERSP differed by 0, and the mean LI, significance counts and rank were all identical). So the difference between the two methods comes only from the IC exclusion.
- Loading: BioSig by default. For the two subjects (S030, S051) where R11 has 63 channels, the app's WFDB event loading was used, as in the first run.
- The ERSP computation (Morlet [3 0.8], 8–30 Hz, baseline [−1500 −500] ms, pooled-baseline single-trial dB) is unchanged. Only the variables needed for the analysis were saved (no CSV output).
- Execution: 10 MATLAB `-batch` processes in parallel (`maxNumCompThreads(1)`, about 10 subjects each). About 150 s per subject, **22.5 minutes total for 104 subjects** (all succeeded, memory sufficient).

## Overall comparison

| | μ Brain only (first run) | μ artifacts only removed | β Brain only | β artifacts only removed |
|---|---|---|---|---|
| ICs kept (median) | 13 | 59 | 13 | 59 |
| All 4 points drop (ERD present) | 86 | 93 | 93 | 98 |
| Both fists contralateral in the average (L_left > 0 and L_right > 0) | 17 | 18 | 15 | 24 |
| LI > 0 | 38 | 34 | 53 | 48 |
| Interaction contralateral p < 0.05 / q < 0.05 | 10 / 5 | 15 / 11 | 20 / 10 | 19 / 12 |
| Interaction ipsilateral (one-sided p > 0.95) | 38 | 43 | 29 | 33 |
| Both fists p < 0.05 and q < 0.05 | S007, S106 | S007, S106 | S003, S049 | **S007, S029, S049, S093** |
| Mean LI (t(103)) | −0.40 (−2.73) | −0.44 (−2.91) | −0.01 (−0.09) | −0.12 (−0.89) |
| Correlation of L_left and L_right | −0.27 | −0.02 | −0.51 | −0.11 |

- The across-subject correlation of μ LI between the two methods is r = 0.83. The ranking does not fully change, but some subjects move a lot (S010: LI −0.47 → 2.51; S093: 0.54 → 1.97; S074: 5.26 → 3.16).
- All-subject average with artifacts only removed (0.5–2.5 s, dB): μ T1: C3 −2.52 / C4 −2.31, T2: C3 −2.02 / C4 −2.25. As before, both fists drop slightly more on the same side. The cause has not been examined.

![Lateralization of each subject (artifacts only removed)](figures_v2/scatter_contralaterality_artifactRemoval.png)

## Top candidates (artifacts only removed)

`rank_mu` is the rank by μ's min(t_left, t_right) (same definition as last time). The values in parentheses are from the Brain-only first run.

| Subject | rank_mu (previous) | μ LI dB | μ t_left / t_right | μ q_int | β LI dB | β t_left / t_right | β q_int | Visual check |
|---|---|---|---|---|---|---|---|---|
| **S042** | 3 (5) | 4.66 (4.98) | 6.3 / 1.6 | < 0.001 | 4.31 (4.22) | 9.2 / 1.2 | < 0.001 | Best. Left fist: C4 drops 4 dB more. Right fist: small difference |
| **S007** | 2 (1) | 2.15 (1.66) | 1.9 / 3.5 | 0.008 | 2.73 (2.12) | **8.2 / 3.8** | < 0.001 | Left fist C4 drops in β, right fist C3 drops in μ. Clearer than the first run |
| **S093** | 11 (14) | 1.97 (0.54) | 5.8 / 0.4 | 0.005 | 2.17 (0.15) | 5.3 / 2.6 | < 0.001 | Left fist μ C4 drops clearly. Right fist is small. New candidate |
| **S029** | 7 (7) | 1.81 (0.71) | 2.6 / 0.9 | 0.065 | 1.62 (1.35) | 3.1 / 2.7 | 0.002 | ERD is large (−6 to −8 dB). The left-right difference is small next to it |
| S106 | 1 (2) | 1.73 (2.30) | 2.5 / 2.0 | 0.019 | 0.45 (0.91) | 0.8 / 0.7 | 0.59 | Statistically both fists, but traces are noisy and hard to see |
| S001 | 5 (3) | 1.29 (1.25) | 1.0 / 2.3 | 0.076 | 0.97 (0.83) | −0.1 / 3.8 | 0.026 | Distributed with the app. The difference is small, about 0.6 dB |

- Other: S037 (rank 4; right fist μ t = 3.8, but β left fist is ipsilateral, t = −2.7), S010 (rank 8; left fist only, μ t = 6.4 / β t = 6.6; near 0 in the first run), S021 (rank 10; left fist mainly).
- Previous candidates S074 (μ q 0.36) and S090 (rank 21; left fist only) became weaker. S031 (right fist only, μ q 0.023) is about the same.

![S042](figures_v2/S042_C3_vs_C4.png)

![S007](figures_v2/S007_C3_vs_C4.png)

![S007 ERSP map](figures_v2/S007_student_ERSP_map.png)

- `figures_v2/S0xx_C3_vs_C4.png`: C3 (blue) and C4 (orange) overlaid (μ/β × left/right fist).
- `figures_v2/S0xx_student_ERSP_map.png`: the student's `Plot_ERSP_02.m`-style ERSP map (±5 dB, 8–30 Hz).
- `figures_v2/grand_average_C3_vs_C4_artifactRemoval.png`: all-subject average (N = 104).
- Shown for S042, S007, S093, S029, S106 and S001.

## Unverified items and caveats

- Because ICA was run once, ICA random-state stability is not checked (in the first run, S042, S007's β and S106 were stable over 3 runs; not checked for the new method).
- The threshold of 0.8 is the requested value. Other thresholds such as 0.5 and 0.9 were not compared. With 59 ICs kept, weakly artifactual ICs (Eye, Muscle at < 0.8) remain. The rise in subjects whose ERD is present in all 4 points (μ 86 → 93) and in significant subjects in both directions may partly reflect a stronger ERD from keeping more brain signal, and partly residual artifacts. They cannot be told apart.
- The window is fixed at 0.5–2.5 s, and the electrodes are C3/C4 only (the neighboring electrode group was not computed this time).
- The cause of the ipsilateral μ tendency was not examined. Not checked in the app.

## Files

- `ranking_v2.csv`: all 104 subjects, sorted by `rank_mu` with artifacts only removed. Columns with `brainV2_*` are this run's Brain-only values, `old_*` are the first run's values (`brainV2_*` and `old_*` match), `nKeptIC` is the number of ICs kept.
- `figures_v2/`: the figures above.
- `scripts/compare_v2.m`: comparison and ranking (calls `analyze_lateralization.m`). The batch script that computes the ERSP is based on the student's code, so it is not included, as before.
