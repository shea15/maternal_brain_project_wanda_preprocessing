#!/bin/bash
#SBATCH --job-name=fs_sub-01_ar3fix
#SBATCH --partition=general
#SBATCH --array=0-3
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=04:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/ar3fix_%A_%a.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/ar3fix_%A_%a.err

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
SES=(02 03 04 05)
SESS=${SES[$SLURM_ARRAY_TASK_ID]}
SUBJECT=sub-01_ses-$SESS
D=$SUBJECTS_DIR/$SUBJECT
QC_DIR=$SUBJECTS_DIR/qc

# back up pre-fix-rebuild surfaces, labels and stats (dereferenced copies)
B=$D/preautorecon3_backup
mkdir -p "$B"
cp -aL "$D/stats" "$B/stats"
cp -aL "$D/surf/lh.white" "$D/surf/rh.white" "$D/surf/lh.pial" "$D/surf/rh.pial" "$B/" 2>/dev/null || true
cp -aL "$D/surf/lh.thickness" "$D/surf/rh.thickness" "$B/" 2>/dev/null || true
cp -aL "$D/label/lh.aparc.a2009s.annot" "$D/label/rh.aparc.a2009s.annot" "$B/" 2>/dev/null || true

echo "$(date -Iseconds) $SUBJECT: backed up pre-fix stats/surfaces to preautorecon3_backup; starting autorecon3 after wm.mgz ventricle fix" >> "$QC_DIR/qc_log.txt"
recon-all -s "$SUBJECT" -autorecon3 -openmp "$SLURM_CPUS_PER_TASK"
echo "$(date -Iseconds) $SUBJECT: autorecon3 finished after ventricle fix" >> "$QC_DIR/qc_log.txt"
tail -2 "$D/scripts/recon-all.log"
