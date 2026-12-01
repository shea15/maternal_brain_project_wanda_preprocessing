# Processing pipeline: FreeSurfer 7.4.1 with a ventricle correction

## 1. Input data

- Dataset: OpenNeuro `ds005299`, participant `sub-01`, sessions `ses-01` to `ses-27`.
- Image: one T1-weighted MPRAGE per session, Siemens Prisma, 3 T.
- Voxel size is 0.8 x 0.797 x 0.797 mm, matrix 208 x 320 x 320 (ses-01).
- Scan dates and session metadata are in `participants.tsv`. The file uses CRLF line endings.
- Pre-conception sessions are ses-01 to ses-04. Trimesters are ses-05 to ses-08 (first), ses-09 to ses-14 (second) and ses-15 to ses-19 (third). Postpartum block 5 is ses-20 to ses-25, and block 6 is ses-26 to ses-27.

## 2. Software

- FreeSurfer 7.4.1 (`recon-all`), with a license file.
- Headless FreeView (`xvfb-run freeview -ss ...`) for static QC renders.
- Slurm, one job per session (or per array task).

## 3. Stages, in run order

Each session follows the same order. Sessions 02 to 05 were run first with `-all` and then corrected (see section 5). Sessions 06 to 27 used the correction in the order below from the start.

| Step | Command | Output used downstream |
|---|---|---|
| 1 | `recon-all -s <subj> -i <T1> -autorecon1` | `mri/brainmask.mgz`, `mri/T1.mgz` |
| 2 | `recon-all -s <subj> -autorecon2-volonly` | `mri/aseg.presurf.mgz`, `mri/wm.mgz`, `mri/filled.mgz` |
| 3 | Ventricle correction on `wm.mgz` (section 4) | `mri/wm.mgz` (corrected), `mri/wm.mgz.preEdit` (original) |
| 4 | `recon-all -s <subj> -autorecon2-wm` | `surf/lh.white.preaparc`, `surf/rh.white.preaparc`, `surf/?h.orig` |
| 5 | `recon-all -s <subj> -autorecon3` | `surf/?h.pial`, `surf/?h.thickness`, `label/?h.aparc.a2009s.annot`, `stats/?h.aparc.a2009s.stats` |

Stage 2 contains the volume work: EM registration, CA normalisation, subcortical segmentation, corpus callosum, intensity normalisation, mask and white-matter segmentation, and fill. Stage 4 contains the surface work: tessellation, topology correction and white-surface placement. Stage 5 contains inflation, spherical registration, parcellation, pial placement, thickness and statistics.

## 4. Ventricle correction (not part of default `recon-all`)

### Why

In session 01, `wm.mgz` covered the lateral ventricles. The white surface was built from this mask, so ventricle tissue was treated as white matter. Visual review of `wm.mgz` against `brain.mgz` (FreeView) showed the problem. The subcortical labels in `aseg.presurf.mgz` were correct, so the error came from the white-matter mask rather than the segmentation.

### What

Voxels labelled as ventricle in `aseg.presurf.mgz` are set to zero in `wm.mgz`. The labels are:

| Label | Name |
|---|---|
| 4 | Left-Lateral-Ventricle |
| 5 | Left-Inf-Lat-Vent |
| 14 | 3rd-Ventricle |
| 15 | 4th-Ventricle |
| 43 | Right-Lateral-Ventricle |
| 44 | Right-Inf-Lat-Vent |

### How

```bash
cp -p wm.mgz wm.mgz.preEdit
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --inv --o keep.mgz
mri_mask wm.mgz keep.mgz wm_fixed.mgz
cp wm_fixed.mgz wm.mgz
recon-all -s <subj> -autorecon2-wm
```

Full scripts: `code/freesurfer/run_wm_fix_ses02_05.sbatch` and `code/freesurfer/run_batch_ses06_27.sbatch`.

### Check

After the correction, the count of white-matter voxels inside the six ventricle labels should be zero. The check is:

```bash
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --o vent.mgz
mri_binarize --i wm.mgz --min 1 --o wmb.mgz
mri_mask wmb.mgz vent.mgz wmv.mgz
mri_segstats --seg wmv.mgz --excludeid 0 --sum wmv.txt
```

### Results of the check

| Session(s) | White-matter voxels inside ventricle labels, before correction | After correction |
|---|---|---|
| ses-01 | 8,624 (lateral labels 4 and 43 only; the six-label count was not recorded) | 0 |
| ses-02 | 8,437 | 0 |
| ses-03 | 8,136 | 0 |
| ses-04 | 8,073 | 0 |
| ses-05 | 8,278 | 0 |
| ses-06 to ses-27 | 7,772 to 9,503 (per session) | 0 (all sessions) |

