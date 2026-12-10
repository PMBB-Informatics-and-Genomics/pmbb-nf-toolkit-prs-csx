# pmbb-nf-toolkit-prs-csx

## Contract
- Every process: one resource label (process_single|low|medium|high|long|high_memory) and a `stub:` block.
- Params: every param is in nextflow_schema.json with type + description. Output directory is `outdir`.
- No absolute paths, queue names, hostnames or PMBB identifiers. Site config lives in pmbb-nf-toolkit-site.
- Docker build context is docker/ only. Never COPY pipeline code into the image.
- Image works under Singularity: tools on the image's ENV PATH (no entrypoint/activation), `procps` installed, and `docker/smoke.sh` checks every tool and package (CONVENTIONS.md, Image rule).
- manifest.version and process.container carry `// x-release-please-version`. Never edit versions by hand.

## Commands
- Stub: `nextflow run . -profile test -stub-run --outdir /tmp/stub`
- Tests: `nf-test test --tag core` (all: `nf-test test`)
- README tables: `python3 <actions>/actions/readme-tables/schema_to_md.py`
- Scrub: `pre-commit run --all-files`

## PRs
- Title is a Conventional Commit; use `!` for anything VERSIONING.md calls MAJOR.
- Update README prose in the same PR as behaviour/param changes.

## Pipeline notes
- Flow: descriptor CSV -> `MAKE_PRSCSX_INPUT` (per GWAS) -> `CAT_BIM` (per score group + phenotype) -> `PRSCSX` (per score group, phenotype and chromosome, all ancestries at once) -> `CAT_PRSCSX_OUTPUTS` (per ancestry, + META) -> `MAKE_PGS_VIOLINPLOTS`. The descriptor is read in `main.nf` (`readDescriptor()`), which also enforces one GWAS per ancestry per score group + phenotype.
- Sumstats are matched to PRS-CSx rsIDs by CHR:BP through the SNP maps baked into the image (`docker/maps/*.gz`, found via `$PRSCSX_SNP_MAP_DIR`). The image checks them against `docker/maps/SHA256SUMS.uncompressed`. They came from the legacy workbench image; the script that built them is lost (PRS-CSx snpinfo + liftover).
- LD reference: `--ld_directory` (unpacked) or `--ld_ref_files` (snpinfo + `ldblk_*.tar.gz`, staged and unpacked by `PREPARE_LD_REF`; that's how tests read release assets by URL). Never commit LD panels.
- PRS-CSx is pinned by commit in the Dockerfile (`PRSCSX_COMMIT`). PRS-CSx output file names depend on a/b/phi formatting, so `PRSCSX` collects them by glob, not by a rebuilt name.
- Tests read pmbb-nf-toolkit-test-data release assets by URL: `syn-gwas-sumstats-hm3-v1` sumstats and the `core-1kg-hg38-panel-prscsx-ld-v1` LD stand-in (GRCh38 BP, chromosomes 1, 2, 10, 19, 22). Core uses chromosomes 1 and 19 because chr22 takes minutes. Weights are stochastic: tests assert structure; only the deterministic inputs/.bim files are snapshotted.
- Map params (`prscsx_group_cohort_map`, the colname maps) are deep-merged by Nextflow across config and params file: a test that sets `prscsx_group_cohort_map` must reuse the `syn_hm3` group name from `conf/test.config`, or it gets both groups.
