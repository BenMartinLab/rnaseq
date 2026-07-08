# RNA-seq data analysis

This repository contains scripts to analyse RNA-seq data using [nf-core pipeline](https://nf-co.re/rnaseq) on Alliance Canada servers.

To install the scripts on Alliance Canada servers and download genomes, see [INSTALL.md](INSTALL.md)

### Steps

1. [Samplesheet](#Samplesheet)
2. [Transfer data to scratch](#Transfer-data-to-scratch)
3. [Prepare working environment](#Prepare-working-environment)
   1. [Set additional variables](#Set-additional-variables)
   2. [UMI deduplication](#UMI-deduplication)
4. [Run the nf-core pipeline](#Run-the-nf-core-pipeline)
5. [Computing scale factors](#Computing-scale-factors)
6. [Genome coverage](#Genome-coverage)
7. [Feature counts](#Feature-counts)
8. [Split BAM (Optional)](#Split-BAM-Optional)
9. [DESeq2](#DESeq2)

## Samplesheet

See [Samplesheet for RNA-seq pipeline](https://nf-co.re/rnaseq/3.22.2/docs/usage/#samplesheet-input) for details.

> [!IMPORTANT]
> Sample names should be "\$group_REP\$replicate" where "\$group" is usually the condition and "\$replicate" is a number (examples: DMSO_REP1, PF9363_REP2) [Read the 'NB' note in this link](https://nf-co.re/rnaseq/3.22.2/docs/usage/#full-samplesheet)

[Here is an example of a samplesheet file](samplesheet.csv)

## Transfer data to scratch

You will need to transfer the following files on the server in the `scratch` folder.

* Samplesheet file.
* FASTQ files.
* Genome files (FASTA and GTF). See [Genomes](https://github.com/BenMartinLab/genomes).
  * Copy `star` folder for your genome.
* Any additional files that are needed for your analysis.

There are many ways to transfer data to the server. Here are some suggestions.

* Use an FTP software like [WinSCP](https://winscp.net) (Windows), [Cyberduck](https://cyberduck.io) (Mac), [FileZilla](https://filezilla-project.org).
* Use command line tools like `rsync` or `scp`.

## Prepare working environment

Add RNA-seq scripts folder to your PATH.

```shell
export PATH=/project/def-bmartin/scripts/rnaseq:$PATH
```

### Set additional variables

> [!IMPORTANT]
> Change `samplesheet.csv` by your actual samplesheet filename.

```shell
samplesheet=samplesheet.csv
```

```shell
samples_array=$(awk -F ',' \
    'NR > 1 && !seen[$1] {ln++; seen[$1]++} END {print "0-"ln-1}' \
    "$samplesheet")
```

> [!IMPORTANT]
> Change `hg38-spike-dm6` by your actual genome name.

```shell
genome=hg38-spike-dm6
```

> [!IMPORTANT]
> Change `dm6` by your actual spike-in genome name.

```shell
spike=dm6
```

### UMI deduplication

To skip UMI deduplication, use an empty string for `umi_deduplication` variable.

```shell
umi_deduplication=
```

To activate UMI deduplication, use the right parameters from the [usage page](https://nf-co.re/rnaseq/3.22.2/docs/usage/#unique-molecular-identifiers-umi).

> [!IMPORTANT]
> `sbatch` does not process `--umitools_umi_separator` parameter with one character properly. Please use the example for UMI in read name (using `--umitools_umi_separator=:` instead of `--umitools_umi_separator ":"`).

> [!NOTE]
> Add `--save_umi_intermeds` parameter at the end of the `umi_deduplication` variable to get BAM files in the output folder.

```shell
umi_deduplication='--with_umi --skip_umi_extract --umitools_umi_separator=: --save_umi_intermeds'
```

#### UMI at Plasmidsaurus

Plasmidsaurus uses `_` as a separator in the read name.

```shell
umi_deduplication='--with_umi --skip_umi_extract --umitools_umi_separator=_ --save_umi_intermeds'
```

## Run the nf-core pipeline

```shell
sbatch nfcore-rnaseq.sh -profile alliance_canada \
    --input $samplesheet \
    --outdir output \
    --fasta $genome.fa \
    --gtf $genome.gtf \
    --star_index star \
    $umi_deduplication
```

## Computing scale factors

```shell
sbatch scale-factors.sh \
    --output output/star_salmon/scale-factors.txt \
    --samplesheet $samplesheet \
    --spike_fasta $spike.fa \
    --mean
```

## Genome coverage

Genome coverage using scale factors based on sequencing depth. 

```shell
sbatch --array=$samples_array genome-coverage.sh \
    -s $samplesheet \
    -g $genome.chrom.sizes
```

Genome coverage using spike-in scale factors.

```shell
sbatch --array=$samples_array genome-coverage.sh \
    -s $samplesheet \
    -g $genome.chrom.sizes \
    -c 5 \
    -f .spike_scaled
```

## Feature counts

> [!NOTE]
> BAM files are detected using the samplesheet. To use specific BAM files, add a 'genome_bam' column to your samplesheet.

> [!NOTE]
> If all samples in samplesheet are in paired-end, '-p' parameter will be used with featureCounts.

> [!TIP]
> Use `-s 1` for stranded reads only counts and `-s 2` for reversely stranded only counts.

```shell
sbatch featureCounts.sh \
    -S $samplesheet \
    -Q 10 -C -J \
    -a $genome.gtf \
    -o output/star_salmon/featurecounts/samples.featureCounts.tsv
```

## Split BAM (Optional)

To split BAM files between main genome and spike-in genome, use the following command.

```shell
sbatch --array=$samples_array split-bam.sh \
    -s $samplesheet \
    -k $spike.fa
```

## DESeq2

> [!IMPORTANT]
> Samplesheet must contain proper "\$group_REP$replicate" format in the sample column. See [Samplesheet](#samplesheet)

To see all available parameters.

```shell
deseq2.sh -h
```

Create output directory.

```shell
mkdir output/star_salmon/deseq2
```

To run DESeq2 analysis.

> [!IMPORTANT]
> Change `PF9363` by your actual experimental group.

```shell
experiment=PF9363
```

> [!IMPORTANT]
> Change `DMSO` by your actual control group.

```shell
control=DMSO
```

```shell
sbatch deseq2.sh \
    --counts output/star_salmon/featurecounts/samples.featureCounts.tsv \
    --samplesheet $samplesheet \
    --outdir output/star_salmon/deseq2 \
    --experiment $experiment \
    --control $control \
    --gtf $genome.gtf \
    --spike_gtf $spike.gtf \
    --spike_size_factors \
    --pre_filtering
```
