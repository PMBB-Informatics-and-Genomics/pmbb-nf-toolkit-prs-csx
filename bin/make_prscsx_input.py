#!/usr/bin/env python
"""Make the PRS-CSx summary statistics input and a target .bim file from one GWAS sumstats file.

Sumstats variants are matched to PRS-CSx SNP IDs (HapMap3 rsIDs) by CHR:BP in the given genome
build, using the SNP map in $PRSCSX_SNP_MAP_DIR (snpinfo_mult_<panel>_hm3_map_b37_b38.gz,
columns SNPINFO_ID, b37_CHR_BP, b38_CHR_BP) unless --snp-map is given.

Writes <ancestry>.<pheno>.<score_group>.PRScsx_input.txt (SNP A1 A2 BETA|OR P|SE) and
<ancestry>.<pheno>.<score_group>.bim_file.bim.
"""
import argparse
import gzip
import os
import sys

import pandas as pd


def parse_args(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--sumstats', required=True)
    p.add_argument('--ancestry', required=True)
    p.add_argument('--pheno', required=True)
    p.add_argument('--score-group', required=True)
    p.add_argument('--chr-col', required=True)
    p.add_argument('--pos-col', required=True)
    p.add_argument('--a1-col', required=True)
    p.add_argument('--a2-col', required=True)
    p.add_argument('--quant-col', required=True, help='beta or OR column for quantitative traits')
    p.add_argument('--bin-col', required=True, help='beta or OR column for binary traits (used when present)')
    p.add_argument('--p-se-col', required=True, help='p-value or standard error column')
    p.add_argument('--genome-build', required=True, choices=['b37', 'b38'])
    p.add_argument('--ld-panel-type', required=True, choices=['1kg', 'ukbb'])
    p.add_argument('--snp-map', help='SNP map file (default: from $PRSCSX_SNP_MAP_DIR)')
    return p.parse_args(argv)


def default_snp_map(panel):
    d = os.environ.get('PRSCSX_SNP_MAP_DIR')
    if not d:
        sys.exit('PRSCSX_SNP_MAP_DIR is not set and --snp-map was not given')
    return os.path.join(d, f'snpinfo_mult_{panel}_hm3_map_b37_b38.gz')


def sniff_sep(path):
    """Tab, comma or whitespace, from the header line (the legacy code let pandas sniff)."""
    opener = gzip.open if open(path, 'rb').read(2) == b'\x1f\x8b' else open
    with opener(path, 'rt') as fh:
        header = fh.readline()
    if '\t' in header:
        return '\t'
    if ',' in header:
        return ','
    return r'\s+'


def detect_effect(merge, col):
    """Name the effect column OR (all >= 0) or BETA, and check the column name agrees."""
    kind = 'OR' if merge[col].min() >= 0 else 'BETA'
    if ('o' if kind == 'OR' else 'b') not in col.lower():
        sys.exit(f'Column renaming - could not detect OR vs BETA (column {col} looks like {kind})')
    return kind


def main(argv=None):
    a = parse_args(argv)
    prefix = f'{a.ancestry}.{a.pheno}.{a.score_group}'
    key = f'{a.genome_build}_CHR_BP'

    sumstats = pd.read_csv(a.sumstats, sep=sniff_sep(a.sumstats), dtype={a.p_se_col: str})
    snp = pd.read_csv(a.snp_map or default_snp_map(a.ld_panel_type), sep='\t', usecols=['SNPINFO_ID', key])

    # drop indels coded as I/D/-
    sumstats = sumstats[~sumstats[a.a1_col].isin(['I', 'D', '-', 'i', 'd'])].copy()
    sumstats[a.a1_col] = sumstats[a.a1_col].str.upper()
    sumstats[a.a2_col] = sumstats[a.a2_col].str.upper()
    sumstats = sumstats.dropna(subset=[a.chr_col, a.pos_col, a.a1_col, a.a2_col, a.p_se_col])

    # chr prefix off; non-numeric chromosomes (X, Y, MT) are not in the HapMap3 panels
    chrom = sumstats[a.chr_col].astype(str).str.replace('chr', '', regex=False)
    sumstats[a.chr_col] = pd.to_numeric(chrom, errors='coerce')
    sumstats = sumstats.dropna(subset=[a.chr_col])
    sumstats[a.chr_col] = sumstats[a.chr_col].astype(int)
    sumstats[a.pos_col] = sumstats[a.pos_col].astype(int)
    sumstats[key] = sumstats[a.chr_col].astype(str) + ':' + sumstats[a.pos_col].astype(str)

    merge = sumstats.merge(snp, how='inner', on=key)
    print(f'{len(sumstats)} sumstats variants, {len(merge)} matched to {a.ld_panel_type} SNP IDs by {key}')

    bim = merge[[a.chr_col, 'SNPINFO_ID', a.pos_col, a.a1_col, a.a2_col]].copy()
    bim.insert(2, 'zero', 0)
    bim = bim.sort_values(by=[a.chr_col, a.pos_col], kind='mergesort')
    bim.to_csv(f'{prefix}.bim_file.bim', sep='\t', index=False, header=False)

    if a.bin_col in merge.columns:
        effect_col = a.bin_col
    elif a.quant_col in merge.columns:
        effect_col = a.quant_col
    else:
        sys.exit('BETA or OR columns specified were not found in file')
    kind = detect_effect(merge, effect_col)
    print(f'effect column {effect_col} -> {kind}')

    p_vs_se = 'P' if merge[a.p_se_col].astype(float).max() <= 1 else 'SE'
    if ('p' if p_vs_se == 'P' else 's') not in a.p_se_col.lower():
        sys.exit(f'Column renaming - could not detect P vs SE (column {a.p_se_col} looks like {p_vs_se})')
    print(f'significance column {a.p_se_col} -> {p_vs_se}')

    out = merge[['SNPINFO_ID', a.a1_col, a.a2_col, effect_col, a.p_se_col]].dropna(subset=[effect_col])
    out.columns = ['SNP', 'A1', 'A2', kind, p_vs_se]
    out.to_csv(f'{prefix}.PRScsx_input.txt', sep='\t', index=False)


if __name__ == '__main__':
    main()
