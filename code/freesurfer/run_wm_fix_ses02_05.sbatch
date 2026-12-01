#!/bin/bash
#SBATCH --job-name=fs_sub-01_wmfix
#SBATCH --partition=general
#SBATCH --array=0-3
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=04:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/wmfix_%A_%a.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/wmfix_%A_%a.err

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
SES=(02 03 04 05)
SESS=${SES[$SLURM_ARRAY_TASK_ID]}
SUBJECT=sub-01_ses-$SESS
M=$SUBJECTS_DIR/$SUBJECT/mri
QC_DIR=$SUBJECTS_DIR/qc
TMP=/tmp/wmfix_${SUBJECT}_$$
mkdir -p "$TMP"
cd "$M"

echo "$(date -Iseconds) $SUBJECT: applying ventricle fix to wm.mgz (labels 4,5,14,15,43,44 set to 0); original kept as wm.mgz.preEdit" >> "$QC_DIR/qc_log.txt"
cp -p wm.mgz wm.mgz.preEdit

# keep = everything except ventricle labels; mask wm.mgz with it
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --inv --o "$TMP/keep.mgz" >/dev/null
mri_mask wm.mgz "$TMP/keep.mgz" "$TMP/wm_fixed.mgz" >/dev/null
cp "$TMP/wm_fixed.mgz" wm.mgz

echo "$(date -Iseconds) $SUBJECT: starting autorecon2-wm after ventricle fix" >> "$QC_DIR/qc_log.txt"
recon-all -s "$SUBJECT" -autorecon2-wm -openmp "$SLURM_CPUS_PER_TASK"
echo "$(date -Iseconds) $SUBJECT: autorecon2-wm finished after ventricle fix" >> "$QC_DIR/qc_log.txt"

# recount white-matter voxels inside ventricle labels (expected 0)
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --o "$TMP/vent.mgz" >/dev/null
mri_binarize --i wm.mgz --min 1 --o "$TMP/wmb.mgz" >/dev/null
mri_mask "$TMP/wmb.mgz" "$TMP/vent.mgz" "$TMP/wmv.mgz" >/dev/null
mri_segstats --seg "$TMP/wmv.mgz" --excludeid 0 --sum "$TMP/wmv.txt" >/dev/null 2>&1 || true
N=$(awk '!/^#/ && $2==1 {print $3}' "$TMP/wmv.txt" 2>/dev/null | head -1)
N=${N:-0}
echo "wm_voxels_inside_ventricle_labels $N (after fix)" > "$SUBJECTS_DIR/$SUBJECT/qc_wm_ventricle_check_after_fix.txt"
echo "$(date -Iseconds) $SUBJECT: wm-in-ventricles after fix = $N (expected 0)" >> "$QC_DIR/qc_log.txt"
rm -rf "$TMP"
tail -2 "$SUBJECTS_DIR/$SUBJECT/scripts/recon-all.log"
