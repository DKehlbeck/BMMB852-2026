# Generating and comparing PCA & heatmap plots for RNAseq data

The objective of this assignment is to generate PCA and heatmaps from a design file and count matrix. Additional steps were taken to compare the plots before and after accounting for deg using Edger.

Edger was selected over deseq based on the results in [last week's assignment](https://github.com/DKehlbeck/BMMB852-2026/tree/main/week13).

## Overview

The underlying data originates from the following paper:
Himes BE, et al. (2014). [RNA-Seq Transcriptome Profiling Identifies CRISPLD2 as a Glucocorticoid Responsive Gene that Modulates Cytokine Function in Airway Smooth Muscle Cells](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0099625). PLoS One. 9(6): e99625.

Four primary lung cell lines, from 4 male donors, were either treated as a control or with 1 µM dexamethasone (DEX) glucocorticoid as a model for anti asthma medication followed by RNAseq to look for differential gene expression in response to DEX. 

The sequencing reads for each cell (N61311, N052611, N080611, N061011), and condition (Ctrl, Dex) are provided below:

```bash
xan view design.csv
```

```bash
Displaying 4 cols from 8 rows of design.csv
┌───┬────────────┬───────┬──────────┬──────────────┐
│ - │ srr        │ group │ celltype │ sample       │
├───┼────────────┼───────┼──────────┼──────────────┤
│ 0 │ SRR1039508 │ Ctrl  │ N61311   │ Ctrl_N61311  │
│ 1 │ SRR1039512 │ Ctrl  │ N052611  │ Ctrl_N052611 │
│ 2 │ SRR1039516 │ Ctrl  │ N080611  │ Ctrl_N080611 │
│ 3 │ SRR1039520 │ Ctrl  │ N061011  │ Ctrl_N061011 │
│ 4 │ SRR1039509 │ Dex   │ N61311   │ Dex_N61311   │
│ 5 │ SRR1039513 │ Dex   │ N052611  │ Dex_N052611  │
│ 6 │ SRR1039517 │ Dex   │ N080611  │ Dex_N080611  │
│ 7 │ SRR1039521 │ Dex   │ N061011  │ Dex_N061011  │
└───┴────────────┴───────┴──────────┴──────────────┘
```

Scripts to generate a PCA plot and Heatmap for the RNAseq data, both raw counts and statisticially significant genes were made. Overall these scripts reproduce the results from class where the PCA plot showed clustering of the Control and Dexamethasone conditions seperately, and the N080611 cells clustering independently from the other cells for each respsetcive conditions. Additional changes were implemented not present in the class example plotting scripts. Specifically, additional flags were included in the pca.r and heatmap.r scripts here, 
## Execution
Requiured dependency: 
```bash
pixi add bioconductor-complexheatmap
```
Download the reference files and necessary scripts:

```bash
make download
```

Run edger to generate differentially expressed gene coutns with FDR.
```bash
Rscript src/edger.r -c gene_counts.csv -d design.csv
```

### PCA flags
Use the following to generate PCA plots based on a RNAseq read count matrix (with or without FDR columns). The pca.r script accepts either `gene_counts.csv` or `edger.csv`, using `design.csv` to order the sample columns and annotate them

```bash
Rscript src/pca.r
```


| Flag | Values | Default | Purpose |
|---|---|---|---|
| `--filter` | `none`, `filterByExpr` | `filterByExpr` | Low-count filter. |
| `--min-count` | integer | `10` | Minimum count passed to the filter. |
| `--norm` | `none`, `tmm` | `tmm` | Library-size normalization using edgeR TMM factors. |
| `--transform` | `none`, `logcpm`, `vst` | `logcpm` | Transformation applied after normalization. |
| `--scale` | flag, `on/off` behavior | off | Scale each gene to unit variance in `prcomp`. |
| `--stat` | `none`, `fdr`, `pvalue` | `none` | Statistic used to select genes. |
| `--cutoff` | number | `0.05` | Threshold applied to the selected statistic. |
| `--direction` | `lt`, `gt` | `lt` | `lt` keeps values below the cutoff; `gt` keeps values at or above it. |
| `-c`, `--counts` | file path | `gene_counts.csv` | Input RNA-seq count matrix. |
| `-d`, `--design` | file path | `design.csv` | Input sample design matrix. |
| `-o`, `--output` | output prefix | `plots/pca` | Prefix for PNG and PDF output. |

### Heatmap flags
To generate heapmaps use the following command and flags based on an input RNAseq count matrix and design file. The same input files are accepted as the previous pca.r script

```bash
Rscript src/heatmap.r
```

Use `--genes` with a comma-separated list to ensure named genes are included
and labeled alongside the most-variable genes. Names are matched against the
count table's `name` column; they must be present after filtering and have
variation across samples. Requested genes still obey an explicitly supplied
FDR filter and can make the final set larger than `--max-genes`.
Use `--cell-values counts` or `--cell-values zscore` to print values inside
each heatmap tile; tile colors continue to represent Z-scores. Cell labels are
shown only for heatmaps with at most 40 rows, and are automatically omitted for
larger plots. `counts` displays the values in the input matrix (raw counts for
`gene_counts.csv`, normalized values for `edger.csv`).

| Flag | Values | Default | Purpose |
|---|---|---|---|
| `-c`, `--counts` | file path | `gene_counts.csv` | Input gene counts or edgeR results table. |
| `-d`, `--design` | file path | `design.csv` | Sample order and annotation values. |
| `-o`, `--output` | basename or filename | `plots/heatmap.pdf` | Save both `<name>.pdf` and `<name>.png` using this basename. |
| `-f`, `--fdr` | number from 0 to 1 | off | Keep rows with `FDR` strictly below this cutoff. |
| `-g`, `--genes` | comma-separated names | off | Ensure these genes are included alongside the most-variable genes. |
| `-n`, `--max-genes` | integer of at least 2 | `1000` | Target heatmap size; most-variable genes fill remaining slots after requested genes. |
| `--cell-values` | `none`, `counts`, `zscore` | `none` | Label each tile with input values or Z-scores when at most 40 rows are plotted. |
| `--color-by` | design column | `group` | Design column used to annotate samples. |
| `-z`, `--zlimit` | positive number | `2` | Cap the Z-score color scale at this value. |
| `-w`, `--width` | positive number | `9` | Plot width in inches. |
| `--height` | positive number | `6` | Plot height in inches. |


### Comparisonons
#### PCA QC step comparisons
**A: Raw gene_counts, no filtering, no normalization, no transform**
```bash
Rscript src/pca.r --filter none --norm none --transform none --stat none -o plots/pca_A
```
<img src="plots/pca_A.png" alt="PCA A: Raw counts without preprocessing" width="50%">



**B: Gene_counts with all preprocessing (filterByExpr + TMM + log2 CPM)**
```bash
Rscript src/pca.r --filter filterByExpr --norm tmm --transform logcpm --stat none -o plots/pca_B
```
<img src="plots/pca_B.png" alt="PCA B: Filtered, TMM-normalized log2 CPM" width="50%">

When we compare this to the previous class results we see there is both similar scaling and clustering for the raw, filtered, and normallized counts, before any differential gene expression analysis.

<img src="plots/class_pca.png" alt="Class PCA example" width="50%">


**C: genes from edger.csv, no low-count filtering, no FDR cutoff**
```bash
Rscript src/pca.r --filter none --stat fdr --direction gt --cutoff 0 -o plots/pca_C
```
<img src="plots/pca_C.png" alt="PCA C: EdgeR genes without low-count or FDR filtering" width="50%">

**D: Genes from edger.csv, with filtering and an FDR cutoff**
```bash
Rscript src/pca.r --filter filterByExpr --stat fdr --direction lt --cutoff 0.05 -o plots/pca_D
```
<img src="plots/pca_D.png" alt="PCA D: Filtered EdgeR genes with FDR below 0.05" width="50%">

When compare this with the plots from the class example, the plots appear slightly differently. This could be due to underylign differences in the Deseq2 vs Edger, however the scales of the two plots are within similar ranges, but plotted on different dimensions which may be the primariy difference.
<img src="plots/class_pca_fdr.png" alt="Class PCA with FDR filtering" width="50%">


### Heatmap filtering comparisons
A: All genes in heatmap (capped at 500)
```bash
Rscript src/heatmap.r -c gene_counts.csv -o plots/heatmap_A
```
<img src="plots/heatmap_A.png" alt="Heatmap A: Gene counts" width="50%">

B: All genes after normalization within edger, but no FDR filtering for significantally differentially expressed genes
```bash
Rscript src/heatmap.r -c edger.csv -o plots/heatmap_B
```
<img src="plots/heatmap_B.png" alt="Heatmap B: edgeR counts without FDR filtering" width="50%">


C: Edger classified differnetially expressed genes, top 500 most variable genes
```bash
Rscript src/heatmap.r -c edger.csv -f 0.05 -o plots/heatmap_C
```
<img src="plots/heatmap_C.png" alt="Heatmap C: edgeR counts with FDR filtering" width="50%">

D: Top 27 highest differentially expressed genes 
```bash
Rscript src/heatmap.r -d design.csv -c edger.csv -f 0.05 -n 27 -o plots/heatmap_top27
```
<img src="plots/heatmap_top27.png" alt="Heatmap D: Top 27 genes" width="50%">

### Heatmap select genes
To implement a new feature, and investigate the genes specifically mentioned as being differentially expressed in the paper, the following command & flags were used to filter for the specific genes mentioned in the text:

```bash
Rscript src/heatmap.r -c edger.csv -f 0.05 -g "DUSP1,KLF15,PER1,TSC22D3,C7,CCDC69,CRISPLD2" -o plots/heatmap_targets
```

Looking at this data we can confirm DUSP1, KLF15, PER1, TSC22D3, C7, CCDC69, CRISPLD2, were all differentially upregulated and included on a single plot, independently validating their results.
<img src="plots/heatmap_targets.png" alt="Heatmap of selected differentially expressed genes" width="50%">


To consider the read counts of these individual samples another flag, --cell-values counts was used to overlay the read count information over the z-score colored heatmap cells, all of which pass the eye test, though Dex control conditions have a bit lower expression which is not seen in their Dex treated counterparts.
```bash
Rscript src/heatmap.r -c edger.csv -f 0.05 -g "DUSP1,KLF15,PER1,TSC22D3,C7,CCDC69,CRISPLD2" -n 7 --cell-values counts -o plots/heatmap_targets_counts
```
<img src="plots/heatmap_targets_counts.png" alt="Selected-gene heatmap with input values labeled in each cell" width="50%">