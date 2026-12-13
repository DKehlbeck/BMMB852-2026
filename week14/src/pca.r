#!/usr/bin/env Rscript
#
# PCA of an RNA-seq count matrix with switchable preprocessing and
# optional gene selection from edgeR differential-expression results.

COUNTS_FILE = "gene_counts.csv"
DESIGN_FILE = "design.csv"
EDGER_FILE = "edger.csv"
OUTPUT = "plots/pca"

ID_COL = "id"
SAMPLE_COL = "sample"
GROUP_COL = "group"
FDR_COL = "FDR"
PVALUE_COL = "PValue"
COLOR_BY = "group"

FILTER = "filterByExpr"
MIN_COUNT = 10
NORM = "tmm"
TRANSFORM = "logcpm"
SCALE = FALSE
STAT = "none"
CUTOFF = 0.05
DIRECTION = "lt"
NTOP = 500

PLOT_WIDTH = 9
PLOT_HEIGHT = 6

if (!require(optparse, quietly = TRUE)) {
  install.packages("optparse", repos = "https://cran.r-project.org")
  library(optparse)
}

option_list = list(
  make_option(c("-c", "--counts"), default = COUNTS_FILE, dest = "counts",
              help = "input gene counts [%default]", type = "character"),
  make_option(c("-d", "--design"), default = DESIGN_FILE, dest = "design",
              help = "input sample design [%default]", type = "character"),
  make_option(c("-e", "--edger"), default = EDGER_FILE, dest = "edger",
              help = "edgeR results file [%default]", type = "character"),
  make_option(c("-o", "--output"), default = OUTPUT, dest = "output",
              help = "output prefix, without extension [%default]", type = "character"),
  make_option(c("--filter"), default = FILTER, dest = "filter",
              help = "low-count filter: none or filterByExpr [%default]", type = "character"),
  make_option(c("--min-count"), default = MIN_COUNT, dest = "min_count",
              help = "minimum count for filtering [%default]", type = "integer"),
  make_option(c("--norm"), default = NORM, dest = "norm",
              help = "normalization: none or tmm [%default]", type = "character"),
  make_option(c("--transform"), default = TRANSFORM, dest = "transform",
              help = "transformation: none, logcpm, or vst [%default]", type = "character"),
  make_option(c("--scale"), action = "store_true", default = SCALE, dest = "scale",
              help = "scale each gene to unit variance in prcomp [off]"),
  make_option(c("--stat"), default = STAT, dest = "stat",
              help = "DE statistic: none, fdr, or pvalue [%default]", type = "character"),
  make_option(c("--cutoff"), default = CUTOFF, dest = "cutoff",
              help = "DE statistic cutoff [%default]", type = "double"),
  make_option(c("--direction"), default = DIRECTION, dest = "direction",
              help = "lt keeps below cutoff; gt keeps at or above cutoff [%default]", type = "character")
)

opt = parse_args(OptionParser(
  option_list = option_list,
  description = "PCA of RNA-seq samples with optional DE gene selection."
))

suppressPackageStartupMessages({
  library(edgeR)
  library(ggplot2)
  if (opt$transform == "vst") library(DESeq2)
})

check_choice = function(value, choices, name) {
  if (!value %in% choices) {
    stop("Invalid --", name, " value '", value, "'. Choose from: ",
         paste(choices, collapse = ", "), call. = FALSE)
  }
}

find_col = function(df, name, what, file, allow_first = FALSE) {
  hit = names(df)[tolower(names(df)) == tolower(name)]
  if (length(hit)) return(hit[1])
  if (allow_first) return(names(df)[1])
  stop("Could not find the ", what, " column '", name, "' in ", file,
       ". Columns: ", paste(names(df), collapse = ", "), call. = FALSE)
}

log_step = function(label, n_genes) {
  cat(sprintf("# %-46s %d genes\n", label, n_genes))
}

