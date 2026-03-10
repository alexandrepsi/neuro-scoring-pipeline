# test_variance_filter.R
# Unit tests for variance_filter() in scripts/variance_filter.R

library(testthat)

# Source the function under test (path relative to project root)
source(file.path("..", "..", "scripts", "variance_filter.R"))

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

make_survey <- function() {
  data.frame(
    q1 = c(1, 2, 3, 4, 5),   # var = 2.5   -> kept   (> 0.2)
    q2 = c(1, 1, 1, 1, 1),   # var = 0.0   -> dropped
    q3 = c(1, 2, 1, 2, 1),   # var = 0.3   -> kept   (> 0.2)
    q4 = c(3, 3, 3, 3, 3.1), # var ~ 0.002 -> dropped
    q5 = c(5, 4, 3, 2, 1)    # var = 2.5   -> kept   (> 0.2)
  )
}

# ---------------------------------------------------------------------------
# Basic behaviour
# ---------------------------------------------------------------------------

test_that("columns below threshold are removed", {
  df     <- make_survey()
  result <- variance_filter(df, threshold = 0.2)
  expect_false("q2" %in% names(result))
  expect_false("q4" %in% names(result))
})

test_that("columns above threshold are retained", {
  df     <- make_survey()
  result <- variance_filter(df, threshold = 0.2)
  expect_true("q1" %in% names(result))
  expect_true("q3" %in% names(result))
  expect_true("q5" %in% names(result))
})

test_that("default threshold is 0.2", {
  df      <- make_survey()
  default <- variance_filter(df)
  explicit <- variance_filter(df, threshold = 0.2)
  expect_equal(names(default), names(explicit))
})

test_that("row count is preserved after filtering", {
  df     <- make_survey()
  result <- variance_filter(df, threshold = 0.2)
  expect_equal(nrow(result), nrow(df))
})

test_that("data values are unchanged for retained columns", {
  df     <- make_survey()
  result <- variance_filter(df, threshold = 0.2)
  expect_equal(result$q1, df$q1)
  expect_equal(result$q3, df$q3)
})

# ---------------------------------------------------------------------------
# Custom threshold
# ---------------------------------------------------------------------------

test_that("higher threshold removes more columns", {
  df      <- make_survey()
  strict  <- variance_filter(df, threshold = 2.0)   # only var > 2.0
  lenient <- variance_filter(df, threshold = 0.2)
  expect_true(ncol(strict) <= ncol(lenient))
})

test_that("threshold of 0 retains all non-zero-variance columns", {
  df     <- make_survey()
  result <- variance_filter(df, threshold = 0)
  # q2 (var = 0) and q4 (var ~ 0.002) should still be retained (> 0)
  expect_true("q1" %in% names(result))
  # q2 has exact zero variance -> dropped even at threshold = 0 (strict >)
  expect_false("q2" %in% names(result))
})

# ---------------------------------------------------------------------------
# Edge cases
# ---------------------------------------------------------------------------

test_that("non-numeric columns are silently excluded", {
  df <- data.frame(
    id = letters[1:5],
    q1 = c(1, 2, 3, 4, 5),
    stringsAsFactors = FALSE
  )
  result <- variance_filter(df, threshold = 0.2)
  expect_false("id" %in% names(result))
  expect_true("q1" %in% names(result))
})

test_that("all-constant data returns empty data.frame with a warning", {
  df <- data.frame(q1 = rep(1, 5), q2 = rep(2, 5))
  expect_warning(result <- variance_filter(df, threshold = 0.2),
                 regexp = "No columns passed")
  expect_equal(ncol(result), 0L)
  expect_equal(nrow(result), 5L)
})

test_that("no-numeric-column input returns empty data.frame with a warning", {
  df <- data.frame(a = letters[1:5], b = LETTERS[1:5],
                   stringsAsFactors = FALSE)
  expect_warning(result <- variance_filter(df, threshold = 0.2),
                 regexp = "No numeric columns")
  expect_equal(ncol(result), 0L)
})

# ---------------------------------------------------------------------------
# Input validation
# ---------------------------------------------------------------------------

test_that("non-data.frame input raises an error", {
  expect_error(variance_filter(list(q1 = 1:5)), "`data` must be a data.frame")
})

test_that("non-numeric threshold raises an error", {
  df <- make_survey()
  expect_error(variance_filter(df, threshold = "high"), "`threshold` must be")
})

test_that("NA threshold raises an error", {
  df <- make_survey()
  expect_error(variance_filter(df, threshold = NA_real_), "`threshold` must be")
})
