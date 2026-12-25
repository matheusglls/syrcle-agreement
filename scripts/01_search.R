# 01 | Literature search (protocol, section 4.1)
# Searches Europe PMC and saves the metadata of the candidate reviews.

library(httr2)      # requests to the API
library(purrr)      # repeat a step over a list
library(dplyr)      # tables
library(stringr)    # text
library(readr)      # save csv files

# 1. Search queries ----------------------------------------------------------
strategies <- c(
  mention   = 'SYRCLE',
  full_name = '("Systematic Review Centre for Laboratory Animal Experimentation" OR
                "Systematic Review Center for Laboratory Animal Experimentation")',
  citation  = 'CITES:24667063_MED'  # Hooijmans et al. (2014), PMID 24667063
)
filters <- '(TITLE_ABS:"meta-analysis" OR TITLE_ABS:"meta-analyses" OR TITLE_ABS:"meta analysis")
            AND FIRST_PDATE:[2014-03-26 TO 2026-12-25]
            NOT SRC:PPR'            # PPR = preprints

queries <- str_squish(paste(strategies, "AND", filters))

# 2. Function that runs one query --------------------------------------------
# The API returns up to 1,000 records per page, so we ask for pages until the end.
search_epmc <- function(query, attempts = 3) {
  records <- list()
  cursor  <- "*"
  repeat {
    page <- request("https://www.ebi.ac.uk/europepmc/webservices/rest/search") |>
      req_url_query(query = query, resultType = "core", format = "json",
                    pageSize = 1000, cursorMark = cursor) |>
      req_retry(max_tries = 5) |>
      req_perform() |>
      resp_body_json()
    if (length(page$resultList$result) == 0) break
    records <- c(records, page$resultList$result)
    cursor  <- page$nextCursorMark
    if (is.null(cursor)) break
  }

  # Compare with the total reported by the API. If records are missing, try again.
  if (length(records) == page$hitCount) return(records)
  if (attempts == 1) stop("Incomplete search. Nothing was saved. Run the script again.")
  Sys.sleep(5)
  search_epmc(query, attempts - 1)
}

# 3. Run the three searches --------------------------------------------------
results <- map(set_names(queries, names(strategies)), search_epmc)

search_log <- tibble(
  strategy = names(strategies),
  query    = queries,
  records  = lengths(results),
  run_at   = format(Sys.time(), "%Y-%m-%d %H:%M %Z")
)

# 4. Join the searches: one row per review -----------------------------------
found_by <- map(results, \(x) map_chr(x, "id"))
all_records <- list_flatten(unname(results))
all_records <- all_records[!duplicated(map_chr(all_records, "id"))]
all_records <- all_records[order(map_chr(all_records, "id"))]  # fixed order

field <- function(...) map_chr(all_records, \(x) as.character(pluck(x, ..., .default = NA)))

reviews <- tibble(
  id          = field("id"),
  source      = field("source"),
  pmid        = field("pmid"),
  pmcid       = field("pmcid"),
  doi         = field("doi"),
  title       = field("title"),
  authors     = field("authorString"),
  journal     = field("journalInfo", "journal", "title"),
  first_date  = field("firstPublicationDate"),
  open_access = field("isOpenAccess"),
  mention     = id %in% found_by$mention,
  full_name   = id %in% found_by$full_name,
  citation    = id %in% found_by$citation
)

# 5. Save --------------------------------------------------------------------
write_csv(search_log, "data/raw/01_search_log.csv")
write_csv(reviews,    "data/raw/01_reviews.csv", na = "")

# Abstracts may be under copyright: kept on the computer, not on GitHub
dir.create("data/private", showWarnings = FALSE)
write_csv(tibble(id = reviews$id, abstract = field("abstractText")),
          "data/private/01_abstracts.csv", na = "")
