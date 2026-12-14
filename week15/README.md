# RNA-seq functional analysis

This analysis compares dexamethasone-treated samples (Dex) with controls (Ctrl), extending the previous RNA-seq visualization work from individual genes to enriched Gene Ontology Biological Process (GO BP) terms. The enrichment uses genes with FDR < 0.05 and |log2 fold change| > 1, with all tested genes as the background.

## Results and interpretation

### GO BP enrichment dot plot

![GO BP enrichment dot plot comparing dexamethasone and control](results/go_dotplot.png)

Each panel shows terms enriched among genes higher in Dex (top) or lower in Dex (bottom). The x-axis is the fraction of input genes associated with the term; larger points indicate more genes, and color indicates the adjusted p-value (more significant values are yellow).

The Dex-up gene set is enriched for adhesion, actin-related, muscle-system, and extracellular-matrix/structure organization terms. The Dex-down gene set is enriched for vasculature and developmental growth, cell movement, epithelial proliferation, and neuronal guidance terms. These are associations among the selected genes, not proof that dexamethasone directly activates or suppresses each process.

### GO term–gene chord diagram

![Chord diagram linking representative GO BP terms to their associated genes](results/go_chord.png)

The diagram links representative, non-redundant enriched terms to genes in those terms. Gene-sector color encodes log2 fold change (orange = higher in Dex; blue = lower in Dex); ribbon connections show term membership, not physical or regulatory interactions. This view highlights genes shared across multiple selected terms and helps show which genes contribute to the enrichment patterns.

### Enriched-term expression heatmap

![Heatmap of mean gene expression z-scores for enriched GO BP terms](results/go_heatmap.png)

Rows are enriched terms and columns are individual samples. Each cell is the mean of the per-gene standardized log2 expression values for genes in that term; orange indicates relatively higher expression and blue relatively lower expression. Dex-up terms generally show higher values in Dex samples, while Dex-down terms show the reverse. The bar at right gives the number of genes represented in each term. Because the terms were selected using the same differential-expression results, this heatmap illustrates the selected patterns rather than serving as independent validation.
