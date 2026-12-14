# Usage: Rscript src/GOheatmap.r
# Heatmap of mean gene z-scores per enriched GO term (up and down in Dex)
suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(dplyr)
  library(readr)
  library(stringr)
})

n_per_dir <- 10   # terms shown per direction

go     <- read_csv("results/go_enrichment.csv", show_col_types = FALSE)
deg    <- read_csv("edger.csv", show_col_types = FALSE)
design <- read_csv("design.csv", show_col_types = FALSE)

# keep samples in group order (Ctrl first, then Dex)
design  <- design |> arrange(factor(group, levels = c("Ctrl", "Dex")))
samples <- design$sample
stopifnot(all(samples %in% names(deg)))

# ---- gene-level z-scores (log2 expression, scaled per gene across samples) ----
expr <- deg |>
  filter(!is.na(name), name != "") |>
  distinct(name, .keep_all = TRUE)
mat <- log2(as.matrix(expr[, samples]) + 1)
rownames(mat) <- expr$name
z <- t(scale(t(mat)))
z <- z[complete.cases(z), , drop = FALSE]   # drop genes with zero variance

# ---- pick top terms per direction ----
top <- go |>
  group_by(direction) |>
  arrange(p.adjust, .by_group = TRUE) |>
  slice_head(n = n_per_dir) |>
  ungroup()

# ---- mean z-score per term x sample ----
term_mat <- t(sapply(seq_len(nrow(top)), function(i) {
  genes <- intersect(strsplit(top$geneID[i], "/")[[1]], rownames(z))
  colMeans(z[genes, samples, drop = FALSE])
}))
rownames(term_mat) <- make.unique(str_wrap(top$Description, 45))

row_dir <- factor(top$direction, levels = c("Up in Dex", "Down in Dex"))
group   <- factor(design$group, levels = c("Ctrl", "Dex"))

# ---- annotations ----
top_anno <- HeatmapAnnotation(
  Group = group,
  col = list(Group = c(Ctrl = "#999999", Dex = "#D55E00")),
  show_annotation_name = FALSE
)
right_anno <- rowAnnotation(
  `Genes in term` = anno_barplot(top$Count, gp = gpar(fill = "grey40"), width = unit(2, "cm"))
)

col_fun <- colorRamp2(c(-1.5, 0, 1.5), c("#0072B2", "white", "#D55E00"))

ht <- Heatmap(
  term_mat,
  name = "mean\nz-score",
  col = col_fun,
  row_split = row_dir,
  column_split = group,
  cluster_columns = FALSE,
  cluster_row_slices = FALSE,
  top_annotation = top_anno,
  right_annotation = right_anno,
  row_names_side = "left",
  row_names_gp = gpar(fontsize = 9),
  row_title_gp = gpar(fontsize = 11, fontface = "bold"),
  column_names_gp = gpar(fontsize = 9),
  column_title = NULL,
  border = TRUE
)

dir.create("results", showWarnings = FALSE)
png("results/go_heatmap.png", width = 11, height = 9, units = "in", res = 300)
draw(ht, padding = unit(c(5, 5, 5, 5), "mm"))
invisible(dev.off())
cat("Wrote results/go_heatmap.png\n")