check_choice(opt$filter, c("none", "filterByExpr"), "filter")
check_choice(opt$norm, c("none", "tmm"), "norm")
check_choice(opt$transform, c("none", "logcpm", "vst"), "transform")
check_choice(opt$stat, c("none", "fdr", "pvalue"), "stat")
check_choice(opt$direction, c("lt", "gt"), "direction")
if (is.na(opt$min_count) || opt$min_count < 1) {
  stop("--min-count must be a positive integer", call. = FALSE)
}
if (!is.finite(opt$cutoff) || opt$cutoff < 0 || opt$cutoff > 1) {
  stop("--cutoff must be between 0 and 1", call. = FALSE)
}

required_files = c(opt$design, opt$counts)
if (opt$stat != "none") required_files = c(required_files, opt$edger)
for (file in required_files) {
  if (!file.exists(file)) stop("File not found: ", file, call. = FALSE)
}

cat("# Loading design from:", opt$design, "\n")
design = read.csv(opt$design, strip.white = TRUE, check.names = FALSE,
                  stringsAsFactors = FALSE)
scol = find_col(design, SAMPLE_COL, "sample", opt$design, allow_first = TRUE)
gcol = find_col(design, GROUP_COL, "group", opt$design)
if (!COLOR_BY %in% names(design)) {
  stop("Design file has no column: ", COLOR_BY, call. = FALSE)
}
samples = as.character(design[[scol]])
if (anyNA(samples) || any(!nzchar(samples))) stop("Design has empty sample names", call. = FALSE)
if (anyDuplicated(samples)) stop("Sample names in the design are not unique", call. = FALSE)
if (anyNA(design[[gcol]]) || any(!nzchar(as.character(design[[gcol]])))) {
  stop("Design has empty group values", call. = FALSE)
}
group = factor(design[[gcol]], levels = unique(design[[gcol]]))
color_vals = factor(design[[COLOR_BY]], levels = unique(design[[COLOR_BY]]))
cat("# Samples:", length(samples), " Groups:", paste(levels(group), collapse = ", "), "\n")

cat("# Loading gene counts from:", opt$counts, "\n")
counts = read.csv(opt$counts, strip.white = TRUE, check.names = FALSE,
                  stringsAsFactors = FALSE)
if (anyDuplicated(names(counts))) stop("Count file column names must be unique", call. = FALSE)
idcol = find_col(counts, ID_COL, "gene id", opt$counts, allow_first = TRUE)
ids = as.character(counts[[idcol]])
if (anyNA(ids) || anyDuplicated(ids)) stop("Gene ids must be non-missing and unique", call. = FALSE)
missing_samples = setdiff(samples, names(counts))
if (length(missing_samples)) {
  stop("Samples in design but not in the count file: ",
       paste(missing_samples, collapse = ", "), call. = FALSE)
}
if (!all(vapply(counts[samples], is.numeric, logical(1)))) {
  stop("All design sample columns in the count file must be numeric", call. = FALSE)
}

mat = round(as.matrix(counts[, samples, drop = FALSE]))
storage.mode(mat) = "integer"
rownames(mat) = ids
if (anyNA(mat) || any(mat < 0)) stop("Count matrix must be non-negative with no NAs", call. = FALSE)
if (any(colSums(mat) == 0)) stop("Every sample must have a positive library size", call. = FALSE)
log_step("Input", nrow(mat))

if (opt$filter == "filterByExpr") {
  keep = filterByExpr(DGEList(counts = mat, group = group),
                      min.count = opt$min_count)
  mat = mat[keep, , drop = FALSE]
  log_step(sprintf("filterByExpr (min.count = %g)", opt$min_count), nrow(mat))
} else {
  log_step("filter: none", nrow(mat))
}
if (nrow(mat) < 2) stop("Fewer than 2 genes passed the low-count filter", call. = FALSE)

lib_sizes = colSums(mat)
y = DGEList(counts = mat, group = group)
if (opt$norm == "tmm") y = calcNormFactors(y)

if (opt$transform == "logcpm") {
  m = cpm(y, log = TRUE, prior.count = 2)
  transform_label = "log2 CPM"
} else if (opt$transform == "vst") {
  coldata = data.frame(row.names = samples)
  coldata$group = factor(design[[gcol]], levels = unique(design[[gcol]]))
  dds = DESeqDataSetFromMatrix(countData = mat, colData = coldata,
                               design = ~group)
  if (nrow(dds) < 1000) {
    vst_obj = varianceStabilizingTransformation(dds, blind = TRUE)
  } else {
    vst_obj = vst(dds, blind = TRUE)
  }
  m = assay(vst_obj)
  transform_label = "VST"
} else if (opt$norm == "tmm") {
  m = cpm(y)
  transform_label = "none"
} else {
  m = mat
  transform_label = "none"
}
log_step(sprintf("After norm %s, transform %s",
                 opt$norm, opt$transform), nrow(m))

