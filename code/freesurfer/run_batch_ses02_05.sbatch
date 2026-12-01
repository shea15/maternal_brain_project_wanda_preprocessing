#!/bin/bash
#SBATCH --job-name=fs_sub-01_batch
#SBATCH --partition=general
#SBATCH --array=0-3
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=12:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/batch_%A_%a.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/batch_%A_%a.err

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
DS=/path/to/ds005299/sub-01
SES=(02 03 04 05)
SESS=${SES[$SLURM_ARRAY_TASK_ID]}
SUBJECT=sub-01_ses-$SESS
T1=$DS/ses-$SESS/anat/sub-01_ses-${SESS}_T1w.nii.gz
QC_DIR=$SUBJECTS_DIR/qc
mkdir -p "$QC_DIR"

echo "$(date -Iseconds) Starting recon-all -all for $SUBJECT (no QC pauses; same stages as ses-01)" >> "$QC_DIR/qc_log.txt"
recon-all -s "$SUBJECT" -i "$T1" -all -openmp "$SLURM_CPUS_PER_TASK"
echo "$(date -Iseconds) recon-all -all finished for $SUBJECT" >> "$QC_DIR/qc_log.txt"

# Automated check for the failure seen in ses-01 QC2: wm.mgz voxels inside ventricle labels
M=$SUBJECTS_DIR/$SUBJECT/mri
cd "$M"
mri_binarize --i aseg.presurf.mgz --match 4 5 14 15 43 44 --o /tmp/vent_${SUBJECT}.mgz >/dev/null
mri_binarize --i wm.mgz --min 1 --o /tmp/wmb_${SUBJECT}.mgz >/dev/null
mri_mask /tmp/wmb_${SUBJECT}.mgz /tmp/vent_${SUBJECT}.mgz /tmp/wmv_${SUBJECT}.mgz >/dev/null
mri_segstats --seg /tmp/wmv_${SUBJECT}.mgz --excludeid 0 --sum /tmp/wmv_${SUBJECT}.txt >/dev/null 2>&1 || true
N=$(awk '!/^#/ && $2==1 {print $3}' /tmp/wmv_${SUBJECT}.txt 2>/dev/null | head -1)
N=${N:-0}
echo "wm_voxels_inside_ventricle_labels $N" > "$SUBJECTS_DIR/$SUBJECT/qc_wm_ventricle_check.txt"
echo "$(date -Iseconds) $SUBJECT wm-in-ventricles voxels=$N (0 expected; review if >0)" >> "$QC_DIR/qc_log.txt"
rm -f /tmp/vent_${SUBJECT}.mgz /tmp/wmb_${SUBJECT}.mgz /tmp/wmv_${SUBJECT}.mgz /tmp/wmv_${SUBJECT}.txt
tail -2 "$SUBJECTS_DIR/$SUBJECT/scripts/recon-all.log"
