#!/usr/bin/env bash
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

script_name=$(basename "${BASH_SOURCE[0]}")
if [[ "$script_name" == "slurm_script" ]] && [[ -n "$SLURM_JOB_ID" ]]
then
  slurm_command=$(scontrol show job "$SLURM_JOB_ID" | awk -F '=' '$0 ~ /Command=/ {print $2; exit}')
  script_name=$(basename "$slurm_command")
fi

samplesheet=samplesheet.csv
threads=${SLURM_CPUS_PER_TASK:-1}
tmpdir=${SLURM_TMPDIR}
extra_parameters=()

# Usage function
usage() {
  echo
  echo "Usage: $script_name [-S <samplesheet.csv>] [-T <int>] [--tmpDir <folder>] [-h]"
  echo "  -S: Samplesheet file - 'genome_bam' column is used if present (default: samplesheet.csv)"
  echo "  -T: Number of threads (default: 1 or SLURM_CPUS_PER_TASK if present)"
  echo "  --tmpDir: Temporary folder for featureCounts (default: SLURM_TMPDIR if present)"
  echo "  -h: Show this help and featureCounts help"
  echo ""
  echo "Any additional parameters will be passed to featureCounts"
}

# Parsing arguments.
while [ "$1" != "" ]; do
  case $1 in
    -S)	shift
      samplesheet=$1
      ;;
    -T)	shift
      threads=$1
      ;;
    --tmpDir)	shift
      tmpdir=$1
      ;;
    -h | --help)
      usage
      echo ""
      echo ""
      echo ""
      echo "featureCounts help."
      featureCounts
      exit 0
      ;;
    *)
      extra_parameters+=("$1")
  esac
  shift
done

# Validating arguments.
if ! [[ -f "$samplesheet" ]]
then
  >&2 echo "Error: -S file parameter '$samplesheet' does not exists."
  usage
  exit 1
fi
if ! [[ "$threads" =~ ^[0-9]+$ ]]
then
  >&2 echo "Error: -T parameter '$threads' is not an integer."
  usage
  exit 1
fi

# Check if reads are in paired-end.
paired=("-p")
fastq2_column=$(awk -F ',' \
    'NR == 1 {for (i = 1; i <= NF; i++) if ($i == "fastq_2") {print i; exit(0)}}' \
    "$samplesheet")
if [[ -z "$fastq2_column" ]]
then
  >&2 echo "Error: 'fastq_2' column not found in samplesheet '$samplesheet'."
  exit 1
fi
fastq2s_raw=$(awk -F ',' -v fastq2_column="$fastq2_column" \
    'NR > 1 {print $fastq2_column}' \
    "$samplesheet")
readarray -t fastq2s <<< "$fastq2s_raw"
for fastq2 in "${fastq2s[@]}"
do
  if [[ -z "$fastq2" ]]
  then
    paired=()
  fi
done

# Find BAM files.
bams=()
bam_column=$(awk -F ',' \
    'NR == 1 {for (i = 1; i <= NF; i++) if ($i == "genome_bam") {print i; exit(0)}}' \
    "$samplesheet")
if [[ -n "$bam_column" ]]
then
  bams_raw=$(awk -F ',' -v bam_column="$bam_column" \
      'NR > 1 {print $bam_column}' \
      "$samplesheet")
  readarray -t bams <<< "$bams_raw"
else
  sample_column=$(awk -F ',' \
      'NR == 1 {for (i = 1; i <= NF; i++) if ($i == "sample") {print i; exit(0)}}' \
      "$samplesheet")
  if [[ -z "$sample_column" ]]
  then
    >&2 echo "Error: 'fastq_2' column not found in samplesheet '$samplesheet'."
    exit 1
  fi
  samples_raw=$(awk -F ',' -v sample_column="$sample_column" \
      'NR > 1 {print $sample_column}' \
      "$samplesheet")
  readarray -t samples <<< "$samples_raw"
  for sample in "${samples[@]}"
  do
    find_bam_files=$(find . -name "${sample}.umi_dedup.sorted.bam")
    echo "bam_files: ${find_bam_files[*]}"
    if [[ -z "$find_bam_files" ]]
    then
      find_bam_files=$(find . -name "${sample}.markdup.sorted.bam")
      if [[ -z "$find_bam_files" ]]
      then
        >&2 echo "Error: could not find a BAM file for sample $sample."
        exit 1
      fi
    fi
    readarray -t bam_files <<< "$find_bam_files"
    bams+=("${bam_files[0]}")
  done
fi

# Set --tmpDir parameter.
tmpdir_parameters=()
if [[ -n "$tmpdir" ]]
then
  tmpdir_parameters=("--tmpDir" "$tmpdir")
fi


echo "Calling featureCounts -T $threads ${paired[*]} ${tmpdir_parameters[*]} ${extra_parameters[*]} ${bams[*]}"
featureCounts \
    -T "$threads" \
    "${paired[@]}" \
    "${tmpdir_parameters[@]}" \
    "${extra_parameters[@]}" \
    "${bams[@]}"
