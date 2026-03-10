# testthat.R
# Entry point for running all unit tests.
#
# Run from the project root:
#   Rscript tests/testthat.R

library(testthat)

# Run tests relative to the project root so that source() calls inside each
# test file that use file.path("..", "..", "scripts", ...) resolve correctly.
test_dir(file.path("tests", "testthat"), reporter = "progress")
