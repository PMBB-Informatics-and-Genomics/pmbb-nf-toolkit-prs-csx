#!/bin/sh
# Image smoke test (CONVENTIONS.md, Image rule). Runs at build time and again in CI without the
# entrypoint, as a non-root user, the way Singularity runs tasks. Checks every tool the pipeline
# calls and imports every Python package that bin/ and PRS-CSx use.
set -eu
command -v bash >/dev/null
ps --version >/dev/null   # Nextflow task metrics
python --version
python -c "import numpy, scipy, h5py, pandas, seaborn, matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot"
PRScsx.py --help | grep -q 'PRS-CSx'
python -c "import sys; sys.path.insert(0, '$(dirname "$(command -v PRScsx.py)")'); import parse_genet, mcmc_gtb, gigrnd"
for t in 1kg ukbb; do
    gzip -dc "${PRSCSX_SNP_MAP_DIR}/snpinfo_mult_${t}_hm3_map_b37_b38.gz" | head -1 \
        | grep -q '^SNPINFO_ID	b37_CHR_BP	b38_CHR_BP$'
done
echo "smoke ok"
