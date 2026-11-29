# Summarize differential-expression results as TP, FP, TN, and FN counts.
# Inputs:
#   input_file: CSV path; column 2 contains changed/unchanged and column 10 FDR.
#   output_file: CSV path for the summary. Each run appends a count column
#                headed by the input file name.
# Output:
#   Writes a wide CSV with Metric as the first column and one count column per
#   run to output_file, and returns a named vector of the four gene counts.
summarize_deg <- function(input_file, output_file) {
  data <- read.csv(input_file, check.names = FALSE, stringsAsFactors = FALSE)

  if (ncol(data) < 10) {
    stop("Input CSV must contain at least 10 columns.")
  }

  state <- as.character(data[[2]])
  fdr <- suppressWarnings(as.numeric(as.character(data[[10]])))

  if (anyNA(state) || any(!state %in% c("changed", "unchanged"))) {
    stop("Column 2 must contain only 'changed' or 'unchanged'.")
  }
  if (anyNA(fdr) || any(!is.finite(fdr)) || any(fdr < 0 | fdr > 1)) {
    stop("Column 10 must contain finite FDR values between 0 and 1.")
  }

  metrics <- c(
    TP = sum(state == "changed" & fdr < 0.05),
    FP = sum(state == "unchanged" & fdr < 0.05),
    TN = sum(state == "unchanged" & fdr >= 0.05),
    FN = sum(state == "changed" & fdr >= 0.05)
  )

  metric_names <- names(metrics)
  input_name <- basename(input_file)
  summary_is_new <- !file.exists(output_file) || file.info(output_file)$size == 0

  if (summary_is_new) {
    summary <- data.frame(Metric = metric_names, stringsAsFactors = FALSE)
  } else {
    summary <- read.csv(
      output_file,
      check.names = FALSE,
      stringsAsFactors = FALSE
    )

    if (identical(names(summary), c("input", "metric", "genes"))) {
      old_summary <- summary
      old_counts <- suppressWarnings(as.numeric(as.character(old_summary$genes)))
      if (nrow(old_summary) %% length(metric_names) != 0 ||
          !identical(
            as.character(old_summary$metric),
            rep(metric_names, length.out = nrow(old_summary))
          ) ||
          anyNA(old_summary$input) ||
          anyNA(old_counts) ||
          any(!is.finite(old_counts)) ||
          any(old_counts < 0 | old_counts != floor(old_counts))) {
        stop("Existing summary CSV uses an invalid legacy format.")
      }

      summary <- data.frame(Metric = metric_names, stringsAsFactors = FALSE)
      if (nrow(old_summary) > 0) {
        for (start in seq(1, nrow(old_summary), by = length(metric_names))) {
          end <- start + length(metric_names) - 1
          if (length(unique(old_summary$input[start:end])) != 1) {
            stop("Existing summary CSV has inconsistent inputs within a metric group.")
          }
          summary[[ncol(summary) + 1]] <- as.integer(old_counts[start:end])
          names(summary)[ncol(summary)] <- basename(old_summary$input[[start]])
        }
      }
    } else if (ncol(summary) < 1 ||
               names(summary)[1] != "Metric" ||
               !identical(as.character(summary$Metric), metric_names)) {
      stop("Existing summary CSV must have Metric rows in TP, FP, TN, FN order.")
    }
  }

  summary[[ncol(summary) + 1]] <- as.integer(metrics)
  names(summary)[ncol(summary)] <- input_name
  write.csv(summary, file = output_file, row.names = FALSE)

  return(metrics)
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1 || length(args) > 2) {
  stop("Usage: Rscript src/summarize_deg.r <input.csv> [summary.csv]")
}

input_file <- args[[1]]
if (!file.exists(input_file)) {
  stop("Input CSV does not exist: ", input_file)
}

output_file <- if (length(args) == 2) args[[2]] else "deg_summary.csv"
summarize_deg(input_file, output_file)
