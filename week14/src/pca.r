#!/usr/bin/env Rscript
#
# pca.r: PCA of an RNA-seq count matrix with switchable QC stages
#        and optional DE-based gene selection.
#
# Usage: Rscript src/pca.r [flags]   (see --help)

# Defaults (override with flags):
counts_file = "counts/gene_counts.csv"
design_file = "design.csv"
edger_file  = "edger.csv"
outdir      = "plots"

