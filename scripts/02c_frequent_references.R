# 02c | Frequently cited references (protocol, section 4.2)
# Finds the references cited by 10 or more reviews. They are checked by hand
# in the app apps/02_references, because many are methods papers or guidelines.

library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

references <- read_csv("data/raw/02_references.csv", col_types = cols(.default = "c"))

# 1. Recognize the same reference in different reviews -----------------------
# Most references have an identifier (PMID). When there is none, we compare the
# DOI. When there is no DOI, we compare the title and the year.
references <- references |>
  mutate(
    simple_title = str_remove_all(str_to_lower(title), "[^[:alnum:]]"),
    title_year   = if_else(str_length(simple_title) >= 20, paste(simple_title, year), NA),
    ref_key      = case_when(!is.na(ref_id)     ~ paste0(source, ":", ref_id),
                             !is.na(doi)        ~ paste0("DOI:", str_to_lower(doi)),
                             !is.na(title_year) ~ paste0("TITLE:", title_year))
  ) |>
  filter(!is.na(ref_key))

# If a reference without PMID has the same title and year as one with PMID,
# it is the same reference.
with_id <- references |>
  filter(!is.na(ref_id), !is.na(title_year)) |>
  distinct(title_year, .keep_all = TRUE) |>
  select(title_year, id_key = ref_key)

references <- references |>
  left_join(with_id, by = "title_year") |>
  mutate(ref_key = if_else(is.na(ref_id), coalesce(id_key, ref_key), ref_key)) |>
  distinct(review_id, ref_key, .keep_all = TRUE)   # counts once per review

# 2. References cited by 10 or more reviews ----------------------------------
frequent <- references |>
  arrange(is.na(ref_id)) |>
  group_by(ref_key) |>
  summarise(n_reviews = n(), across(c(title, authors, journal, year), first)) |>
  filter(n_reviews >= 10) |>
  arrange(desc(n_reviews), ref_key)

# 3. Save --------------------------------------------------------------------
write_csv(select(references, review_id, ref_key), "data/processed/02_matched_references.csv")
write_csv(frequent, "data/processed/02_frequent_references.csv", na = "")

message(n_distinct(references$ref_key), " different references, ",
        nrow(frequent), " cited by 10 or more reviews")
