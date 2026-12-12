#!/usr/bin/env Rscript
#
# pca.r: PCA of an RNA-seq count matrix with switchable QC stages
#        and optional DE-based gene selection.
#
# Usage: Rscript src/pca.r [flags]   (see --help)

# Defaults (override with flags):
COUNTS_FILE = "counts/gene_counts.csv"
DESIGN_FILE = "design.csv"
EDGER_FILE  = "edger.csv"
OUTPUT      = "plots"


# Column names (matched case-insensitively; id and sample fall back to column 1).
ID_COL = "id"
SAMPLE_COL = "sample"
GROUP_COL = "group"
FDR_COL = "FDR"
PVALUE_COL = "PValue"
COLOR_BY = "group"                # design column used to color points

# Low-count filter: none, minsamples, or filterByExpr.
#   minsamples   : count >= MIN_COUNT in at least as many samples as the smallest group
#   filterByExpr : edgeR filterByExpr(min.count = MIN_COUNT), same as edger.r
FILTER = "minsamples"
MIN_COUNT = 10

NORM = "tmm"                      # tmm or none
TRANSFORM = "logcpm"              # logcpm or none
PRIOR_COUNT = 2                   # pseudocount for log CPM
GENES = "top"                     # top (most variable) or all
NTOP = 500
SCALE = FALSE                     # scale each gene to unit variance in prcomp

STAT = "none"                     # none, fdr, or pvalue
CUTOFF = 0.05
DIRECTION = "lt"                  # lt keeps < cutoff, gt keeps >= cutoff

PLOT_WIDTH = 9                    # inches
PLOT_HEIGHT = 6

# Install the optparse package automatically.
if(!require(optparse, quietly=T)){
  install.packages("optparse", repos="http://cran.us.r-project.org")
  library(optparse)
}

# Command line options.
option_list = list(
  make_option(c("-c", "--counts"), default=COUNT_FILE, dest="counts", type="character",
              help="input gene counts [%default]"),
  make_option(c("-d", "--design"), default=DESIGN_FILE, dest="design", type="character",
              help="input sample design [%default]"),
  make_option(c("-e", "--edger"), default=EDGER_FILE, dest="edger", type="character",
              help="edgeR results, used with --stat [%default]"),
  make_option(c("-o", "--output"), default=OUTPUT, dest="output", type="character",
              help="output base name, no extension [%default]"),
  make_option(c("--filter"), default=FILTER, dest="filter", type="character",
              help="low-count filter: none, minsamples, or filterByExpr [%default]"),
  make_option(c("-m", "--min-count"), default=MIN_COUNT, dest="min_count", type="integer",
              help="minimum count for the low-count filter [%default]"),
  make_option(c("--norm"), default=NORM, dest="norm", type="character",
              help="normalization: tmm or none [%default]"),
  make_option(c("--transform"), default=TRANSFORM, dest="transform", type="character",
              help="transformation: logcpm or none [%default]"),
  make_option(c("--genes"), default=GENES, dest="genes", type="character",
              help="genes in the PCA: top (most variable) or all [%default]"),
  make_option(c("--ntop"), default=NTOP, dest="ntop", type="integer",
              help="number of genes when --genes top [%default]"),
  make_option(c("--scale"), action="store_true", default=SCALE, dest="scale",
              help="scale each gene to unit variance in prcomp [off]"),
  make_option(c("--stat"), default=STAT, dest="stat", type="character",
              help="DE statistic to select on: none, fdr, or pvalue [%default]"),
  make_option(c("--cutoff"), default=CUTOFF, dest="cutoff", type="double",
              help="DE statistic cutoff [%default]"),
  make_option(c("--direction"), default=DIRECTION, dest="direction", type="character",
              help="lt keeps values below the cutoff, gt keeps values at or above [%default]")
)
opt = parse_args(OptionParser(option_list=option_list,
                              description="PCA of RNA-seq samples with switchable QC stages and DE gene selection."))

suppressPackageStartupMessages({
  library(edgeR)
  library(ggplot2)
})

# ---- Helpers ----
check_choice = function(value, choices, name) {
  if (!value %in% choices) {
    stop("Invalid --", name, " value '", value, "'. Choose from: ",
         paste(choices, collapse = ", "), call. = FALSE)
  }
}

# Find a column by name, ignoring case. Optionally fall back to the first column.
find_col = function(df, name, what, file, allow_first = FALSE) {
  hit = names(df)[tolower(names(df)) == tolower(name)]
  if (length(hit)) return(hit[1])
  if (allow_first) return(names(df)[1])
  stop("Could not find the ", what, " column '", name, "' in ", file,
       ". Columns: ", paste(names(df), collapse = ", "), call. = FALSE)
}

