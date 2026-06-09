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

threads=${SLURM_CPUS_PER_TASK:-1}
tmpdir=${SLURM_TMPDIR:-/tmp}

featureCounts -T "$threads" --tmpDir "$tmpdir" "$@"
