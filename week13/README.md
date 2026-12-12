# Evaluating simulated RNA-seq differential expression analysis

## Overview

The objective of this assignment was to investigate different differential gene expression analysis tools using simulated RNAseq data and compute accuracy of each method based on known, simulated RNAseq data.

The workflow has three outputs:

| File | Produced by | Purpose |
|---|---|---|
| `simulated_counts.csv` | `src/simulate_counts.r` | Simulated count matrix and known gene states |
| `edger.csv`, `deseq2.csv` | `src/edger.r`, `src/deseq2.r` | Differential-expression results |
| `deg_summary.csv` | `src/summarize_deg.r` | TP, FP, TN, and FN counts for each method |
| `combined_deg.csv` | `src/combine_deg.py` | Side-by-side method results and classifications |

## Execution

### Run the complete workflow

```bash
make all
```

`make all` performs the following steps:

1. Downloads the three course R scripts and runs the simulator
2. Runs edgeR and DESeq2
3. Recreates `deg_summary.csv` for one clean set of results
4. Creates `combined_deg.csv`

### Run individual steps

| Make target | Command | Main outputs |
|---|---|---|
| `make info` | Lists targets | Console help |
| `make download` | Downloads scripts and simulates counts | `src/*.r`, `simulated_counts.csv`, `simulated_design.csv` |
| `make expression` | Runs edgeR and DESeq2 | `edger.csv`, `deseq2.csv` |
| `make summarize_deg` | Recreates the confusion-matrix summary | `deg_summary.csv` |
| `make combine_deg` | Combines both result tables | `combined_deg.csv` |
| `make clean` | Removes generated CSV files | No generated CSV results |

### Direct script execution

The Make targets include these commands:

Generate simulated RNAseq data
```bash
Rscript src/simulate_counts.r
```

Execute edger deg analysis on simulated RNAseq data wiht related design file
```bash
Rscript src/edger.r -c simulated_counts.csv -d simulated_design.csv
```

Execute deseq2 deg analysis on simulated RNAseq data wiht related design file
```bash
Rscript src/deseq2.r -c simulated_counts.csv -d simulated_design.csv
```


Summarize each deg matrix explicitly or run the Make target:

```bash
Rscript src/summarize_deg.r edger.csv deg_summary.csv
Rscript src/summarize_deg.r deseq2.csv deg_summary.csv
make summarize_deg
```

The summarizer uses column 2 as the known state and column 10 as FDR. It treats
the following as:

- **TP:** `changed` and FDR `< 0.05`
- **FP:** `unchanged` and FDR `< 0.05`
- **TN:** `unchanged` and FDR `>= 0.05`
- **FN:** `changed` and FDR `>= 0.05`

The R script will append a result column when called more than once. The
`make summarize_deg` target removes `deg_summary.csv` first so that this Make
workflow always replaces stale results rather than creating duplicate columns.
To add a separate run manually, pass the same output file and call the R script
again for each result CSV.

Combine the tested genes and classifications:

```bash
py src/combine_deg.py
```

The Python script requires matching `id`, `status`, `filter`, FDR, and sample
columns in both inputs. It writes `combined_deg.csv` with `edger_class` and
`deseq2_class`. Genes absent from one method are assigned `not_tested`.

## Analysis

### Classification rules

The known simulation state provides the truth label. FDR is the method's
adjusted P-value, and significance is confirmed at FDR `< 0.05`.

### Representative false calls

Filtering visualization to print out genes and read counts for simulated data with incorrect results.
```bash
xan search -s edger_class,deseq2_class FP combined_deg.csv | xan view --all
```
Output:
![False-positive and false-negative gene comparisons](images/false_results_130021.png)

Across false positive results, the tools after normalization have similar normalized read count data, but dissimilar FDRs leading to different or both incorrect false calls. 

A trend is clear that noisy single samples are influencing the overall calls from deseq2.  


### Performance scores

Raw counts can be combined into a single score. One useful score is the
[Matthews Correlation Coefficient (MCC)](https://bioconductor.org/packages/release/bioc/vignettes/compcodeR/inst/doc/compcodeR.html#matthews-correlation-coefficient).

```text
MCC = (TP*TN - FP*FN) /
      sqrt((TP+FP)*(TP+FN)*(TN+FP)*(TN+FN))
```

MCC considers all four categories and ranges from `-1` (complete disagreement) to `+1` (perfect classification). It is generally more informative for this sparse classification problem than plain accuracy, because most genes are correctly unchanged and accuracy can be inflated by TNs.

Other useful measures are sensitivity (`TP/(TP+FN)`), specificity (`TN/(TN+FP)`), precision (`TP/(TP+FP)`), and F1 (`2TP/(2TP+FP+FN)`).


### Stored result counts

The repository contains two completed simulations:

| Metric | edgeR trial 1 | DESeq2 trial 1 | edgeR trial 2 | DESeq2 trial 2 |
|---|---:|---:|---:|---:|
| TP | 63 | 80 | 69 | 79 |
| FP | 2 | 9 | 6 | 16 |
| TN | 2,102 | 2,662 | 2,145 | 2,734 |
| FN | 56 | 66 | 67 | 78 |
| Total tested | 2,223 | 2,817 | 2,287 | 2,907 |

The differing tested totals are method-dependent: edgeR uses `filterByExpr`, while DESeq2 drops rows with a total count below 10. Both methods also retain only enough genes to form a valid test.

| Trial | edgeR MCC | DESeq2 MCC | edgeR accuracy | DESeq2 accuracy |
|---|---:|---:|---:|---:|
| 1 | 0.7060 | 0.6902 | 97.39% | 97.34% |
| 2 | 0.6700 | 0.6323 | 96.81% | 96.77% |

Across these runs, edgeR averaged 66 TP, 4 FP, 2,123.5 TN, and 61.5 FN. DESeq2 averaged 79.5 TP, 12.5 FP, 2,698 TN, and 72 FN. Percentages are not comparable directly because the methods test different numbers of genes.

### Which method is more accurate?

edgeR is more accurate for these simulations. It has fewer false positives in both trials (2 versus 9, and 6 versus 16) and a higher MCC (0.706 versus 0.690 in trial 1; 0.670 versus 0.632 in trial 2). Its specificity is also higher, while accuracies are nearly equal because unchanged genes dominate the result.

DESeq2 identifies slightly more true positives in trial 1 (80 versus 63), but it also produces more false positives and false negatives. The two-trial result supports edgeR as the better overall classifier here, as shown by MCC rather than accuracy or TP count alone.

