# Usage: Rscript src/enrich.r
suppressPackageStartupMessages({
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(dplyr)
  library(readr)
})

dir.create("results", showWarnings = FALSE)

deg <- read_csv("edger.csv", show_col_types = FALSE) |>
  mutate(ensembl = sub("\\.\\d+$", "", id))   # strip version: ENSG00000125148.9 -> ENSG00000125148

# Universe = every gene edgeR tested (the correct background for enrichment)
universe <- unique(deg$ensembl)

# log2FC > 0 means higher in Dex (MT2A: baseMeanB > baseMeanA, log2FC = +2.2)
up   <- deg |> filter(FDR < 0.05, log2FC >  1) |> pull(ensembl) |> unique()
down <- deg |> filter(FDR < 0.05, log2FC < -1) |> pull(ensembl) |> unique()
cat("Up:", length(up), " Down:", length(down), " Universe:", length(universe), "\n")

run_go <- function(genes, direction) {
  ego <- enrichGO(
    gene          = genes,
    universe      = universe,
    OrgDb         = org.Hs.eg.db,
    keyType       = "ENSEMBL",
    ont           = "BP",
    pAdjustMethod = "BH",
    pvalueCutoff  = 0.05,
    qvalueCutoff  = 0.2,
    readable      = TRUE            # geneID column uses gene symbols
  )
  ego <- simplify(ego, cutoff = 0.7) # collapse redundant GO terms
  as.data.frame(ego) |> mutate(direction = direction)
}

res <- bind_rows(run_go(up, "Up in Dex"), run_go(down, "Down in Dex")) |>
  mutate(
    # GeneRatio is a string like "25/310": annotated genes / input genes with any annotation
    ratio = sapply(strsplit(GeneRatio, "/"), \(x) as.numeric(x[1]) / as.numeric(x[2]))
  )

write_csv(res, "results/go_enrichment.csv")
cat("Wrote results/go_enrichment.csv with", nrow(res), "terms\n")
