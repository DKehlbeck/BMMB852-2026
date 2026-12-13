#!/usr/bin/env Rscript

# Heatmap of samples in a count matrix using per-gene Z-scores.

DESIGN_FILE = "design.csv"
COUNT_FILE = "gene_counts.csv"
HEATMAP_PLOT = "plots/heatmap.pdf"
COLOR_BY = "group"
Z_LIMIT = 2
FONT_ROW = 8
PLOT_WIDTH = 9
PLOT_HEIGHT = 6
MAX_GENES = 1000
CELL_VALUES = "none"
MAX_CELL_LABEL_ROWS = 40

if (!require(optparse, quietly = TRUE)) {
  install.packages("optparse", repos = "https://cran.r-project.org")
  library(optparse)
}

option_list = list(
  make_option(c("-d", "--design"), default = DESIGN_FILE, dest = "design_file",
              type = "character", help = "input sample design [%default]"),
  make_option(c("-c", "--counts"), default = COUNT_FILE, dest = "count_file",
              type = "character", help = "input gene_counts.csv or edger.csv [%default]"),
  make_option(c("-o", "--output"), default = HEATMAP_PLOT, dest = "heatmap_plot",
              type = "character", help = "output basename or filename [%default]"),
  make_option(c("-f", "--fdr"), default = NULL, dest = "fdr", type = "double",
              help = "keep rows with FDR below this cutoff (off unless specified)"),
  make_option(c("-g", "--genes"), default = NULL, dest = "genes",
              type = "character",
              help = "comma-separated gene names to include in the heatmap"),
  make_option(c("-n", "--max-genes"), default = MAX_GENES, dest = "max_genes",
              type = "integer",
              help = "target number of genes; explicitly requested genes are always included [%default]"),
  make_option(c("--cell-values"), default = CELL_VALUES, dest = "cell_values",
              type = "character",
              help = "label tiles with input values or Z-scores: none, counts, zscore [%default]"),
  make_option(c("--color-by"), default = COLOR_BY, dest = "color_by",
              type = "character", help = "design column used to annotate samples [%default]"),
  make_option(c("-z", "--zlimit"), default = Z_LIMIT, dest = "z_limit", type = "double",
              help = "cap the color scale at this many standard deviations [%default]"),
  make_option(c("-w", "--width"), default = PLOT_WIDTH, dest = "plot_width",
              type = "double", help = "plot width in inches [%default]"),
  make_option(c("--height"), default = PLOT_HEIGHT, dest = "plot_height",
              type = "double", help = "plot height in inches [%default]")
)

opt = parse_args(OptionParser(
  option_list = option_list,
  description = "Create a Z-score heatmap from gene_counts.csv or edger.csv."
))

if (!is.null(opt$fdr) && (!is.finite(opt$fdr) || opt$fdr < 0 || opt$fdr > 1)) {
  stop("-f/--fdr must be between 0 and 1", call. = FALSE)
}
requested_genes = character(0)
if (!is.null(opt$genes)) {
  requested_genes = unique(trimws(strsplit(opt$genes, ",", fixed = TRUE)[[1]]))
  requested_genes = requested_genes[nzchar(requested_genes)]
  if (!length(requested_genes)) {
    stop("--genes must contain at least one comma-separated gene name", call. = FALSE)
  }
}
if (is.na(opt$max_genes) || opt$max_genes < 2) {
  stop("--max-genes must be an integer of at least 2", call. = FALSE)
}
if (!opt$cell_values %in% c("none", "counts", "zscore")) {
  stop("--cell-values must be one of: none, counts, zscore", call. = FALSE)
}
if (!is.finite(opt$z_limit) || opt$z_limit <= 0) {
  stop("--zlimit must be greater than zero", call. = FALSE)
}
if (!is.finite(opt$plot_width) || opt$plot_width <= 0 ||
    !is.finite(opt$plot_height) || opt$plot_height <= 0) {
  stop("Plot width and height must be greater than zero", call. = FALSE)
}
for (file in c(opt$design_file, opt$count_file)) {
  if (!file.exists(file)) stop("File not found: ", file, call. = FALSE)
}

if (!suppressPackageStartupMessages(require(ComplexHeatmap, quietly = TRUE))) {
  cat("Install ComplexHeatmap with: pixi add bioconductor-complexheatmap\n")
  quit(status = 1)
}
suppressPackageStartupMessages(library(grid))

