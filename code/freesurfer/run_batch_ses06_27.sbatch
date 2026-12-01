#!/bin/bash
#SBATCH --job-name=fs_sub-01_b06_27
#SBATCH --partition=general
#SBATCH --array=0-21%11
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=12:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/b06_27_%A_%a.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/b06_27_%A_%a.err

# Sessions ses-06 .. ses-27 (array index 0..21). Stages run in order, no visual QC pauses:
#   autorecon1 -> autorecon2-volonly -> ventricle zeroing in wm.mgz -> autorecon2-wm -> autorecon3
# The ventricle zeroing is applied to wm.mgz BEFORE the white surface is built, so the
# white and pial surfaces come from the corrected mask.

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
DS=/path/to/ds005299/sub-01
SESS=$(printf "%02d" $((6 + SLURM_ARRAY_TASK_ID)))
SUBJECT=sub-01_ses-$SESS
T1=$DS/ses-$SESS/anat/sub-01_ses-${SESS}_T1w.nii.gz
D=$SUBJECTS_DIR/$SUBJECT
M=$D/mri
QC_DIR=$SUBJECTS_DIR/qc
TMP=/tmp/fs_${SUBJECT}_$$
mkdir -p "$QC_DIR" "$TMP"
log() { echo "$(date -Iseconds) $SUBJECT: $1" >> "$QC_DIR/qc_log.txt"; }

log "start: autorecon1 (no QC pauses; ventricle zeroing applied before autorecon2-wm)"
recon-all -s "$SUBJECT" -i "$T1" -autorecon1 -openmp "$SLURM_CPUS_PER_TASK"

log "autorecon2-volonly"
recon-all -s "$SUBJECT" -autorecon2-volonly -openmp "$SLURM_CPUS_PER_TASK"

cd "$M"
# count ventricle-labelled white-matter voxels before the fix (for the record)
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --o "$TMP/vent.mgz" >/dev/null
mri_binarize --i wm.mgz --min 1 --o "$TMP/wmb.mgz" >/dev/null
mri_mask "$TMP/wmb.mgz" "$TMP/vent.mgz" "$TMP/wmv.mgz" >/dev/null
mri_segstats --seg "$TMP/wmv.mgz" --excludeid 0 --sum "$TMP/wmv.txt" >/dev/null 2>&1 || true
N_BEFORE=$(awk '!/^#/ && $2==1 {print $3}' "$TMP/wmv.txt" 2>/dev/null | head -1)
N_BEFORE=${N_BEFORE:-0}
echo "wm_voxels_inside_ventricle_labels $N_BEFORE (before fix, autorecon2-volonly output)" > "$D/qc_wm_ventricle_check_before_fix.txt"

# zero ventricle labels (4,5,14,15,43,44) in wm.mgz; original kept as wm.mgz.preEdit
cp -p wm.mgz wm.mgz.preEdit
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --inv --o "$TMP/keep.mgz" >/dev/null
mri_mask wm.mgz "$TMP/keep.mgz" "$TMP/wm_fixed.mgz" >/dev/null
cp "$TMP/wm_fixed.mgz" wm.mgz
log "wm.mgz ventricle labels zeroed (before count=$N_BEFORE); original kept as wm.mgz.preEdit"

log "autorecon2-wm"
recon-all -s "$SUBJECT" -autorecon2-wm -openmp "$SLURM_CPUS_PER_TASK"

log "autorecon3"
recon-all -s "$SUBJECT" -autorecon3 -openmp "$SLURM_CPUS_PER_TASK"

# post-run check: should be 0
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --o "$TMP/vent2.mgz" >/dev/null
mri_binarize --i wm.mgz --min 1 --o "$TMP/wmb2.mgz" >/dev/null
mri_mask "$TMP/wmb2.mgz" "$TMP/vent2.mgz" "$TMP/wmv2.mgz" >/dev/null
mri_segstats --seg "$TMP/wmv2.mgz" --excludeid 0 --sum "$TMP/wmv2.txt" >/dev/null 2>&1 || true
N_AFTER=$(awk '!/^#/ && $2==1 {print $3}' "$TMP/wmv2.txt" 2>/dev/null | head -1)
N_AFTER=${N_AFTER:-0}
echo "wm_voxels_inside_ventricle_labels $N_AFTER (after fix)" > "$D/qc_wm_ventricle_check_after_fix.txt"
log "done: wm-in-ventricles before=$N_BEFORE after=$N_AFTER (expected 0)"

rm -rf "$TMP"
tail -2 "$D/scripts/recon-all.log"