log_step = function(label, n_genes) cat(sprintf("# %-46s %d genes\n", label, n_genes))

check_choice(opt$filter, c("none", "minsamples", "filterByExpr"), "filter")
check_choice(opt$norm, c("tmm", "none"), "norm")
check_choice(opt$transform, c("logcpm", "none"), "transform")
check_choice(opt$genes, c("top", "all"), "genes")
check_choice(opt$stat, c("none", "fdr", "pvalue"), "stat")
check_choice(opt$direction, c("lt", "gt"), "direction")
if (is.na(opt$min_count) || opt$min_count < 1) stop("--min-count must be a positive integer", call. = FALSE)
if (is.na(opt$ntop) || opt$ntop < 2) stop("--ntop must be at least 2", call. = FALSE)
if (!is.finite(opt$cutoff) || opt$cutoff < 0 || opt$cutoff > 1) stop("--cutoff must be between 0 and 1", call. = FALSE)
for (f in c(opt$design, opt$counts, if (opt$stat != "none") opt$edger)) {
  if (!file.exists(f)) stop("File not found: ", f, call. = FALSE)
}

# ---- Read design ----
cat("# Loading design from:", opt$design, "\n")
design = read.csv(opt$design, strip.white = TRUE, check.names = FALSE, stringsAsFactors = FALSE)
scol = find_col(design, SAMPLE_COL, "sample", opt$design, allow_first = TRUE)
gcol = find_col(design, GROUP_COL, "group", opt$design)
if (!COLOR_BY %in% names(design)) stop("Design file has no column: ", COLOR_BY, call. = FALSE)
samples = as.character(design[[scol]])
if (anyNA(samples) || any(!nzchar(samples))) stop("Design has empty sample names", call. = FALSE)
if (anyDuplicated(samples)) stop("Sample names in the design are not unique", call. = FALSE)
if (anyNA(design[[gcol]])) stop("Design has empty group values", call. = FALSE)
group = factor(design[[gcol]], levels = unique(design[[gcol]]))
color_vals = factor(design[[COLOR_BY]], levels = unique(design[[COLOR_BY]]))
cat("# Samples:", length(samples), " Groups:", paste(levels(group), collapse = ", "), "\n")

# ---- Read counts and validate against the design ----
cat("# Loading gene counts from:", opt$counts, "\n")
counts = read.csv(opt$counts, strip.white = TRUE, check.names = FALSE, stringsAsFactors = FALSE)
if (anyDuplicated(names(counts))) stop("Count file column names must be unique", call. = FALSE)
idcol = find_col(counts, ID_COL, "gene id", opt$counts, allow_first = TRUE)
ids = as.character(counts[[idcol]])
if (anyNA(ids) || anyDuplicated(ids)) stop("Gene ids in the count file must be non-missing and unique", call. = FALSE)
missing_samples = setdiff(samples, names(counts))
if (length(missing_samples)) {
  stop("Samples in design but not in the count file: ", paste(missing_samples, collapse = ", "), call. = FALSE)
}
if (!all(vapply(counts[samples], is.numeric, logical(1)))) {
  stop("All design sample columns in the count file must be numeric", call. = FALSE)
}
mat = round(as.matrix(counts[, samples, drop = FALSE]))   # reordered to design order
rownames(mat) = ids
if (anyNA(mat) || any(mat < 0)) stop("Count matrix must contain non-negative values with no NAs", call. = FALSE)
if (any(colSums(mat) == 0)) stop("Every sample must have a positive library size", call. = FALSE)
log_step("Input", nrow(mat))

# ---- Stage 1: low-count filter ----
if (opt$filter == "minsamples") {
  n_min = min(table(group))
  mat = mat[rowSums(mat >= opt$min_count) >= n_min, , drop = FALSE]
  log_step(sprintf("minsamples (count >= %g in >= %d samples)", opt$min_count, n_min), nrow(mat))
} else if (opt$filter == "filterByExpr") {
  keep = filterByExpr(DGEList(counts = mat, group = group), min.count = opt$min_count)
  mat = mat[keep, , drop = FALSE]
  log_step(sprintf("filterByExpr (min.count = %g)", opt$min_count), nrow(mat))
}
if (nrow(mat) < 2) stop("Fewer than 2 genes passed the low-count filter", call. = FALSE)
lib_sizes = colSums(mat)

