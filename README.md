<<<<<<< HEAD
# Cortical thickness of the inferior frontal and angular gyri across pregnancy and the postpartum period: a single-participant pipeline

This repository documents how cortical thickness was processed and analysed for one participant scanned 27 times between pre-conception and two years postpartum. It contains the processing specifications, the statistical specifications, the figure specifications, the analysis code and a condensed log of the decisions made during the work.

**Data:** OpenNeuro dataset `ds005299` (Maternal Brain Project pilot, participant `sub-01`, sessions `ses-01` to `ses-27`). The data are not included here. Download them from OpenNeuro.

**Pipeline:** FreeSurfer 7.4.1 `recon-all` with one documented correction (white-matter ventricle removal), Destrieux (`aparc.a2009s`) regions of interest, and bilateral mean cortical thickness per session.

**Statistics:** linear models of thickness on time period (pre-conception, three trimesters, two postpartum blocks), fitted with `nlme::gls` using a continuous-time AR(1) error structure over scan days (REML). There are no random effects, because one participant cannot support a random subject intercept. The models are therefore linear regressions with correlated errors, not multilevel mixed-effects models in the strict sense.

## Read this before using the results

- **One participant.** Every result describes this person's change over time. Nothing here estimates a population effect.
- **Quality control was uneven.** Sessions 01 to 05 were reviewed visually, but several checks used static renders (headless FreeView screenshots) rather than the interactive viewer. Sessions 06 to 27 have only automated checks (Euler number and ventricle count). The superior sagittal sinus was never corrected or checked in the brainmask, and session 01 kept it.
- **A manual correction is part of the pipeline.** White-matter voxels inside the lateral and third/fourth ventricle labels were set to zero before the white surface was built. This is not part of default `recon-all`. See `docs/PIPELINE.md`.
- **Age is an assumption.** Age was supplied as 38 years at `ses-01`. Age in later sessions is derived from scan dates.
- **Sex and hormones are not in the models.** Sex is constant for this participant. Hormone measurements were missing for many sessions and were collinear with pregnancy stage, so they were not used.
- **Some analysis steps were run as inline commands** (awk, Python heredocs) and are not saved as files in `code/`. Those steps are described in the docs so they can be reproduced, but they are not runnable as delivered. See "Known gaps" below.

## Repository layout

| Path | Contents |
|---|---|
| `docs/PIPELINE.md` | FreeSurfer stages, the ventricle correction, quality control, and ROI extraction |
| `docs/STATISTICS.md` | Model specifications, multiple-comparison families, effect sizes, percent change and recovery |
| `docs/VISUALIZATION.md` | Figure specifications and the script that produces each one |
| `docs/PROMPT_LOG.md` | Condensed log of the requests and decisions made during the analysis |
| `code/freesurfer/*.sbatch` | Slurm job scripts for each `recon-all` stage and the ventricle correction |
| `code/R/*.R` | Mixed-model, effect-size and figure scripts |

## Requirements

- FreeSurfer 7.4.1, with a valid license file
- R 4.5.0 with `nlme` (the versions used for the analysis)
- Python 3.12 with `pandas` 2.2.3 and `matplotlib` 3.10.0
- An HPC cluster with Slurm and environment modules (the job scripts use `module load`)

Replace the placeholders `/path/to/project`, `/path/to/ds005299` and `/path/to/license.txt` in the scripts with your own paths before running them.

## How to reproduce

1. Download `ds005299` from OpenNeuro. Use the T1-weighted file `sub-01/ses-XX/anat/sub-01_ses-XX_T1w.nii.gz` and the `participants.tsv` file.
2. Run `recon-all` for each session with the stage scripts in `code/freesurfer/`, in the order described in `docs/PIPELINE.md`, including the ventricle correction.
3. Build the per-session bilateral thickness table (`roi_mean_thickness_per_session.csv`) from each session's `stats/lh.aparc.a2009s.stats` and `stats/rh.aparc.a2009s.stats`, using the four Destrieux labels listed in `docs/PIPELINE.md`. Average left and right. This step is not saved as a script (see "Known gaps").
4. Run the R scripts in `code/R/`. The period models, the postpartum models, the effect sizes and the two model figures read that table and `participants.tsv`.
5. Compare the results with `docs/STATISTICS.md` and the figure specifications in `docs/VISUALIZATION.md`.

## Known gaps

- The Python and awk steps (per-session tables, time-group averages, beta and percent-change tables, line and bar graphs, and the recovery table) were run inline and are not saved as files. Their exact logic is in `docs/STATISTICS.md` and `docs/VISUALIZATION.md`.
- The ROI-extraction step from the stats files (step 3 above) is not saved as a script.
- Subject-specific file paths, Slurm account settings and the HPC module names may need changing for other clusters.

## Citation and disclosure

The analysis was carried out with AI-assisted tooling (Wanda, on CyberBench-Neuro). Every number was produced by the code listed here, and the decisions were made by the author. The FreeSurfer, nlme and Destrieux references should be cited from the original publications.
=======
# maternal_brain_project_wanda_preprocessing
>>>>>>> 26127d4b54274d71079c0322003d05501e535917
