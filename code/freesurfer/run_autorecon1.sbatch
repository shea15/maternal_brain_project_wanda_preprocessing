#!/bin/bash
#SBATCH --job-name=fs_sub-01_ses-01_ar1
#SBATCH --partition=general
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=03:00:00
#SBATCH --output=/path/to/project/output/freesurfer/logs/autorecon1_%j.out
#SBATCH --error=/path/to/project/output/freesurfer/logs/autorecon1_%j.err

set -euo pipefail
module load freesurfer/7.4.1

export FS_LICENSE=/path/to/license.txt
export SUBJECTS_DIR=/path/to/project/output/freesurfer
export SUBJECT=sub-01_ses-01
export QC_DIR=$SUBJECTS_DIR/qc
T1=/path/to/ds005299/sub-01/ses-01/anat/sub-01_ses-01_T1w.nii.gz

mkdir -p "$QC_DIR" "$SUBJECTS_DIR/logs"
echo "$(date -Iseconds) Starting autorecon1 for $SUBJECT (FreeSurfer $FREESURFER_HOME)" >> "$QC_DIR/qc_log.txt"

recon-all -s "$SUBJECT" -i "$T1" -autorecon1 -openmp "$SLURM_CPUS_PER_TASK"

echo "$(date -Iseconds) autorecon1 finished for $SUBJECT" >> "$QC_DIR/qc_log.txt"
tail -3 "$SUBJECTS_DIR/$SUBJECT/scripts/recon-all.log"
