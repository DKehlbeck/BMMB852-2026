# Usage: Rscript src/enrich.r
# GO Biological Process enrichment via g:Profiler (gprofiler2), no local annotation DBs
suppressPackageStartupMessages({
  library(gprofiler2)
  library(dplyr)
  library(readr)
})

dir.create("results", showWarnings = FALSE)

deg <- read_csv("edger.csv", show_col_types = FALSE) |>
  mutate(ensembl = sub("\\.\\d+$", "", id))   # ENSG00000125148.9 -> ENSG00000125148

universe <- unique(deg$ensembl)               # every gene edgeR tested
up   <- deg |> filter(FDR < 0.05, log2FC >  1) |> pull(ensembl) |> unique()
down <- deg |> filter(FDR < 0.05, log2FC < -1) |> pull(ensembl) |> unique()
cat("Up:", length(up), " Down:", length(down), " Universe:", length(universe), "\n")

gres <- gost(
  query             = list(`Up in Dex` = up, `Down in Dex` = down),
  organism          = "hsapiens",
  sources           = "GO:BP",
  custom_bg         = universe,      # use the tested genes as background
  domain_scope      = "custom",
  correction_method = "fdr",         # Benjamini-Hochberg
  evcodes           = TRUE,          # return the genes behind each term
  significant       = TRUE
)

if (is.null(gres)) stop("g:Profiler returned no significant terms")

sym <- setNames(deg$name, deg$ensembl)

res <- gres$result |>
  filter(term_size >= 10, term_size <= 500) |>
  rowwise() |>
  mutate(geneID = paste(sym[strsplit(intersection, ",")[[1]]], collapse = "/")) |>
  ungroup() |>
  transmute(
    ID          = term_id,
    Description = term_name,
    GeneRatio   = paste0(intersection_size, "/", query_size),
    ratio       = intersection_size / query_size,
    pvalue      = p_value,      # already FDR-corrected by g:Profiler
    p.adjust    = p_value,
    geneID,
    Count       = intersection_size,
    direction   = query
  )

write_csv(res, "results/go_enrichment.csv")
cat("Wrote results/go_enrichment.csv with", nrow(res), "terms\n")
print(count(res, direction))
