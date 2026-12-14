# Usage: Rscript src/GOnetwork.r
# Term overlap network: nodes = GO terms, edges = gene-set Jaccard similarity
suppressPackageStartupMessages({
  library(igraph)
  library(ggraph)
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(stringr)
})

n_per_dir   <- 15    # terms per direction included as nodes
jacc_cutoff <- 0.2   # draw an edge if Jaccard similarity >= this
wrap_width  <- 22    # characters per label line
set.seed(42)         # reproducible layout

go <- read_csv("results/go_enrichment.csv", show_col_types = FALSE)

# ---- nodes: top terms per direction ----
nodes <- go |>
  group_by(direction) |>
  arrange(p.adjust, .by_group = TRUE) |>
  slice_head(n = n_per_dir) |>
  ungroup() |>
  mutate(
    name  = paste(direction, ID, sep = "|"),   # unique key (a term can appear in both directions)
    label = str_wrap(Description, wrap_width)
  ) |>
  select(name, label, direction, Count, p.adjust, geneID)

# ---- edges: Jaccard similarity between gene sets ----
sets <- setNames(strsplit(nodes$geneID, "/"), nodes$name)

pairs <- t(combn(nodes$name, 2))
edges <- data.frame(from = pairs[, 1], to = pairs[, 2], stringsAsFactors = FALSE)
edges$jaccard <- mapply(function(a, b) {
  length(intersect(sets[[a]], sets[[b]])) / length(union(sets[[a]], sets[[b]]))
}, edges$from, edges$to)
edges <- edges |> filter(jaccard >= jacc_cutoff)

cat("Nodes:", nrow(nodes), " Edges:", nrow(edges), "\n")
if (nrow(edges) == 0) stop("No edges at this cutoff; lower jacc_cutoff.")

g <- graph_from_data_frame(edges, directed = FALSE, vertices = nodes |> select(-geneID))

# ---- plot ----
p <- ggraph(g, layout = "fr") +
  geom_edge_link(aes(width = jaccard), colour = "grey60", alpha = 0.6) +
  geom_node_point(aes(size = Count, fill = p.adjust, colour = direction),
                  shape = 21, stroke = 1.6) +
  geom_node_text(aes(label = label), repel = TRUE, size = 3,
                 lineheight = 0.9, max.overlaps = Inf) +
  scale_edge_width(range = c(0.3, 2.5), name = "Jaccard\nsimilarity") +
  scale_size_continuous(range = c(4, 12), name = "Gene count") +
  scale_fill_viridis_c(option = "plasma", direction = -1, name = "adj. p-value") +
  scale_colour_manual(values = c("Up in Dex" = "#D55E00", "Down in Dex" = "#0072B2"),
                      name = "Direction") +
  guides(colour = guide_legend(override.aes = list(size = 5, fill = "white"))) +
  labs(title = "GO term overlap network",
       subtitle = paste0("Edges: Jaccard similarity of gene sets >= ", jacc_cutoff)) +
  theme_void(base_size = 12) +
  theme(plot.title = element_text(face = "bold"),
        plot.margin = margin(10, 10, 10, 10))

dir.create("results", showWarnings = FALSE)
ggsave("results/go_network.png", p, width = 12, height = 9, dpi = 300, bg = "white")
cat("Wrote results/go_network.png\n")
