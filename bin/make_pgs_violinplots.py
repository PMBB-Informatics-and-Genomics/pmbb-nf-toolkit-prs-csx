#!/usr/bin/env python
"""Violin plot of the PRS-CSx SNP weights per ancestry (and META), one panel per phenotype and score group.

Input files are named <ancestry>.<pheno>.<score_group>.PRScsx_output.txt. When a file has posterior
samples (PGS.1..PGS.K), the first sample is plotted.
"""
import argparse
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402
import seaborn as sns  # noqa: E402

SUFFIX = '.PRScsx_output.txt'

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--out', default='combined_PGS_violinplot.png')
p.add_argument('files', nargs='+')
a = p.parse_args()

dfs = []
for f in sorted(a.files):
    name = Path(f).name
    ancestry, rest = name[: -len(SUFFIX)].split('.', 1)
    df = pd.read_csv(f, sep='\t')
    score = 'PGS' if 'PGS' in df.columns else 'PGS.1'
    dfs.append(pd.DataFrame({'PGS': df[score], 'ancestry_group': ancestry, 'phenotype_score_group': rest}))
big = pd.concat(dfs, ignore_index=True)

sns.catplot(kind='violin', data=big, x='ancestry_group', y='PGS', col='phenotype_score_group',
            col_wrap=min(2, big['phenotype_score_group'].nunique()), sharey=False)
plt.savefig(a.out, dpi=300)
print(f'{len(big)} weights from {len(dfs)} files -> {a.out}')