# ---- Stage 2-3: normalize and transform ----
y = DGEList(counts = mat, group = group)
if (opt$norm == "tmm") y = calcNormFactors(y)
if (opt$transform == "logcpm") {
  m = cpm(y, log = TRUE, prior.count = PRIOR_COUNT)   # plain log CPM when --norm none
} else if (opt$norm == "tmm") {
  m = cpm(y)                                          # TMM-normalized CPM
} else {
  m = y$counts                                        # raw counts
}
log_step(sprintf("After norm %s, transform %s", opt$norm, opt$transform), nrow(m))

# ---- Stage 4: DE gene selection ----
if (opt$stat != "none") {
  if (opt$filter == "none") {
    warning("--stat with --filter none: genes missing from the edgeR file are dropped, ",
            "and edger.r only keeps genes that passed filterByExpr.", call. = FALSE)
  }
  de = read.csv(opt$edger, strip.white = TRUE, check.names = FALSE, stringsAsFactors = FALSE)
  de_id = find_col(de, ID_COL, "gene id", opt$edger, allow_first = TRUE)
  stat_col = find_col(de, if (opt$stat == "fdr") FDR_COL else PVALUE_COL, opt$stat, opt$edger)
  if (anyDuplicated(de[[de_id]])) stop("Gene ids in the edgeR file must be unique", call. = FALSE)
  vals = suppressWarnings(as.numeric(de[[stat_col]]))[match(rownames(m), as.character(de[[de_id]]))]
  keep_de = if (opt$direction == "lt") vals < opt$cutoff else vals >= opt$cutoff
  keep_de[is.na(keep_de)] = FALSE
  m = m[keep_de, , drop = FALSE]
  log_step(sprintf("DE selection (%s %s %g)", stat_col, ifelse(opt$direction == "lt", "<", ">="), opt$cutoff), nrow(m))
  if (nrow(m) < 2) stop("Fewer than 2 genes passed the DE selection", call. = FALSE)
}

# ---- Stage 5: drop constant genes, optionally keep the top N most variable ----
v = apply(m, 1, var)
m = m[v > 0, , drop = FALSE]
v = v[v > 0]
if (opt$genes == "top" && nrow(m) > opt$ntop) {
  m = m[order(v, decreasing = TRUE)[seq_len(opt$ntop)], , drop = FALSE]
}
log_step("Genes used for PCA", nrow(m))
if (nrow(m) < 2 || ncol(m) < 3) stop("PCA needs at least 2 genes and 3 samples", call. = FALSE)

# ---- PCA ----
pca = prcomp(t(m), center = TRUE, scale. = opt$scale)
if (ncol(pca$x) < 2 || sum(pca$sdev^2) == 0) stop("PCA cannot produce both PC1 and PC2", call. = FALSE)
pct = 100 * pca$sdev^2 / sum(pca$sdev^2)
cat(sprintf("# PC1 = %.1f%%, PC2 = %.1f%%, cor(PC1, library size) = %.2f\n",
            pct[1], pct[2], cor(pca$x[, 1], lib_sizes)))

# ---- Plot ----
scores = data.frame(PC1 = pca$x[, 1], PC2 = pca$x[, 2], color = color_vals, sample = samples)
de_label = if (opt$stat == "none") "all genes" else
  sprintf("%s %s %g", opt$stat, ifelse(opt$direction == "lt", "<", ">="), opt$cutoff)
subtitle = sprintf("filter: %s | norm: %s | transform: %s%s | %s | n = %d genes",
                   opt$filter, opt$norm, opt$transform, ifelse(opt$scale, " | scaled", ""), de_label, nrow(m))

p = ggplot(scores, aes(PC1, PC2, color = color)) +
  geom_point(size = 3) +
  geom_text(aes(label = sample), position = position_nudge(y = 0.03 * diff(range(scores$PC2))),
            size = 2.5, show.legend = FALSE) +
  labs(title = "PCA of RNA-seq samples", subtitle = subtitle,
       x = sprintf("PC1 (%.1f%%)", pct[1]), y = sprintf("PC2 (%.1f%%)", pct[2]), color = COLOR_BY) +
  theme_bw() +
  theme(plot.subtitle = element_text(size = 8))

out = sub("\\.(pdf|png)$", "", opt$output, ignore.case = TRUE)
dir.create(dirname(out), showWarnings = FALSE, recursive = TRUE)
cat("# Saving:", paste0(out, c(".png", ".pdf")), "\n")
ggsave(paste0(out, ".png"), p, width = PLOT_WIDTH, height = PLOT_HEIGHT, dpi = 300)
ggsave(paste0(out, ".pdf"), p, width = PLOT_WIDTH, height = PLOT_HEIGHT)