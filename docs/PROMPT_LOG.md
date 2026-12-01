# Prompt and decision log

This is a condensed record of the requests made during the analysis and the decisions taken. Exact tool output, retries, viewer problems and credentials are omitted. Paths and identifiers are replaced by placeholders.

## Phase 1: ROI space and atlas choice

1. **Request:** the ROI masks (IFG and angular gyrus) were made in MNI space, and the author wanted them in the subject's space. Find an OASIS-30 atlas to map them with nearest-neighbour interpolation.
   **Outcome:** no OASIS-30 atlas with IFG or angular labels was found on shared storage. The OASIS-30 template contains tissue classes and brain masks only. Labelled AAL116 (MNI152NLin2009cAsym) was identified as the closest option.
2. **Request:** redo the ROIs using the OASIS-normalised image and an OASIS atlas.
   **Outcome:** no OASIS-space labelled atlas was available. Options were a new MNI-to-OASIS registration (not run without approval) or native-space ROIs from the existing transforms.
3. **Request:** what is the pathway from T1 images to cortical thickness in these two ROIs?
   **Outcome:** a FreeSurfer surface route was recommended, with the ANTs volumetric route as an alternative. The surface route measures thickness on the cortex and labels regions on each subject's own surface, so no atlas registration is needed.
4. **Request:** what does N4 bias correction do, and is it needed?
   **Outcome:** explained. The ANTs cortical-thickness run already includes N4, and `recon-all` does its own intensity correction.
5. **Request:** what are the disadvantages of the ANTs route?
   **Outcome:** thickness on a voxel grid rather than the surface, an extra atlas registration, compounding warp errors, template dependence and longer run time.

## Phase 2: FreeSurfer processing and QC, session 01

6. **Request:** complete the FreeSurfer pathway for sub-01, ses-01 (not all sessions).
   **Choices made:** standard workflow with QC pauses; FreeSurfer 7.4.1.
7. **QC1 (skull strip):** the superior sagittal sinus is included in the brainmask.
   **Decision:** manual paint was requested, but the embedded viewer could not edit. Four automatic SynthStrip re-strips (border 1, 0, −1 and −2 mm, and a no-CSF variant) were generated and reviewed. None was accepted, so the original brainmask was kept. Rejected candidates were deleted later.
8. **Request:** continue to the next step.
   **Outcome:** `-autorecon2-volonly` ran. This step is the volume work (segmentation and fill).
9. **QC2 (white matter):** the mask covers the lateral ventricles and should not. Asked for the cause.
   **Finding:** aseg labels were correct, so the error was in `wm.mgz`. The white-matter voxels inside ventricle labels were counted: 8,624 for lateral labels.
   **Decision:** zero the ventricle labels in `wm.mgz` (backup kept as `wm.mgz.preEdit`), then rerun `-autorecon2-wm`.
   **Outcome:** no white-matter voxels inside the ventricle labels after correction. QC2 re-check accepted.
10. **QC3 (white surface):** Euler number 2 for both hemispheres. Accepted on static coronal renders, because the embedded viewer could not display surfaces.
11. **QC4 (pial surface):** rendered posterior and anterior coronal slices. Accepted.
12. **ROI definition:** asked whether to use Destrieux or Desikan–Killiany. **Decision:** Destrieux (`aparc.a2009s`). Label IDs and voxel counts were checked against the lookup table.
13. **Deliverable:** per-ROI Destrieux thickness table for ses-01, and a methods document.

## Phase 3: Remaining sessions

14. **Request:** run recon-all for ses-02 to ses-05 without QC, because the process is the same.
    **Outcome:** runs finished, and the ventricle check flagged the same white-matter problem in every session (8,073 to 8,437 voxels).
15. **Request:** apply the ventricle fix to sessions 2 to 5.
    **Outcome:** fix applied, `-autorecon2-wm` rerun, and the post-fix count was 0 for all four.
16. **Request:** after the fix, were the gray-matter values for each ROI affected?
    **Decision:** `-autorecon3` was rerun for sessions 2 to 5 so that values reflect the corrected white surface. The pre-rerun CSV and stats were kept. Gray-matter volume changed by up to about 21% in a few regions.
17. **Request:** check the new surfaces.
    **Outcome:** Euler number 2 for all eight surfaces. Rendered QC4 images were accepted.
18. **Request:** run ses-06 to ses-27 with the ventricle zeroing applied in the same run, and with no visual QC.
    **Decision:** accepted limitations: the superior sagittal sinus was not checked, and there was no visual QC for these sessions.
    **Outcome:** all 22 sessions finished. Post-fix counts were 0 and Euler numbers were 2.

## Phase 4: Derived tables and figures

19. Per-session bilateral table (all 27 sessions), per-session means, and time-group averages (ses-01 to 04, 05 to 08, 09 to 14, 15 to 19, 20 to 25, 26 to 27).
20. Line graph of per-session values, one line per ROI.
21. Line graph of time-group means. **Requests:** remove gridlines, and place the legend below the graph.
22. Bar graphs of the maximum percent decrease and of postpartum recovery. **Request:** the error bars were clipped, so the y-axis was rescaled.

## Phase 5: Statistics

23. **Covariates:** age was supplied as 38 years at ses-01. Sex was not modelled, because it is constant for one participant. Hormones were **excluded** on the author's instruction. Mood was the POMS total score.
24. **Model choice:** a fixed-effects model with session time and an AR(1) error term, since a random subject term cannot be estimated for one participant.
25. **Period model with covariates** (age and POMS). Question: is there a significant change in each ROI for each trimester vs pre-conception?
    **Outcome:** no trimester effect survived correction.
26. **Period model without covariates.**
    **Outcome:** IFG pars opercularis showed significant decreases in T2 and T3 vs Pre after Holm correction (across 12 contrasts).
27. **Postpartum model with covariates** (Post5 and Post6 vs pre and vs T3; recovery of the pregnancy drop).
    **Outcome:** Post6 could not be estimated, because POMS is missing for ses-26 and ses-27. Recovery was not interpretable except for the IFG pars opercularis, where it was not significant.
28. **Postpartum model without covariates** (all 27 sessions).
    **Outcome:** IFG pars triangularis showed a significant postpartum increase above pre-conception (Post5 vs Pre, +0.091 mm, Holm p = 0.019).
29. **Effect sizes:** Cohen's d, using the SD of the bilateral thickness across sessions.
30. **Beta tables:** four tables (period and postpartum, each with and without covariates).
31. **Maximum percent decrease in thickness during pregnancy vs pre-conception.** Model-based maximum: IFG pars opercularis, −2.2% at T3 (Holm p = 0.029). Single-session maximum is reported separately.
32. **Postpartum recovery as a percent of pre-conception.** Recovery of the pregnancy drop was reported only for the IFG pars opercularis.
33. **Requests:** figures of the period and postpartum models, with the postpartum blocks added.

## Phase 6: Repository

34. **Request:** a version of the prompts and answers covering the whole pipeline (including corrections such as the ventricle zeroing), the statistics and the visualisations, for public release on GitHub.
    **Outcome:** this log and the accompanying docs, with personal and HPC identifiers removed from the code.
