# 03a | Authors of the reviews (protocol, section 4.3)
# Downloads from Europe PMC the names, ORCID identifiers and affiliations of the
# authors of the paired reviews. Takes about one minute.

library(httr2)      # requests to the API
library(purrr)      # repeat a step over a list
library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

pairs   <- read_csv("data/processed/02_pairs.csv", col_types = cols(.default = "c"))
reviews <- read_csv("data/processed/02_unique_reviews.csv", col_types = cols(.default = "c")) |>
  filter(id %in% c(pairs$review_a, pairs$review_b))

# 1. Download 50 reviews at a time ------------------------------------------
get_reviews <- function(ids) {
  page <- request("https://www.ebi.ac.uk/europepmc/webservices/rest/search") |>
    req_url_query(query = paste0("EXT_ID:(", paste(ids, collapse = " OR "), ")"),
                  resultType = "core", format = "json", pageSize = 1000) |>
    req_retry(max_tries = 5, retry_on_failure = TRUE,
              is_transient = \(x) resp_status(x) %in% c(429, 500, 502, 503)) |>
    req_perform() |>
    resp_body_json()
  message(match(tail(ids, 1), reviews$id), " of ", nrow(reviews))
  page$resultList$result
}

groups  <- split(reviews$id, ceiling(seq_len(nrow(reviews)) / 50))
records <- list_flatten(unname(map(groups, get_reviews)))
records <- keep(records, \(x) paste(x$source, x$id) %in% paste(reviews$source, reviews$id))
stopifnot(length(records) == nrow(reviews))   # stop if any review is missing

# 2. One row per author ------------------------------------------------------
text <- function(x, ...) as.character(pluck(x, ..., .default = NA))

authors <- map(records, \(review) {
  people <- review$authorList$author
  tibble(
    review_id   = rep(review$id, length(people)),
    position    = seq_along(people),
    first_name  = map_chr(people, text, "firstName"),
    last_name   = map_chr(people, text, "lastName"),
    initials    = map_chr(people, text, "initials"),
    orcid       = map_chr(people, \(x) if (identical(x$authorId$type, "ORCID")) x$authorId$value else NA),
    affiliation = map_chr(people, \(x) paste(map_chr(x$authorAffiliationDetailsList$authorAffiliation,
                                                    text, "affiliation"), collapse = " | "))
  )
}) |>
  list_rbind() |>
  filter(!is.na(last_name))                   # leaves out names of groups

# 3. Save --------------------------------------------------------------------
write_csv(authors, "data/raw/03_authors.csv", na = "")

message(nrow(authors), " authors in ", n_distinct(authors$review_id), " reviews. ",
        "With ORCID: ", round(100 * mean(!is.na(authors$orcid))), "%. ",
        "With affiliation: ", round(100 * mean(authors$affiliation != "")), "%.")
