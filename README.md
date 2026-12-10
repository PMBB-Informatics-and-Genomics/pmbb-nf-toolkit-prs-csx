# PRS-CSx

[![CI](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx/actions/workflows/ci.yml/badge.svg)](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx)](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx/releases)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25071927.svg)](https://doi.org/10.5281/zenodo.25071927)

## Overview

A Nextflow DSL2 pipeline that builds multi-ancestry polygenic score (PGS) SNP weights with [PRS-CSx](https://github.com/getian107/PRScsx). It takes GWAS summary statistics from one or more ancestries, matches them to the PRS-CSx HapMap3 SNP set, and runs PRS-CSx once per score group, phenotype and chromosome, with the GWAS of every ancestry in the group fitted together against ancestry-matched LD reference panels. You get one weights file per ancestry (and an inverse-variance-weighted META file with `--meta_flag`), ready to score genotypes with a tool such as PLINK 2 `--score`, plus a violin plot of the weights. Toolkit category: prs.

## Quick start

```bash
nextflow run PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx -r vX.Y.Z -profile docker -params-file params.yaml
```

`params.yaml`:

```yaml
input_descriptor_table_filename: descriptor.csv
prscsx_group_cohort_map:
  my_score: [UKB_EUR, BBJ_EAS, MVP_AFR]
ld_directory: /path/to/prscsx_ld          # snpinfo_mult_1kg_hm3 + ldblk_1kg_<pop>/
genome_build: b38
meta_flag: true
outdir: results
```

`descriptor.csv`:

```
COHORT,LD_PANEL_ANCESTRY,PHENOTYPE,SAMPLE_SIZE,SUMSTATS_FILEPATH
UKB_EUR,EUR,LDL,350000,/data/ukb_eur.ldl.tsv.gz
BBJ_EAS,EAS,LDL,72000,/data/bbj_eas.ldl.tsv.gz
MVP_AFR,AFR,LDL,57000,/data/mvp_afr.ldl.tsv.gz
```

## Installation

- [Nextflow](https://www.nextflow.io/) >= 24.04.3
- Docker or Singularity/Apptainer. The container image is `pennbiobank/prs-csx:<version>`; the version matches the pipeline release tag. It holds PRS-CSx at a pinned commit and the SNP maps the pipeline uses.
- The PRS-CSx LD reference panels, which are not redistributed: download the 1000 Genomes (`1kg`) or UK Biobank (`ukbb`) panels for your ancestries and the matching `snpinfo_mult_<panel>_hm3` file from the [PRS-CSx README](https://github.com/getian107/PRScsx#getting-started).

## Inputs

- **Descriptor CSV** (`--input_descriptor_table_filename`, required): one row per GWAS with the cohort name, the LD panel ancestry (`AFR`, `AMR`, `EAS`, `EUR`, `SAS`), the phenotype, the GWAS sample size and the sumstats path or URL. Column names are set by `input_descriptor_table_colnames`. Relative paths are resolved against the launch directory; the text `${launchDir}` is replaced by it.
- **Score groups** (`--prscsx_group_cohort_map`, required): a map of score group name to the cohorts scored together. PRS-CSx runs once per score group and phenotype, so a group may hold only one GWAS per ancestry and phenotype (the pipeline stops with an error otherwise). A cohort can be in several groups; cohorts in no group are skipped with a warning. Nextflow merges map params from different sources (a config profile and a `-params-file`, say) key by key, so set the whole map in one place: a group defined in a config stays even if your params file doesn't name it.
- **Summary statistics**: tab-, comma- or space-separated, optionally gzipped, all with the same column names (`sumstats_colnames`): chromosome (a `chr` prefix is removed), position in `genome_build`, effect allele (A1), other allele (A2), an effect column and a p-value or standard error column. The binary-trait effect column (`bin_beta_or_colname`) is used when present, otherwise the quantitative one. Whether the effect is a BETA or an OR and whether the last column is P or SE is detected from the values and must agree with the column name. Indels coded `I`/`D`/`-` and non-numeric chromosomes are dropped. Variants are matched to PRS-CSx rsIDs by chromosome and position through the SNP map of the chosen panel, so the alleles and rsIDs in the sumstats aren't used for matching. See the [summary statistics standard](https://github.com/PMBB-Informatics-and-Genomics/pmbb-geno-pheno-toolkit/blob/main/standards/v0/sumstats.md) (conformance is still to do in 0.x).
- **LD reference**: either `--ld_directory`, the unpacked PRS-CSx reference directory, or `--ld_ref_files`, the downloaded files (`snpinfo_mult_<panel>_hm3` and `ldblk_<panel>_<pop>.tar.gz`, paths or URLs), which the pipeline stages and unpacks itself. `--ld_panel_type` must match the panels.

## Parameters

<!-- params:start -->
### Inputs

The GWAS to combine and how to read them.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--input_descriptor_table_filename` | string |  | yes | Descriptor CSV, one row per GWAS: cohort, LD panel ancestry (AFR, AMR, EAS, EUR, SAS), phenotype, GWAS sample size and sumstats path or URL. Relative paths are resolved against the launch directory; the text ${launchDir} is replaced by it. |
| `--input_descriptor_table_colnames` | object | `{"cohort_colname": "COHORT", "ld_ref_ancestry_colname": "LD_PANEL_ANCESTRY", "phenotype_colname": "PHENOTYPE", "sample_size_colname": "SAMPLE_SIZE", "sumstats_full_filepath_colname": "SUMSTATS_FILEPATH"}` |  | Descriptor column names, keyed cohort_colname, ld_ref_ancestry_colname, phenotype_colname, sample_size_colname, sumstats_full_filepath_colname. |
| `--prscsx_group_cohort_map` | object |  | yes | Score groups: each key is a score group name, its value the list of descriptor cohorts scored together. PRS-CSx runs once per score group and phenotype, so a group can hold one GWAS per ancestry and phenotype. |
| `--sumstats_colnames` | object | `{"chr_colname": "#CHROM", "pos_colname": "BP", "a1_colname": "A1", "a2_colname": "A2", "quant_beta_or_colname": "BETA", "bin_beta_or_colname": "OR", "pval_se_colname": "P"}` |  | Sumstats column names (the same in every file), keyed chr_colname, pos_colname, a1_colname (effect allele), a2_colname, quant_beta_or_colname, bin_beta_or_colname (used when present in a file) and pval_se_colname (p-value or standard error). BETA vs OR and P vs SE are detected from the values and must agree with the column name. |
| `--genome_build` | string | `b38` |  | Genome build of the sumstats positions (all files). Variants are matched to PRS-CSx SNP IDs by CHR:BP in this build. |
| `--chromosome_list` | array | `[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22]` |  | Chromosomes to run, one PRS-CSx job per score group, phenotype and chromosome. The LD reference must cover them. |

### LD reference

The PRS-CSx LD panels (https://github.com/getian107/PRScsx). Give exactly one of ld_directory or ld_ref_files.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--ld_directory` | string |  |  | Unpacked PRS-CSx reference directory: snpinfo_mult_<panel>_hm3 and one ldblk_<panel>_<pop> folder per ancestry. |
| `--ld_ref_files` | array |  |  | Alternative to ld_directory: the downloaded reference files (paths or URLs): snpinfo_mult_<panel>_hm3 and ldblk_<panel>_<pop>.tar.gz archives (or folders). They are staged and unpacked into one reference directory. |
| `--ld_panel_type` | string | `1kg` |  | LD panel family: 1000 Genomes (1kg) or UK Biobank (ukbb). Picks the SNP map used to match sumstats positions. |

### PRS-CSx

PRS-CSx model and MCMC settings (PRS-CSx --a, --b, --phi, --n_iter, --n_burnin, --thin, --meta, --write_pst, --seed).

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--param_a` | number | `1` |  | Parameter a in the gamma-gamma prior. |
| `--param_b` | number | `0.5` |  | Parameter b in the gamma-gamma prior. |
| `--param_phi` | string | `auto` |  | Global shrinkage parameter phi, e.g. 1e-02. 'auto' learns it from the data (fully Bayesian), which suits very large GWAS; for smaller GWAS a fixed value (1e-02 highly polygenic, 1e-04 less polygenic) or a small grid search often predicts better. |
| `--mcmc_iterations` | integer | `2000` |  | Total number of MCMC iterations. |
| `--mcmc_burnin` | integer | `1000` |  | Number of burn-in iterations (less than mcmc_iterations). |
| `--mcmc_thinning_factor` | integer | `5` |  | Thinning factor of the Markov chain. |
| `--meta_flag` | boolean | `false` |  | Also write META weights: an inverse-variance-weighted meta-analysis of the ancestry-specific posterior effects. |
| `--write_posterior_samples` | boolean | `false` |  | With meta_flag, write every posterior sample of the META effects after thinning (columns PGS.1..PGS.K) instead of their mean. |
| `--seed` | integer | `7` |  | Seed of the random number generator. |

### Output

Where and how results are written.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--outdir` | string | `results` |  | Output directory. |
| `--publish_dir_mode` | string | `copy` |  | How results are published to outdir (Nextflow publishDir mode). |
| `--b38_output_genome_build` | boolean | `true` |  | Write GRCh38 CHR/POS in the concatenated weights (PRS-CSx writes the LD panel's positions: GRCh37 for the upstream panels). SNPs missing from the SNP map are dropped. |
<!-- params:end -->

## Outputs

Under `--outdir`:

| Path | Contents |
|---|---|
| `<cohort>/` | PRS-CSx sumstats input (`<ancestry>.<pheno>.<score_group>.PRScsx_input.txt`: `SNP A1 A2 BETA\|OR P\|SE`) and a `.bim` of the matched SNPs, per GWAS |
| `bim_files/` | The target `.bim` per score group and phenotype (union of its GWAS' matched SNPs) |
| `PRScsx_output/chromosome_separated_outputs/` | Raw PRS-CSx posterior effects per score group, phenotype, ancestry and chromosome |
| `PRScsx_output/concatenated_outputs/` | `<ancestry>.<pheno>.<score_group>.PRScsx_output.txt`: tab-separated `CHR RSID POS A1 A2 PGS`, all chromosomes, one per ancestry plus `META` with `--meta_flag`. With `--write_posterior_samples` the META file has `PGS.1`..`PGS.K` (one column per kept posterior sample) |
| `Plots/combined_PGS_violinplot.png` | Distribution of the SNP weights per ancestry, one panel per phenotype and score group |
| `Summary/prscsx_params.json` | Parameters of the run |
| `manifest.json` | Run manifest |

`POS` in the concatenated files is GRCh38 when `--b38_output_genome_build` is true (the default; SNPs missing from the SNP map are dropped). Otherwise it is the LD panel's position, which is GRCh37 for the upstream PRS-CSx panels. `A1` is the effect allele. Machine-readable list: [`docs/outputs.json`](docs/outputs.json).

Every run also writes `manifest.json` to the output directory. It records the pipeline name and version, the I/O standard version, the start time, the parameters used and a list of the output files. Its format is defined by [`manifest.schema.json`](https://github.com/PMBB-Informatics-and-Genomics/pmbb-geno-pheno-toolkit/blob/main/standards/v0/manifest.schema.json).

## Profiles and platforms

- `docker`, `singularity`: run every process in `pennbiobank/prs-csx:<version>`.
- `test`: EUR + AFR simulated sumstats for two phenotypes on chromosomes 1 and 19 with a toy LD reference built from 1000 Genomes, read from the [`pmbb-nf-toolkit-test-data`](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-test-data) releases, with a short MCMC chain and resources capped at 2 CPUs and 6 GB.
- `slurm`, `lsf`: generic executors with no queue or account set. Add your own in a config file passed with `-c`.

Default resources are in [`conf/base.config`](conf/base.config): sumstats matching and PRS-CSx ask for 4 CPUs and 16 GB per job (`process_medium`). PRS-CSx uses the task's CPUs for its BLAS threads.

Tested on: local Docker (GitHub Actions). PMBB/LPC settings live in the private `pmbb-nf-toolkit-site` repo.

## Testing

```bash
nextflow run . -profile test -stub-run --outdir /tmp/stub     # stub run
nf-test test --tag core                                         # core tests (Docker)
nf-test test                                                    # all 4 cases
```

Inputs are release assets of `pmbb-nf-toolkit-test-data`, read by URL: simulated sumstats (`syn-gwas-sumstats-hm3-v1`) and a PRS-CSx-format LD reference computed from 1000 Genomes 30x samples (`core-1kg-hg38-panel-prscsx-ld-v1`). The toy panel uses GRCh38 positions and covers chromosomes 1, 2, 10, 19 and 22 only. Details and the feasibility entry are in [`tests/README.md`](tests/README.md).

## Upgrading

From the legacy `pmbb-nf-toolkit-prs-csx` (versions before v1.0.0, now archived as `pmbb-nf-toolkit-prs-csx-legacy`):

- This repository replaced the legacy one under the same name at v1.0.0. Nextflow keeps the old history in its cache, so run `nextflow drop PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx` once before `nextflow run ... -r v1.0.0`.
- If you ran `nextflow pull` before dropping, the pull fails and leaves merge conflicts in Nextflow's copy; after that every command, `nextflow drop` included, stops with "Project config file is malformed". Delete the copy and run again: `rm -rf ~/.nextflow/assets/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx` (or under `$NXF_HOME/assets/` if you set it).
- Pin a release with `-r vX.Y.Z`. The legacy tags remain in `pmbb-nf-toolkit-prs-csx-legacy`.

From the workbench `PRScsx/prscsx.nf`:

- Run `nextflow run <repo>`; there is no `prscsx.config` in the launch directory. Put the old params in a params file (`-params-file params.yaml`) or a config passed with `-c`. Results go to `--outdir` (default `results`), not the launch directory, and are copies, not symlinks.
- `meta_flag` and `write_posterior_samples` are booleans (`true`/`false`), not the strings `'True'`/`'False'`. `param_a`, `param_b`, `mcmc_*` and `seed` are numbers; `param_phi` is still `'auto'` or a value such as `1e-02`.
- `chromosome_list` is a list (default 1–22).
- New: `--ld_ref_files` (stage and unpack downloaded panels instead of `--ld_directory`) and `--publish_dir_mode`.
- Removed: `my_python` and `my_prscsx` (PRS-CSx and Python come from the image) and the workflow-stitching inputs `gwas_meta_workflow_stitching` and `ancestry_cohort_map`. Chain pipelines through files instead.
- Fixed: with `--write_posterior_samples` the META file had the wrong number of `PGS.<k>` columns (it used burn-in / thinning instead of (iterations − burn-in) / thinning); the violin plot swapped its META and posterior-sample flags; a `param_a`, `param_b` or `param_phi` not written exactly the way PRS-CSx formats it in file names (for example `param_phi = '0.01'`) made the task fail to find its outputs.
- A score group that names the same ancestry twice for a phenotype now stops with an error instead of running PRS-CSx with duplicate populations.
- The container is `pennbiobank/prs-csx:<version>`, not `pennbiobank/prscsx:latest`. PRS-CSx is pinned to commit `bdf5f30`.
- Every successful run writes `manifest.json` to `--outdir`.

If this pipeline was moved to a new repository or reset (a "swap") and you previously pulled it with Nextflow, the cached copy may be stale. Clear it before running again:

```bash
nextflow drop PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx
```

## Citation

If you use this pipeline, cite it with the metadata in [CITATION.cff](CITATION.cff), and cite PRS-CSx: Ruan Y, Lin YF, Feng YCA, et al. Improving polygenic prediction in ancestrally diverse populations. Nat Genet 54, 573–580 (2022).

## Changelog

See [CHANGELOG.md](CHANGELOG.md) and the [GitHub releases](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-prs-csx/releases).
