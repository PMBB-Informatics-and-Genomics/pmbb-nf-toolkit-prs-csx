#!/usr/bin/env python
"""Concatenate the per-chromosome PRS-CSx posterior effect files of one ancestry (or META).

Output columns: CHR RSID POS A1 A2 PGS, or PGS.1..PGS.K when the file holds K posterior samples
(--write_pst=True with --meta=True). With --b38, CHR and POS come from the b38 column of the SNP
map (PRS-CSx writes the LD panel's positions, GRCh37 for the upstream panels).
"""
import argparse
import os
import sys

import pandas as pd

BASE = ['CHR', 'RSID', 'POS', 'A1', 'A2']

p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument('--out', required=True)
p.add_argument('--b38', action='store_true', help='convert CHR/POS to GRCh38 with the SNP map')
p.add_argument('--ld-panel-type', choices=['1kg', 'ukbb'], default='1kg')
p.add_argument('--snp-map', help='SNP map file (default: from $PRSCSX_SNP_MAP_DIR)')
p.add_argument('files', nargs='+')
a = p.parse_args()

df = pd.concat([pd.read_csv(f, sep='\t', header=None, dtype={1: str, 3: str, 4: str}) for f in a.files])
df = df.sort_values(by=[0, 2], kind='mergesort')
n_scores = df.shape[1] - len(BASE)
score_cols = ['PGS'] if n_scores == 1 else [f'PGS.{i}' for i in range(1, n_scores + 1)]
df.columns = BASE + score_cols

if a.b38:
    path = a.snp_map
    if not path:
        d = os.environ.get('PRSCSX_SNP_MAP_DIR') or sys.exit('PRSCSX_SNP_MAP_DIR is not set and --snp-map was not given')
        path = os.path.join(d, f'snpinfo_mult_{a.ld_panel_type}_hm3_map_b37_b38.gz')
    snp = pd.read_csv(path, sep='\t', usecols=['SNPINFO_ID', 'b38_CHR_BP']).rename(columns={'SNPINFO_ID': 'RSID'})
    snp[['CHR', 'POS']] = snp['b38_CHR_BP'].str.split(':', expand=True)
    df = df.drop(columns=['CHR', 'POS']).merge(snp[['RSID', 'CHR', 'POS']], on='RSID', how='inner')
    df = df[BASE + score_cols]

df.to_csv(a.out, sep='\t', index=False)
print(f'{len(df)} SNPs, {n_scores} score column(s) in {a.out}')
