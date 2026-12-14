# RNA-seq functional analysis

This assignments objective was to visualize functional pathway enrichment in RNAseq data.

The underlying data and explanation can be found [in last weeks repository](https://github.com/DKehlbeck/BMMB852-2026/tree/main/week14), but is copied for convienece:

"The underlying data originates from the following paper:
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

"

This analysis compares dexamethasone-treated samples (Dex) with controls (Ctrl), extending the previous RNA-seq visualization work from individual genes to enriched Gene Ontology Biological Process (GO BP) terms. The enrichment uses genes with FDR < 0.05 and |log2 fold change| > 1, with all tested genes as the background.


## Execution

Download data files and scripts and generate normalized gene counts with FDR values for signifigance:

```bash
make download 
```

Make GO pathway enrichment using g:Profiler. Specifically, a set of either up regulated (FDR < 0.05, log2FC > 1) or downregulated (FDR < 0.05, log2FC < -1) genes are used to build matrix containing GO terms, ratios of genes included, signfigance, and directionality (up/down regulated). This data is used to genereate subsequent plots

```bash
make enrichment
```

Generate plot (generates a heatmap, dot plot and cord plot to visualize pathways and gene contributions to each)

```bash
make plots
```

## Results and interpretation

### Enriched-term expression heatmap

![Heatmap of mean gene expression z-scores for enriched GO BP terms](results/go_heatmap.png)

In a heat map visualizing up/down regulation of different functional processes, we see that extracellular matrix organization, cell adhesion and muscle/actin processes had higher mean expression in Dex than in control, while terms for cell migration and motility, epithelial proliferation, developmental growth, vasculature development and axon guidance had lower expression. Additionally, this is observed consistently across cell type replicates.
### GO BP enrichment dot plot

![GO BP enrichment dot plot comparing dexamethasone and control](results/go_dotplot.png)

We see that Dex treated samples of the upreglated processes, cell adhesion was strongly enriched. Conversely factors associated with vasculature development were strongly downregulated in dex treated cells.

### GO term–gene chord diagram

![Chord diagram linking representative GO BP terms to their associated genes](results/go_chord.png)

When we look at the 3 GO terms supported by up and downregualted genes respectively,again cell adhesion and cell developmenet/proliferation assoicate with dexamethose treatment. The cords show which genes are annotated to each GO term, and genes were choses based on the highest log2FC of genes contributing to that category. KFL15 and DUSP1 were both genes mentioned explicity in the paper and their contributions to differential pathway expression is reflected here as well.