read_matrix = function(path, design, fdr) {
  counts = read.csv(path, strip.white = TRUE, check.names = FALSE,
                    stringsAsFactors = FALSE)
  if (anyDuplicated(names(counts))) {
    stop("Count file column names must be unique", call. = FALSE)
  }
  if (!"id" %in% names(counts)) stop("Count file must have an id column", call. = FALSE)
  if (!"name" %in% names(counts)) stop("Count file must have a name column", call. = FALSE)
  if (anyNA(counts$id) || any(!nzchar(as.character(counts$id))) ||
      anyDuplicated(counts$id)) {
    stop("Gene ids must be non-missing and unique", call. = FALSE)
  }

  if (!is.null(fdr)) {
    if (!"FDR" %in% names(counts)) {
      stop("FDR filtering was requested, but the count file has no FDR column",
           call. = FALSE)
    }
    fdr_values = suppressWarnings(as.numeric(counts$FDR))
    keep = !is.na(fdr_values) & fdr_values < fdr
    cat("# Genes with FDR <", fdr, ":", sum(keep), "of", nrow(counts), "\n")
    counts = counts[keep, , drop = FALSE]
    if (!nrow(counts)) stop("No genes remain after FDR filtering", call. = FALSE)
  } else {
    cat("# FDR filtering: off\n")
  }

  missing = setdiff(design$sample, names(counts))
  if (length(missing)) {
    stop("Samples in design but missing from count file: ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!all(vapply(counts[design$sample], is.numeric, logical(1)))) {
    stop("All design sample columns in the count file must be numeric", call. = FALSE)
  }
  mat = as.matrix(counts[, design$sample, drop = FALSE])
  storage.mode(mat) = "double"
  if (anyNA(mat) || any(!is.finite(mat))) {
    stop("Count matrix contains missing or non-finite values", call. = FALSE)
  }

  labels = as.character(counts$name)
  blank = is.na(labels) | !nzchar(labels)
  labels[blank] = as.character(counts$id[blank])
  rownames(mat) = make.unique(labels)
  mat
}

zscore = function(mat, limit, max_genes, requested_genes) {
  row_sd = apply(mat, 1, sd)
  keep = !is.na(row_sd) & row_sd > 0
  cat("# Variable genes:", sum(keep), "of", nrow(mat), "\n")
  if (sum(keep) < 2) stop("Not enough variable genes to draw a heatmap", call. = FALSE)
  missing_genes = setdiff(requested_genes, rownames(mat))
  if (length(missing_genes)) {
    stop("Requested genes not found in the input after filtering: ",
         paste(missing_genes, collapse = ", "), call. = FALSE)
  }
  variable_names = rownames(mat)[keep]
  constant_genes = setdiff(requested_genes, variable_names)
  if (length(constant_genes)) {
    stop("Requested genes have no variation across samples and cannot be Z-scored: ",
         paste(constant_genes, collapse = ", "), call. = FALSE)
  }

  mat = mat[keep, , drop = FALSE]
  row_variance = row_sd[keep] ^ 2
  forced = match(requested_genes, rownames(mat))
  ranked = order(row_variance, decreasing = TRUE)
  additional = head(setdiff(ranked, forced),
                    max(0, max_genes - length(forced)))
  selected = c(forced, additional)
  mat = mat[selected, , drop = FALSE]
  cat("# Explicit genes included:", length(forced), "\n")
  cat("# Genes selected for heatmap:", nrow(mat), "of", sum(keep), "variable genes\n")
  z = t(scale(t(mat)))
  z[z > limit] = limit
  z[z < -limit] = -limit
  dimnames(z) = dimnames(mat)
  z
}

label_slots = function(height, fontsize) {
  body = max(height - 1.8, 2)
  gap = fontsize / 72 + 0.04
  max(8, floor(body / gap))
}

spaced_rows = function(order, n) {
  at = unique(as.integer(round(seq(1, length(order), length.out = n))))
  order[at]
}

mark_padding = function(n_genes, n_labels, height) {
  body = max(height - 1.2, 2)
  gap_mm = body / n_labels * 25.4
  font_mm = FONT_ROW / 72 * 25.4
  row_mm = body / n_genes * 25.4
  unit(max(1, gap_mm - font_mm + row_mm), "mm")
}

plot_heatmap = function(mat, values, design, color_by, z_limit, height,
                        requested_genes, cell_values) {
  dend = as.dendrogram(hclust(dist(mat)))
  order = order.dendrogram(dend)
  n = min(nrow(mat), label_slots(height, FONT_ROW))
  show_all = n >= nrow(mat)
  show_cell_values = cell_values != "none" &&
    nrow(mat) <= MAX_CELL_LABEL_ROWS
  if (cell_values != "none" && !show_cell_values) {
    cat("# Cell values omitted: more than", MAX_CELL_LABEL_ROWS,
        "rows are plotted\n")
  }
  cell_fun = NULL
  if (show_cell_values) {
    cell_fun = function(j, i, x, y, width, height, fill) {
      value = values[i, j]
      if (cell_values == "counts") {
        label = if (abs(value - round(value)) < 1e-8) {
          format(round(value), scientific = FALSE, trim = TRUE)
        } else {
          format(round(value, 1), scientific = FALSE, trim = TRUE, nsmall = 1)
        }
      } else {
        label = sprintf("%.2f", value)
      }
      text_color = if (abs(mat[i, j]) >= z_limit * 0.5) "white" else "black"
      grid.text(label, x, y, gp = gpar(fontsize = 6, col = text_color))
    }
  }

  requested_marks = match(requested_genes, rownames(mat))
  requested_marks = requested_marks[!is.na(requested_marks)]
  mark = integer(0)
  if (!show_all) {
    other_rows = setdiff(order, requested_marks)
    other_marks = spaced_rows(other_rows, max(0, n - length(requested_marks)))
    mark = unique(c(requested_marks, other_marks))
  }

  vals = design[[color_by]][match(colnames(mat), design$sample)]
  vals = factor(vals, levels = unique(design[[color_by]]))
  pal = c("#1B9E77", "#D95F02", "#7570B3", "#E7298A",
          "#66A61E", "#E6AB02", "#A6761D", "#666666")
  ann_col = setNames(pal[seq_along(levels(vals))], levels(vals))
  ann_args = list(col = setNames(list(ann_col), color_by),
                  show_annotation_name = FALSE)
  ann_args[[color_by]] = vals
  top = do.call(HeatmapAnnotation, ann_args)

  right = NULL
  if (!show_all) {
    right = rowAnnotation(
      link = anno_mark(
        at = mark,
        labels = rownames(mat)[mark],
        labels_gp = gpar(fontsize = FONT_ROW),
        link_width = unit(8, "mm"),
        padding = mark_padding(nrow(mat), length(mark), height)
      ),
      show_annotation_name = FALSE
    )
  }

  cat("# Row labels shown:", if (show_all) nrow(mat) else length(mark),
      "of", nrow(mat), "\n")
  Heatmap(
    mat,
    name = "z-score",
    col = circlize::colorRamp2(c(-z_limit, 0, z_limit),
                               c("#2166AC", "#F7F7F7", "#B2182B")),
    cluster_rows = dend,
    cluster_columns = TRUE,
    show_row_names = show_all,
    row_names_side = "right",
    row_names_gp = gpar(fontsize = FONT_ROW),
    column_names_rot = 45,
    column_names_gp = gpar(fontsize = 9),
    top_annotation = top,
    right_annotation = right,
    column_title = paste0("Heatmap: ", color_by),
    row_dend_width = unit(12, "mm"),
    cell_fun = cell_fun,
    use_raster = nrow(mat) > 200 && !show_cell_values,
    raster_quality = 2,
    border = FALSE
  )
}

save_heatmap = function(ht, path, width, height) {
  ext = tolower(tools::file_ext(path))
  if (ext == "png") {
    png(path, width = width, height = height, units = "in", res = 150)
  } else if (ext %in% c("jpg", "jpeg")) {
    jpeg(path, width = width, height = height, units = "in",
         res = 150, quality = 95)
  } else {
    pdf(path, width = width, height = height)
  }
  draw(
    ht,
    heatmap_legend_side = "left",
    annotation_legend_side = "left",
    padding = unit(c(16, 2, 2, 6), "mm")
  )
  invisible(dev.off())
}

cat("# Loading design from:", opt$design_file, "\n")
design = read.csv(opt$design_file, strip.white = TRUE, check.names = FALSE,
                  stringsAsFactors = FALSE)
if (!all(c("sample", "group") %in% names(design))) {
  stop("Design file must have sample and group columns", call. = FALSE)
}
if (!opt$color_by %in% names(design)) {
  stop("Design file has no column: ", opt$color_by, call. = FALSE)
}
design$sample = as.character(design$sample)
if (anyNA(design$sample) || any(!nzchar(design$sample)) ||
    anyDuplicated(design$sample)) {
  stop("Design sample names must be non-missing, non-empty, and unique",
       call. = FALSE)
}
if (anyNA(design[[opt$color_by]]) ||
    any(!nzchar(as.character(design[[opt$color_by]])))) {
  stop("Design annotation column contains missing or empty values", call. = FALSE)
}

cat("# Loading counts from:", opt$count_file, "\n")
mat = read_matrix(opt$count_file, design, opt$fdr)
if (!nrow(mat)) stop("Count data has no rows", call. = FALSE)

cat("# Scaling each gene to a Z-score, capped at", opt$z_limit, "\n")
z = zscore(mat, opt$z_limit, opt$max_genes, requested_genes)
value_matrix = if (opt$cell_values == "counts") {
  mat[rownames(z), colnames(z), drop = FALSE]
} else {
  z
}

output_base = sub("\\.(pdf|png|jpe?g)$", "", opt$heatmap_plot, ignore.case = TRUE)
output_files = paste0(output_base, c(".pdf", ".png"))
dir.create(dirname(output_base), showWarnings = FALSE, recursive = TRUE)
cat("# Saving heatmaps to:", paste(output_files, collapse = " and "), "\n")

ht = plot_heatmap(z, value_matrix, design, opt$color_by, opt$z_limit,
                  opt$plot_height, requested_genes, opt$cell_values)
for (output_file in output_files) {
  save_heatmap(ht, output_file, opt$plot_width, opt$plot_height)
}
