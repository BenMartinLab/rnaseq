#!/bin/bash
#SBATCH --account=def-bmartin
#SBATCH --time=12:00:00
#SBATCH --cpus-per-task=24
#SBATCH --mem=20G
#SBATCH --mail-type=NONE
#SBATCH --output=featureCounts-%A.out

# Exit on errors.
set -e

if [[ -n "$CC_CLUSTER" ]]
then
  module purge
  module load StdEnv/2023
  module load subread/2.0.6
  echo
fi

if [[ -n "$SLURM_CPUS_PER_TASK" ]]
then
  threads=("-T" "$SLURM_CPUS_PER_TASK")
fi
if [[ -n "$SLURM_TMPDIR" ]]
then
  tmpdir=("--tmpDir" "$SLURM_TMPDIR")
fi

featureCounts "${threads[@]}" "${tmpdir[@]}" "$@"
