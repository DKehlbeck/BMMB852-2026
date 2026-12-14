# Usage: Rscript src/chordplot.r
# Chord plot: representative, non-redundant GO terms (up and down) <-> genes colored by log2FC
suppressPackageStartupMessages({
  library(circlize)
  library(ComplexHeatmap)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
})

n_per_dir <- 3     # terms per direction
max_jacc  <- 0.4   # skip a term if gene overlap with a chosen term >= this
n_genes   <- 30    # cap on genes displayed (largest |log2FC| kept)

go  <- read_csv("results/go_enrichment.csv", show_col_types = FALSE)
deg <- read_csv("edger.csv", show_col_types = FALSE)

# ---- pick the best non-redundant terms within one direction ----
pick_terms <- function(df, n, max_jacc) {
  df   <- arrange(df, p.adjust)
  sets <- strsplit(df$geneID, "/")
  keep <- integer(0)
  for (i in seq_len(nrow(df))) {
    ok <- all(vapply(keep, function(j)
      length(intersect(sets[[i]], sets[[j]])) / length(union(sets[[i]], sets[[j]])) < max_jacc,
      logical(1)))
    if (ok) keep <- c(keep, i)
    if (length(keep) == n) break
  }
  df[keep, ]
}

top <- bind_rows(lapply(c("Up in Dex", "Down in Dex"),
                        \(d) pick_terms(filter(go, direction == d), n_per_dir, max_jacc)))
cat("Terms shown:\n"); print(select(top, direction, Description, p.adjust, Count))

# ---- gene-term links ----
fc <- deg |> select(gene = name, log2FC) |> distinct(gene, .keep_all = TRUE)

links <- top |>
  select(term = Description, geneID) |>
  separate_rows(geneID, sep = "/") |>
  rename(gene = geneID) |>
  left_join(fc, by = "gene")

keep_genes <- links |> distinct(gene, log2FC) |>
  arrange(desc(abs(log2FC))) |> slice_head(n = n_genes) |> arrange(desc(log2FC))

links <- links |> filter(gene %in% keep_genes$gene) |> mutate(value = 1)

# ---- colors ----
term_order <- unique(top$Description)[unique(top$Description) %in% links$term]
term_cols  <- setNames(grDevices::hcl.colors(length(term_order), "Dark 3"), term_order)

lim <- max(abs(keep_genes$log2FC))
col_fun   <- colorRamp2(c(-lim, 0, lim), c("#0072B2", "white", "#D55E00"))
gene_cols <- setNames(col_fun(keep_genes$log2FC), keep_genes$gene)

grid_cols <- c(gene_cols, term_cols)
link_cols <- adjustcolor(term_cols[links$term], alpha.f = 0.55)

term_labels <- setNames(str_wrap(term_order, 22), term_order)

# ---- draw ----
dir.create("results", showWarnings = FALSE)
png("results/go_chord.png", width = 3000, height = 3000, res = 300)

circos.clear()
circos.par(
  canvas.xlim = c(-1.5, 1.5), canvas.ylim = c(-1.5, 1.5),
  gap.after = c(rep(1.5, nrow(keep_genes) - 1), 8, rep(1.5, length(term_order) - 1), 8)
)

chordDiagram(
  links[, c("gene", "term", "value")],
  grid.col = grid_cols,
  col = link_cols,
  order = c(keep_genes$gene, term_order),
  annotationTrack = "grid",
  preAllocateTracks = list(track.height = 0.12),
  annotationTrackHeight = 0.05
)

circos.trackPlotRegion(track.index = 1, bg.border = NA, panel.fun = function(x, y) {
  s <- CELL_META$sector.index
  if (s %in% names(term_labels)) {
    circos.text(CELL_META$xcenter, CELL_META$ylim[1], s,
                cex = 0.75, font = 2)
  } else {
    circos.text(CELL_META$xcenter, CELL_META$ylim[1], s,
                facing = "clockwise", niceFacing = TRUE, adj = c(0, 0.5), cex = 0.55)
  }
})

lgd <- Legend(title = "Gene log2FC\n(Dex vs Ctrl)", col_fun = col_fun)
draw(lgd, x = unit(4, "mm"), y = unit(4, "mm"), just = c("left", "bottom"))

invisible(dev.off())
cat("Wrote results/go_chord.png\n")