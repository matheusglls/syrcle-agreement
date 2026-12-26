# 02b | Reference lists of the reviews (protocol, section 4.2)
# Downloads from Europe PMC the references cited by each review.
# Takes about 15 minutes. It only needs to run once.

library(httr2)      # requests to the API
library(purrr)      # repeat a step over a list
library(dplyr)      # tables
library(readr)      # read and save csv files

reviews <- read_csv("data/processed/02_unique_reviews.csv", col_types = cols(.default = "c"))

# 1. Download ----------------------------------------------------------------
# One request per review. A failed request is tried again up to 5 times.
get_references <- function(source, id) {
  request("https://www.ebi.ac.uk/europepmc/webservices/rest") |>
    req_url_path_append(source, id, "references") |>
    req_url_query(format = "json", pageSize = 1000) |>
    req_retry(max_tries = 5, retry_on_failure = TRUE,
              is_transient = \(x) resp_status(x) %in% c(429, 500, 502, 503)) |>
    req_perform() |>
    resp_body_json()
}

pages <- map2(reviews$source, reviews$id, get_references, .progress = TRUE)

# 2. One row per reference ---------------------------------------------------
field <- function(refs, name) map_chr(refs, \(x) as.character(pluck(x, name, .default = NA)))

references <- map2(reviews$id, pages, \(review_id, page) {
  refs <- page$referenceList$reference
  tibble(
    review_id = rep(review_id, length(refs)),
    source    = field(refs, "source"),
    ref_id    = field(refs, "id"),
    doi       = field(refs, "doi"),
    title     = field(refs, "title"),
    authors   = field(refs, "authorString"),
    journal   = field(refs, "journalAbbreviation"),
    year      = field(refs, "pubYear")
  )
}) |>
  list_rbind()

# 3. Check that every list came complete -------------------------------------
counts <- tibble(
  review_id  = reviews$id,
  reported   = map_int(pages, \(page) as.integer(page$hitCount)),
  downloaded = map_int(pages, \(page) length(page$referenceList$reference))
)
stopifnot(all(counts$reported == counts$downloaded))

# 4. Save --------------------------------------------------------------------
write_csv(references, "data/raw/02_references.csv", na = "")
write_csv(counts,     "data/raw/02_reference_counts.csv")

message(nrow(reviews), " reviews, ", nrow(references), " references, ",
        sum(counts$downloaded == 0), " reviews without a reference list")
