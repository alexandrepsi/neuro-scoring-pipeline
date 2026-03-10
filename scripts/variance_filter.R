# variance_filter.R
# Filters survey items by variance, retaining only those above a threshold.
#
# Usage:
#   source("scripts/variance_filter.R")
#   result <- variance_filter(df, threshold = 0.2)

#' Filter survey items by variance
#'
#' Retains only numeric columns whose variance exceeds the given threshold.
#'
#' @param data A data.frame containing survey responses (rows = respondents,
#'   columns = items). Non-numeric columns are silently dropped before the
#'   variance calculation.
#' @param threshold Numeric scalar. Columns with variance **strictly greater
#'   than** this value are kept. Default is 0.2.
#'
#' @return A data.frame with the same rows as \code{data} but only the columns
#'   whose variance exceeds \code{threshold}.  If no columns pass the filter an
#'   empty data.frame (0 columns, same number of rows) is returned with a
#'   warning.
#'
#' @examples
#' df <- data.frame(
#'   q1 = c(1, 2, 3, 4, 5),
#'   q2 = c(1, 1, 1, 1, 1),   # variance == 0  -> dropped
#'   q3 = c(2, 3, 2, 4, 3)
#' )
#' variance_filter(df)
variance_filter <- function(data, threshold = 0.2) {
  if (!is.data.frame(data)) {
    stop("`data` must be a data.frame.")
  }
  if (!is.numeric(threshold) || length(threshold) != 1 || is.na(threshold)) {
    stop("`threshold` must be a single non-NA numeric value.")
  }

  # Keep only numeric columns
  numeric_cols <- vapply(data, is.numeric, logical(1))
  numeric_data <- data[, numeric_cols, drop = FALSE]

  if (ncol(numeric_data) == 0) {
    warning("No numeric columns found in `data`. Returning empty data.frame.")
    return(data.frame(matrix(nrow = nrow(data), ncol = 0)))
  }

  # Compute per-column variance (using sample variance, na.rm = TRUE)
  col_vars <- vapply(numeric_data, function(x) var(x, na.rm = TRUE), numeric(1))

  # Retain columns strictly above threshold
  keep <- col_vars > threshold
  retained <- numeric_data[, keep, drop = FALSE]

  if (ncol(retained) == 0) {
    warning(
      "No columns passed the variance filter (threshold = ", threshold, "). ",
      "Returning empty data.frame."
    )
  }

  retained
}
