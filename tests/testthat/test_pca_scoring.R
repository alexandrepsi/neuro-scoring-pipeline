# test_pca_scoring.R
# Unit tests for pca_score() in scripts/pca_scoring.R

library(testthat)

# Source the function under test (path relative to project root)
source(file.path("..", "..", "scripts", "pca_scoring.R"))

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

make_numeric_df <- function(seed = 42, n = 30, p = 5) {
  set.seed(seed)
  as.data.frame(matrix(rnorm(n * p), nrow = n, ncol = p,
                       dimnames = list(NULL, paste0("q", seq_len(p)))))
}

# ---------------------------------------------------------------------------
# Return structure
# ---------------------------------------------------------------------------

test_that("pca_score returns a list with expected elements", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 1)

  expect_type(result, "list")
  expect_named(result,
               c("scores", "loadings", "variance_explained",
                 "cumulative_variance", "pca_object"),
               ignore.order = FALSE)
})

test_that("scores data.frame has n_components columns", {
  df <- make_numeric_df()
  for (k in 1:3) {
    result <- pca_score(df, n_components = k)
    expect_equal(ncol(result$scores), k,
                 info = paste("n_components =", k))
  }
})

test_that("scores data.frame has same number of rows as input", {
  df     <- make_numeric_df(n = 20)
  result <- pca_score(df, n_components = 2)
  expect_equal(nrow(result$scores), 20L)
})

test_that("PC columns are named PC1, PC2, …", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 3)
  expect_equal(names(result$scores), c("PC1", "PC2", "PC3"))
})

# ---------------------------------------------------------------------------
# Variance explained
# ---------------------------------------------------------------------------

test_that("variance_explained sums to <=1 across all components", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = ncol(df))
  expect_lte(sum(result$variance_explained), 1 + 1e-9)
})

test_that("variance_explained values are positive", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 2)
  expect_true(all(result$variance_explained > 0))
})

test_that("cumulative_variance is non-decreasing", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 4)
  cv     <- result$cumulative_variance
  expect_true(all(diff(cv) >= 0))
})

test_that("cumulative_variance last value equals sum of variance_explained", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 3)
  expect_equal(result$cumulative_variance[3],
               sum(result$variance_explained),
               tolerance = 1e-9)
})

# ---------------------------------------------------------------------------
# Loadings
# ---------------------------------------------------------------------------

test_that("loadings matrix has correct dimensions", {
  df     <- make_numeric_df(p = 5)
  result <- pca_score(df, n_components = 2)
  expect_equal(dim(result$loadings), c(5L, 2L))
})

# ---------------------------------------------------------------------------
# Scale and center options
# ---------------------------------------------------------------------------

test_that("scale = FALSE produces different scores than scale = TRUE", {
  df      <- make_numeric_df()
  scaled  <- pca_score(df, n_components = 1, scale = TRUE)
  unscaled <- pca_score(df, n_components = 1, scale = FALSE)
  expect_false(isTRUE(all.equal(scaled$scores$PC1, unscaled$scores$PC1)))
})

# ---------------------------------------------------------------------------
# pca_object
# ---------------------------------------------------------------------------

test_that("pca_object is a prcomp object", {
  df     <- make_numeric_df()
  result <- pca_score(df, n_components = 1)
  expect_s3_class(result$pca_object, "prcomp")
})

# ---------------------------------------------------------------------------
# Input validation
# ---------------------------------------------------------------------------

test_that("non-data.frame/matrix input raises an error", {
  expect_error(pca_score(list(q1 = 1:5, q2 = 1:5)),
               "`data` must be a data.frame or matrix")
})

test_that("fewer than 2 numeric columns raises an error", {
  df <- data.frame(q1 = 1:10)
  expect_error(pca_score(df), "At least 2 numeric columns")
})

test_that("fewer than 2 rows raises an error", {
  df <- data.frame(q1 = 1, q2 = 2)
  expect_error(pca_score(df), "At least 2 observations")
})

test_that("n_components exceeding max raises an error", {
  df <- make_numeric_df(n = 10, p = 3)
  expect_error(pca_score(df, n_components = 20),
               "exceeds the maximum allowable")
})

test_that("non-integer n_components raises an error", {
  df <- make_numeric_df()
  expect_error(pca_score(df, n_components = 1.5),
               "`n_components` must be a single positive integer")
})

test_that("non-numeric columns are dropped with a warning", {
  df <- make_numeric_df()
  df$label <- letters[seq_len(nrow(df))]
  expect_warning(result <- pca_score(df, n_components = 1),
                 regexp = "Non-numeric columns dropped")
  expect_equal(nrow(result$scores), nrow(df))
})
