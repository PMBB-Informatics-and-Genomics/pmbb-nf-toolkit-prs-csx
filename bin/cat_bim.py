#!/usr/bin/env python
"""Concatenate per-ancestry .bim files into one, drop duplicate rows, sort by CHR then BP."""
import argparse

import pandas as pd

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--out', required=True)
p.add_argument('bims', nargs='+')
a = p.parse_args()

df = pd.concat([pd.read_csv(f, sep='\t', header=None, dtype={4: str, 5: str}) for f in sorted(a.bims)])
df = df.drop_duplicates(keep='first').sort_values(by=[0, 3, 1], kind='mergesort')
df.to_csv(a.out, sep='\t', index=False, header=False)
print(f'{len(df)} SNPs in {a.out}')
