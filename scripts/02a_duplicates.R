# 02a | Duplicate records
# The same article can have more than one record in Europe PMC.
# Records with the same title are the same article. We keep one of them.

library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

reviews <- read_csv("data/raw/01_reviews.csv", col_types = cols(.default = "c"))

# 1. Simplify the titles -----------------------------------------------------
# Remove italics tags, capital letters, spaces and punctuation, so that small
# differences in writing do not hide a duplicate.
reviews <- reviews |>
  mutate(simple_title = title |>
           str_replace_all(c("&lt;" = "<", "&gt;" = ">")) |>
           str_remove_all("<[^>]+>") |>
           str_to_lower() |>
           str_remove_all("[^[:alnum:]]"))

# 2. Choose the record to keep -----------------------------------------------
# PubMed records (MED) come first. Between two PubMed records, the oldest.
reviews <- reviews |>
  arrange(source != "MED", id) |>
  group_by(simple_title) |>
  mutate(kept_id = first(id)) |>
  ungroup()

unique_reviews <- filter(reviews, id == kept_id) |> select(-simple_title, -kept_id)
duplicates     <- filter(reviews, id != kept_id) |> select(id, kept_id, source, title)

# 3. Save --------------------------------------------------------------------
write_csv(unique_reviews, "data/processed/02_unique_reviews.csv", na = "")
write_csv(duplicates,     "data/processed/02_duplicates.csv", na = "")

message(nrow(reviews), " records, ", nrow(duplicates), " duplicates, ",
        nrow(unique_reviews), " unique reviews")
