# pca_scoring.R
# PCA-based composite index scoring for survey data.
#
# Usage:
#   source("scripts/pca_scoring.R")
#   result <- pca_score(df, n_components = 1, scale = TRUE)

#' Compute PCA-based composite scores for survey items
#'
#' Runs Principal Component Analysis on the supplied data and returns the
#' projected scores (i.e., rotated data in the PC space) along with a summary
#' of the explained variance.
#'
#' @param data A numeric data.frame or matrix (rows = respondents,
#'   columns = items). Non-numeric columns are dropped with a warning before
#'   the PCA is performed.
#' @param n_components Integer. Number of principal components to retain.
#'   Must be >= 1 and <= \code{min(nrow(data), ncol(data))}. Default is 1
#'   (returns a single composite index).
#' @param scale Logical. Whether to scale items to unit variance before PCA.
#'   Default is \code{TRUE} (recommended when items are on different scales).
#' @param center Logical. Whether to mean-center items before PCA. Default
#'   is \code{TRUE}.
#'
#' @return A named list with the following elements:
#'   \describe{
#'     \item{\code{scores}}{A data.frame of PC scores with \code{n_components}
#'       columns named \code{PC1}, \code{PC2}, …}
#'     \item{\code{loadings}}{A matrix of variable loadings (eigenvectors).}
#'     \item{\code{variance_explained}}{A numeric vector of the proportion of
#'       variance explained by each retained component.}
#'     \item{\code{cumulative_variance}}{Cumulative proportion of variance
#'       explained.}
#'     \item{\code{pca_object}}{The raw \code{prcomp} object for further
#'       inspection.}
#'   }
#'
#' @examples
#' set.seed(42)
#' df <- as.data.frame(matrix(rnorm(100), nrow = 20, ncol = 5))
#' result <- pca_score(df, n_components = 2)
#' head(result$scores)
#' result$variance_explained
pca_score <- function(data, n_components = 1, scale = TRUE, center = TRUE) {
  # ---------- input validation ------------------------------------------------
  if (!is.data.frame(data) && !is.matrix(data)) {
    stop("`data` must be a data.frame or matrix.")
  }
  if (!is.numeric(n_components) || length(n_components) != 1 ||
      n_components < 1 || n_components != as.integer(n_components)) {
    stop("`n_components` must be a single positive integer.")
  }
  n_components <- as.integer(n_components)

  # Drop non-numeric columns
  if (is.data.frame(data)) {
    numeric_cols <- vapply(data, is.numeric, logical(1))
    if (any(!numeric_cols)) {
      warning("Non-numeric columns dropped before PCA: ",
              paste(names(data)[!numeric_cols], collapse = ", "))
      data <- data[, numeric_cols, drop = FALSE]
    }
  }

  if (ncol(data) < 2) {
    stop("At least 2 numeric columns are required to run PCA.")
  }
  if (nrow(data) < 2) {
    stop("At least 2 observations (rows) are required to run PCA.")
  }

  max_components <- min(nrow(data), ncol(data))
  if (n_components > max_components) {
    stop(
      "`n_components` (", n_components, ") exceeds the maximum allowable ",
      "number of components (", max_components, ") for the supplied data."
    )
  }

  # ---------- PCA -------------------------------------------------------------
  pca_obj <- prcomp(data, center = center, scale. = scale)

  # Proportion of variance explained
  sdev        <- pca_obj$sdev
  var_exp     <- (sdev^2) / sum(sdev^2)
  cum_var_exp <- cumsum(var_exp)

  # Retain requested components
  scores   <- as.data.frame(pca_obj$x[, seq_len(n_components), drop = FALSE])
  loadings <- pca_obj$rotation[, seq_len(n_components), drop = FALSE]

  list(
    scores             = scores,
    loadings           = loadings,
    variance_explained = var_exp[seq_len(n_components)],
    cumulative_variance = cum_var_exp[seq_len(n_components)],
    pca_object         = pca_obj
  )
}
