# 04 | Prepare the pairs for the second part of the screening (protocol, section 4.5)
# Keeps the pairs in which both reviews were included and describes the
# references they have in common. No pair is excluded here.

library(httr2)      # requests to the API
library(purrr)      # repeat a step over a list
library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

read_text <- function(file) read_csv(file, col_types = cols(.default = "c"))

# 1. Pairs with both reviews included ----------------------------------------
included <- read_text("data/manual/04_review_decisions.csv") |>
  slice_tail(n = 1, by = review_id) |>       # the last decision counts
  filter(decision == "Include")

pairs <- read_text("data/processed/03_pairs.csv") |>
  filter(status == "Candidate", review_a %in% included$review_id, review_b %in% included$review_id)

pair_references <- read_text("data/processed/02_pair_references.csv") |>
  filter(pair_id %in% pairs$pair_id)

# 2. Ask Europe PMC what type of publication each reference is ---------------
# 50 references per request. Takes about one minute.
keys   <- unique(pair_references$ref_key)
pubmed <- str_remove(keys[str_starts(keys, "MED:")], "MED:")

get_types <- function(ids) {
  answer <- request("https://www.ebi.ac.uk/europepmc/webservices/rest/search") |>
    req_url_query(query = paste0("EXT_ID:(", paste(ids, collapse = " OR "), ") AND SRC:MED"),
                  resultType = "core", format = "json", pageSize = 100) |>
    req_retry(max_tries = 5, retry_on_failure = TRUE,
              is_transient = \(x) resp_status(x) %in% c(429, 500, 502, 503)) |>
    req_perform() |>
    resp_body_json()
  message(match(tail(ids, 1), pubmed), " of ", length(pubmed))
  map(answer$resultList$result, \(x) tibble(
    ref_key   = paste0("MED:", x$id),
    title     = str_remove_all(pluck(x, "title", .default = NA), "<[^>]+>"),
    authors   = pluck(x, "authorString", .default = NA),
    year      = pluck(x, "pubYear", .default = NA),
    pub_types = paste(unlist(x$pubTypeList$pubType), collapse = "; "),
    mesh      = paste(map_chr(x$meshHeadingList$meshHeading, "descriptorName"), collapse = "; ")
  )) |> list_rbind()
}
types <- map(split(pubmed, ceiling(seq_along(pubmed) / 50)), get_types) |> list_rbind()

# References that are not in PubMed: use what we already have
other <- read_text("data/processed/02_matched_references.csv") |>
  distinct(ref_key) |>
  filter(ref_key %in% setdiff(keys, types$ref_key))
original <- read_text("data/raw/02_references.csv") |>
  mutate(ref_key = case_when(!is.na(ref_id) ~ paste0(source, ":", ref_id),
                             !is.na(doi)    ~ paste0("DOI:", str_to_lower(doi)),
                             TRUE ~ paste0("TITLE:", str_remove_all(str_to_lower(title), "[^[:alnum:]]"), " ", year))) |>
  distinct(ref_key, .keep_all = TRUE)
other <- left_join(other, select(original, ref_key, title, authors, year), by = "ref_key")

# 3. Could the reference be a primary animal study? --------------------------
# Not likely if PubMed says it is a review or guideline, or a study only in humans
references <- bind_rows(types, other) |>
  mutate(
    review  = str_detect(coalesce(pub_types, ""), regex("review|meta-analysis|guideline|consensus|editorial", ignore_case = TRUE)),
    animals = str_detect(coalesce(mesh, ""), "\\bAnimals\\b"),
    humans  = str_detect(coalesce(mesh, ""), "\\bHumans\\b"),
    may_be_primary = !review & (animals | !humans),
    label   = paste(coalesce(str_extract(authors, "^.+?(?= [A-Z]+[,.]|,|$)"), "Unknown"), coalesce(year, ""))
  ) |>
  select(ref_key, label, title, year, pub_types, may_be_primary)

# 4. Names to check: same last name and same first initial -------------------
simplify <- function(x) x |> stringi::stri_trans_general("Latin-ASCII") |> str_to_lower() |> str_remove_all("[^a-z]")
authors  <- read_text("data/raw/03_authors.csv") |>
  mutate(name = paste(last_name, str_sub(coalesce(first_name, initials, ""), 1, 1)),
         key  = paste(simplify(last_name), str_sub(simplify(coalesce(first_name, initials, "")), 1, 1))) |>
  distinct(review_id, key, .keep_all = TRUE)

same_name <- pairs |>
  inner_join(select(authors, review_id, key, name), by = c("review_a" = "review_id"), relationship = "many-to-many") |>
  inner_join(select(authors, review_id, key), by = c("review_b" = "review_id", "key")) |>
  summarise(names_to_check = paste(name, collapse = "; "), .by = pair_id)

# 5. Save --------------------------------------------------------------------
result <- pairs |>
  select(pair_id, review_a, review_b, n_shared, date_a, date_b, days_apart) |>
  left_join(same_name, by = "pair_id") |>
  left_join(pair_references |>
              inner_join(references, by = "ref_key") |>
              summarise(n_primary = sum(may_be_primary), .by = pair_id), by = "pair_id")
stopifnot(!anyNA(result$n_primary))

write_csv(references, "data/processed/04_shared_references.csv", na = "")
write_csv(result,     "data/processed/04_pairs.csv", na = "")

message(nrow(result), " pairs. ", sum(result$n_primary > 0), " share a possible primary study and ",
        sum(result$n_primary == 0), " need the check by title.")
