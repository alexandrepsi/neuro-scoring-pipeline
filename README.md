# neuro-scoring-pipeline

A research-grade survey scoring pipeline in R for computing composite indices
from questionnaire data.  The pipeline applies a **variance filter** to remove
low-information items and then derives **PCA-based composite scores**.  A
**Plumber REST API** exposes the pipeline for real-time JSON processing.

---

## Repository layout

```
neuro-scoring-pipeline/
├── scripts/
│   ├── variance_filter.R   # variance_filter()  — item-level variance filter
│   └── pca_scoring.R       # pca_score()        — PCA composite index scorer
├── api/
│   └── plumber.R           # Plumber REST API (POST /filter, /score, /pipeline)
├── tests/
│   ├── testthat.R          # test runner entry point
│   └── testthat/
│       ├── test_variance_filter.R
│       └── test_pca_scoring.R
└── README.md
```

---

## Requirements

| Package | Role |
|---------|------|
| `plumber` | REST API framework |
| `jsonlite` | JSON (de)serialisation in the API |
| `testthat` | Unit testing |

Install all dependencies in one go:

```r
install.packages(c("plumber", "jsonlite", "testthat"))
```

---

## Modules

### 1 — Variance filter (`scripts/variance_filter.R`)

Removes survey items (columns) whose sample variance falls at or below a
configurable threshold (default **0.2**).  Items with near-zero variance carry
little discriminating information and can destabilise PCA.

```r
source("scripts/variance_filter.R")

df <- data.frame(
  q1 = c(1, 2, 3, 4, 5),   # var = 2.5  ✓ kept
  q2 = c(1, 1, 1, 1, 1),   # var = 0.0  ✗ dropped
  q3 = c(1, 2, 1, 2, 1)    # var = 0.3  ✓ kept
)

filtered <- variance_filter(df, threshold = 0.2)
# → data.frame with columns q1 and q3
```

### 2 — PCA scoring (`scripts/pca_scoring.R`)

Runs PCA on the (filtered) item matrix and returns the component scores,
loadings, and variance-explained statistics.

```r
source("scripts/pca_scoring.R")

result <- pca_score(filtered, n_components = 1, scale = TRUE)

head(result$scores)             # respondent-level composite index (PC1)
result$variance_explained       # proportion of variance per component
result$cumulative_variance      # cumulative proportion
result$loadings                 # variable loadings / eigenvectors
```

### 3 — Plumber API (`api/plumber.R`)

Start the API from the project root:

```r
plumber::plumb("api/plumber.R")$run(host = "0.0.0.0", port = 8000)
```

#### `GET /health`

Returns `{"status":"ok","timestamp":"…"}`.

#### `POST /filter`

```json
{
  "data": [
    {"q1": 1, "q2": 1, "q3": 2},
    {"q1": 3, "q2": 1, "q3": 3},
    {"q1": 5, "q2": 1, "q3": 2}
  ],
  "threshold": 0.2
}
```

Returns the filtered item set and metadata.

#### `POST /score`

```json
{
  "data": [
    {"q1": 1, "q3": 2},
    {"q1": 3, "q3": 3},
    {"q1": 5, "q3": 2}
  ],
  "n_components": 1,
  "scale": true,
  "center": true
}
```

Returns PC scores, loadings, and variance-explained statistics.

#### `POST /pipeline`

Runs the full filter → score pipeline in a single request:

```json
{
  "data": [
    {"q1": 1, "q2": 1, "q3": 2},
    {"q1": 3, "q2": 1, "q3": 3},
    {"q1": 5, "q2": 1, "q3": 2}
  ],
  "threshold": 0.2,
  "n_components": 1
}
```

---

## Running the tests

Execute all unit tests from the project root:

```r
Rscript tests/testthat.R
```

Or interactively inside R:

```r
library(testthat)
test_dir("tests/testthat", reporter = "progress")
```

---

## Design notes

* **Variance filter threshold** — the default of **0.2** is a conservative
  threshold that drops near-constant Likert items before factor analysis,
  consistent with common pre-processing practice in psychometric pipelines.
* **PCA scaling** — items are scaled to unit variance by default (`scale = TRUE`)
  so that differences in response range do not inflate the contribution of any
  single item.
* **API idempotency** — all endpoints are stateless; each request is
  self-contained.