if (opt$stat != "none") {
  de = read.csv(opt$edger, strip.white = TRUE, check.names = FALSE,
                stringsAsFactors = FALSE)
  de_id = find_col(de, ID_COL, "gene id", opt$edger, allow_first = TRUE)
  stat_col = find_col(
    de,
    if (opt$stat == "fdr") FDR_COL else PVALUE_COL,
    opt$stat,
    opt$edger
  )
  if (anyDuplicated(de[[de_id]])) stop("Gene ids in the edgeR file must be unique", call. = FALSE)
  vals = suppressWarnings(as.numeric(de[[stat_col]]))[match(rownames(m),
                                                            as.character(de[[de_id]]))]
  keep_de = if (opt$direction == "lt") vals < opt$cutoff else vals >= opt$cutoff
  keep_de[is.na(keep_de)] = FALSE
  m = m[keep_de, , drop = FALSE]
  log_step(sprintf("DE selection (%s %s %g)",
                   stat_col,
                   ifelse(opt$direction == "lt", "<", ">="),
                   opt$cutoff), nrow(m))
  if (nrow(m) < 2) stop("Fewer than 2 genes passed the DE selection", call. = FALSE)
}

v = apply(m, 1, var)
m = m[v > 0, , drop = FALSE]
v = v[v > 0]
if (nrow(m) > NTOP) {
  m = m[order(v, decreasing = TRUE)[seq_len(NTOP)], , drop = FALSE]
}
log_step("Genes used for PCA", nrow(m))
if (nrow(m) < 2 || ncol(m) < 3) {
  stop("PCA needs at least 2 genes and 3 samples", call. = FALSE)
}

pca = prcomp(t(m), center = TRUE, scale. = opt$scale)
if (ncol(pca$x) < 2 || sum(pca$sdev^2) == 0) {
  stop("PCA cannot produce both PC1 and PC2", call. = FALSE)
}
pct = 100 * pca$sdev^2 / sum(pca$sdev^2)

scores = data.frame(
  PC1 = pca$x[, 1],
  PC2 = pca$x[, 2],
  color = color_vals,
  sample = samples
)

norm_label = if (opt$norm == "tmm") "TMM" else "none"
filter_label = opt$filter
if (opt$stat == "none") {
  de_label = "all genes"
} else {
  de_label = sprintf("%s %s %g", toupper(opt$stat),
                     ifelse(opt$direction == "lt", "<", ">="), opt$cutoff)
}
subtitle = sprintf(
  "filter: %s | norm: %s | transform: %s%s | %s | n = %d genes",
  filter_label, norm_label, transform_label,
  ifelse(opt$scale, " | scaled", ""), de_label, nrow(m)
)

p = ggplot(scores, aes(PC1, PC2, color = color)) +
  geom_point(size = 3) +
  geom_text(aes(label = sample),
            position = position_nudge(y = 0.03 * diff(range(scores$PC2))),
            size = 2.5, show.legend = FALSE) +
  labs(
    title = "PCA of RNA-seq samples",
    subtitle = subtitle,
    x = sprintf("PC1 (%.1f%%)", pct[1]),
    y = sprintf("PC2 (%.1f%%)", pct[2]),
    color = COLOR_BY
  ) +
  theme_bw() +
  theme(plot.subtitle = element_text(size = 8))

out = sub("\\.(pdf|png)$", "", opt$output, ignore.case = TRUE)
dir.create(dirname(out), showWarnings = FALSE, recursive = TRUE)
cat("# Saving:", paste0(out, c(".png", ".pdf")), "\n")
ggsave(paste0(out, ".png"), p, width = PLOT_WIDTH, height = PLOT_HEIGHT,
       dpi = 300)
ggsave(paste0(out, ".pdf"), p, width = PLOT_WIDTH, height = PLOT_HEIGHT)
