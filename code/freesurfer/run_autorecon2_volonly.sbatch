#!/bin/bash
#SBATCH --job-name=fs_sub-01_ses-01_ar2v
#SBATCH --partition=general
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=06:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/autorecon2volonly_%j.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/autorecon2volonly_%j.err

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
export SUBJECT=sub-01_ses-01
QC_DIR=$SUBJECTS_DIR/qc

echo "$(date -Iseconds) QC1 verdict: original brainmask.mgz kept (superior sagittal sinus remains in mask); starting autorecon2-volonly" >> "$QC_DIR/qc_log.txt"
recon-all -s "$SUBJECT" -autorecon2-volonly -openmp "$SLURM_CPUS_PER_TASK"
echo "$(date -Iseconds) autorecon2-volonly finished for $SUBJECT" >> "$QC_DIR/qc_log.txt"
tail -3 "$SUBJECTS_DIR/$SUBJECT/scripts/recon-all.log"
