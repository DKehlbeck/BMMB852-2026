# Usage: Rscript src/dotplot.r
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(stringr)
})

n_per_dir <- 10

go <- read_csv("results/go_enrichment.csv", show_col_types = FALSE)

plot_df <- go |>
  group_by(direction) |>
  arrange(p.adjust, .by_group = TRUE) |>
  slice_head(n = n_per_dir) |>
  ungroup() |>
  mutate(
    direction = factor(direction, levels = c("Up in Dex", "Down in Dex")),
    label     = str_wrap(Description, 40),
    # unique key per direction+term so facets can order independently
    key       = paste(direction, label, sep = "___")
  ) |>
  arrange(direction, ratio) |>
  mutate(key = factor(key, levels = unique(key)))

p <- ggplot(plot_df, aes(x = ratio, y = key, size = Count, color = p.adjust)) +
  geom_point() +
  facet_grid(direction ~ ., scales = "free_y", space = "free_y") +
  scale_y_discrete(labels = \(x) sub(".*___", "", x)) +
  scale_color_viridis_c(option = "plasma", direction = -1, name = "adj. p-value") +
  scale_size_continuous(range = c(3, 9), name = "Gene count") +
  labs(x = "Gene ratio (annotated genes / input genes)", y = NULL,
       title = "GO Biological Process enrichment: dexamethasone vs control") +
  theme_bw(base_size = 12) +
  theme(strip.background = element_rect(fill = "grey90"),
        panel.grid.minor = element_blank())

ggsave("results/go_dotplot.png", p, width = 9, height = 9, dpi = 300)
