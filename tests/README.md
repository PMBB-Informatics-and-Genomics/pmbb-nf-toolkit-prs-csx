# Tests

| Layer | Command | Runs in CI |
|---|---|---|
| Pipeline tests, `core` tag (EUR + AFR with META on chr 1, 19; duplicate-ancestry error) | `nf-test test --tag core` | every PR |
| Pipeline tests, extended (untagged): AFR + EAS + EUR x 4 phenotypes on chr 1, 2, 10, 19, 22 with META posterior samples; EUR only with fixed phi and no META | `nf-test test` | by hand / `extended-tests` label |
| Stub run | `nextflow run . -profile test -stub-run --outdir /tmp/stub` | every PR |

PRS-CSx is an MCMC method, so the weights are checked with Groovy assertions (columns, chromosomes, finite scores, META = union of the ancestries' SNPs, posterior-sample column count). The sumstats matching step is deterministic, so the PRS-CSx input and `.bim` files of the core test are snapshotted (`main.nf.test.snap`). Shared checks are in [`lib/PrscsxChecks.groovy`](lib/PrscsxChecks.groovy). The descriptors in [`data/`](data/) point at release assets by URL.

## Test data feasibility (OVERHAUL_PLAN §7a)

| Item | Value |
|---|---|
| Datasets | `SYN_GWAS_SUMSTATS_HM3` (release `syn-gwas-sumstats-hm3-v1`: `{AFR,EAS,EUR}.{bin,quant}_PHENO{1,2}.sumstats.sim.txt.gz`) and `CORE_1KG_HG38_PANEL_PRSCSX_LD` (release `core-1kg-hg38-panel-prscsx-ld-v1`: `snpinfo_mult_1kg_hm3` + `ldblk_1kg_{afr,eas,eur}.tar.gz`), both in `pmbb-nf-toolkit-test-data`, read by URL. Plus `REF_PRSCSX_SNPINFO_B37_B38_MAP`, the SNP maps baked into the image (`docker/maps/`) |
| Source and licence | Sumstats: simulated on 1000 Genomes 30x LD (ours, redistributable). LD stand-in: computed by the test-data repo from open 1000 Genomes 30x genotypes and HapMap 3.3 sites in the PRS-CSx file layout; no upstream PRS-CSx panel data is used. The real PRS-CSx panels have no stated licence and are not redistributed (`REF_PRSCSX_LD_PANELS`, instructions only). SNP maps: made in-house from the PRS-CSx snpinfo files + liftover (as shipped in the legacy workbench image) |
| Size | Core downloads about 45 MB (4 sumstats files 5 MB, snpinfo 4.4 MB, EUR + AFR LD 35 MB); extended about 63 MB (12 sumstats files 14 MB, snpinfo, AFR + EAS + EUR LD 45 MB). SNP maps 32 MB gzipped in `docker/maps/` (image content, not test data) |
| Coverage | The stand-in panel has GRCh38 BP and chromosomes 1, 2, 10, 19, 22. 22,232 of its 53,164 rsIDs are in the image's SNP map; the sumstats hit all of them that are in each population's panel (EUR 19,552, AFR 20,970, EAS 17,974). Core uses chromosomes 1 and 19 (about 1,600 SNPs per ancestry); chr22 (about 16,000) takes minutes per job |
| CI runtime | `core` nf-test about 1 min locally (Docker, image prebuilt); all tests (`nf-test test`) about 6.5 min locally |
| §7a option used | Option 2 (toy reference built from public 1000 Genomes data) for the LD panels, shared release assets for the sumstats |

Not covered by CI: `genome_build: b37` (no GRCh37 sumstats in the test data; the b37 path is the same merge on the map's b37 column), `ld_panel_type: ukbb` (no UKBB stand-in), and `--ld_directory` (checked by hand: same weights as `--ld_ref_files` on the core inputs, 2026-12-09).
