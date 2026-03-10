# plumber.R
# Plumber REST API for the neuro-scoring-pipeline.
#
# Endpoints:
#   POST /filter   — apply variance filter to a JSON array of survey responses
#   POST /score    — compute PCA-based composite scores
#   POST /pipeline — run the full filter + score pipeline in one call
#
# To start the API locally:
#   Rscript -e "plumber::plumb('api/plumber.R')$run(host='0.0.0.0', port=8000)"

library(plumber)

# Load pipeline functions.
# The API is expected to be started from the project root:
#   Rscript -e "plumber::plumb('api/plumber.R')$run(...)"
# All paths below are therefore relative to the project root.
source("scripts/variance_filter.R")
source("scripts/pca_scoring.R")

#* @apiTitle Neuro Scoring Pipeline API
#* @apiDescription Real-time survey scoring: variance filtering and
#*   PCA-based composite index computation.
#* @apiVersion 1.0.0

# ---------------------------------------------------------------------------
# Health check
# ---------------------------------------------------------------------------

#* Ping / health-check endpoint
#* @get /health
#* @serializer json
function() {
  list(status = "ok", timestamp = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ"))
}

# ---------------------------------------------------------------------------
# POST /filter
# ---------------------------------------------------------------------------

#* Apply a variance filter to survey response data
#*
#* Accepts a JSON object with a \code{data} key containing an array of objects
#* (one object per respondent, keys are item names) and an optional
#* \code{threshold} key (default 0.2).
#*
#* @param req The request object (body parsed as JSON)
#* @post /filter
#* @serializer json
function(req) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody, simplifyDataFrame = TRUE),
                   error = function(e) NULL)

  if (is.null(body) || is.null(body$data)) {
    stop("Request body must be JSON with a 'data' key containing an array of objects.")
  }

  threshold <- if (!is.null(body$threshold)) as.numeric(body$threshold) else 0.2
  df        <- as.data.frame(body$data)

  filtered  <- variance_filter(df, threshold = threshold)

  list(
    n_items_input    = ncol(df),
    n_items_retained = ncol(filtered),
    items_retained   = names(filtered),
    data             = filtered
  )
}

# ---------------------------------------------------------------------------
# POST /score
# ---------------------------------------------------------------------------

#* Compute PCA-based composite scores for survey data
#*
#* Accepts a JSON object with a \code{data} key (array of respondent objects),
#* an optional \code{n_components} key (default 1), an optional \code{scale}
#* boolean (default true), and an optional \code{center} boolean (default true).
#*
#* @param req The request object (body parsed as JSON)
#* @post /score
#* @serializer json
function(req) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody, simplifyDataFrame = TRUE),
                   error = function(e) NULL)

  if (is.null(body) || is.null(body$data)) {
    stop("Request body must be JSON with a 'data' key containing an array of objects.")
  }

  df           <- as.data.frame(body$data)
  n_components <- if (!is.null(body$n_components)) as.integer(body$n_components) else 1L
  scale_items  <- if (!is.null(body$scale))        as.logical(body$scale)        else TRUE
  center_items <- if (!is.null(body$center))       as.logical(body$center)       else TRUE

  result <- pca_score(df,
                      n_components = n_components,
                      scale        = scale_items,
                      center       = center_items)

  list(
    n_components        = n_components,
    variance_explained  = result$variance_explained,
    cumulative_variance = result$cumulative_variance,
    loadings            = result$loadings,
    scores              = result$scores
  )
}

# ---------------------------------------------------------------------------
# POST /pipeline
# ---------------------------------------------------------------------------

#* Run the full pipeline: variance filter followed by PCA scoring
#*
#* Accepts a JSON object with:
#*   \code{data} — array of respondent objects (required)
#*   \code{threshold} — variance filter threshold (default 0.2)
#*   \code{n_components} — number of PCA components (default 1)
#*   \code{scale} — scale items before PCA (default true)
#*   \code{center} — center items before PCA (default true)
#*
#* @param req The request object (body parsed as JSON)
#* @post /pipeline
#* @serializer json
function(req) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody, simplifyDataFrame = TRUE),
                   error = function(e) NULL)

  if (is.null(body) || is.null(body$data)) {
    stop("Request body must be JSON with a 'data' key containing an array of objects.")
  }

  df           <- as.data.frame(body$data)
  threshold    <- if (!is.null(body$threshold))    as.numeric(body$threshold)    else 0.2
  n_components <- if (!is.null(body$n_components)) as.integer(body$n_components) else 1L
  scale_items  <- if (!is.null(body$scale))        as.logical(body$scale)        else TRUE
  center_items <- if (!is.null(body$center))       as.logical(body$center)       else TRUE

  # Step 1: variance filter
  filtered <- variance_filter(df, threshold = threshold)

  if (ncol(filtered) < 2) {
    stop("After variance filtering, fewer than 2 items remain. ",
         "PCA cannot be performed. Try lowering the threshold.")
  }

  # Step 2: PCA scoring
  result <- pca_score(filtered,
                      n_components = n_components,
                      scale        = scale_items,
                      center       = center_items)

  list(
    pipeline_steps = list(
      variance_filter = list(
        threshold        = threshold,
        n_items_input    = ncol(df),
        n_items_retained = ncol(filtered),
        items_retained   = names(filtered)
      ),
      pca_scoring = list(
        n_components        = n_components,
        scale               = scale_items,
        center              = center_items,
        variance_explained  = result$variance_explained,
        cumulative_variance = result$cumulative_variance
      )
    ),
    loadings = result$loadings,
    scores   = result$scores
  )
}