### Effect on the results

Because the correction changes the white surface, the pial surface, thickness and Destrieux statistics all change too. For sessions 02 to 05, the change was measured by comparing the values before and after `-autorecon3` was rerun. Gray-matter volume in the IFG and angular gyrus regions changed by up to about 20% in a few regions (for example right IFG pars opercularis in session 03, −736 mm³). Mean thickness changed by up to about 0.12 mm. Changes were not in a single direction across sessions. The pre-fix values are kept in `roi_thickness_destrieux_all_sessions_before_autorecon3.csv` and in each session's `preautorecon3_backup/` folder.

### Limitations

- This is a manual, label-based edit, not a validated method. Alternatives such as control points (`-autorecon2-cp`) were not tried.
- The correction may remove some ventricle-adjacent white matter as well as the intended ventricle voxels.
- It was applied identically to every session.

## 5. Corrections and reruns by session

| Session(s) | What was done |
|---|---|
| ses-01 | Stages 1 to 5 run. QC1 (skull strip) kept the superior sagittal sinus in the brainmask, and the original was kept. QC2 (white matter) failed on the ventricles, so the correction was applied and stage 4 rerun. QC2 re-check passed. QC3 (white surface) passed on static renders. QC4 (pial) accepted by the author. |
| ses-02 to ses-05 | Run with `-all` and no QC pauses. An automated check flagged ventricle voxels (table above). The correction was applied and stage 4 rerun. Stage 5 was rerun afterwards, and the new values were compared with the old ones. QC4 was checked on static renders (posterior and anterior coronal slices) and accepted by the author. Euler numbers were 2 for all eight surfaces. |
| ses-06 to ses-27 | Run in one job array, with the correction applied before stage 4. Automated checks only: ventricle count (0 after correction) and Euler number (2 for all 44 surfaces). No visual QC. The author accepted these limitations for the project. |

## 6. Quality control summary

- **Skull strip (QC1):** the superior sagittal sinus remains in the brainmask for session 01. Four automatic SynthStrip re-strips (border 1, 0, −1 and −2 mm, and a no-CSF variant) were generated and rejected by visual review. Their files were deleted. Sessions 02 to 27 were not checked for sinus inclusion.
- **White matter (QC2):** ventricle correction (section 4).
- **White surface (QC3):** Euler number 2 for both hemispheres of every session. Visual review for session 01 only, on static renders.
- **Pial surface (QC4):** visual review for sessions 01 to 05 on static renders. Automated only for sessions 06 to 27.
- **Topology:** Euler number 2 for all surfaces (sessions 01 to 27), meaning zero holes.

## 7. ROI definitions and thickness extraction

- **Atlas:** FreeSurfer's Destrieux parcellation (`aparc.a2009s`), computed on each subject's own surface. No registration to a template was used for the ROIs.
- **Labels used (per hemisphere, `stats/<h>.aparc.a2009s.stats`):**
  - `G_front_inf-Opercular` (IFG, pars opercularis)
  - `G_front_inf-Triangul` (IFG, pars triangularis)
  - `G_front_inf-Orbital` (IFG, pars orbitalis)
  - `G_pariet_inf-Angular` (angular gyrus)
- **Thickness:** the `ThickAvg` (mean thickness, mm) column of each label's row in the stats file. Values are vertex-averaged over the label.
- **Bilateral value:** the simple arithmetic mean of left and right for each ROI and session. This is `roi_mean_thickness_per_session.csv`.
- **Corrections to labels:** none. The Destrieux labels were checked against the colour lookup table and the stats file. An overlay was rendered (`atlas_destrieux_coronal_*.png`), but the anatomical fit was not reviewed in detail.

## 8. Known limitations of the processing

- The Destrieux boundaries are FreeSurfer's, not checked against any external IFG definition. Other definitions (Desikan–Killiany `pars*`, or cytoarchitectonic) would give different regions.
- Mean thickness is a label average, so it can change when a label boundary moves even if the cortex does not.
- The brainmask sinus issue (session 01) and the unreviewed sessions 06 to 27 can affect midline and any other region close to the superior sagittal sinus.
- Reruns of stage 5 for sessions 02 to 05 changed the values, so values for any session should be taken from its final `stats/` files, not from earlier outputs.
