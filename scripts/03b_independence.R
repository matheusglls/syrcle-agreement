# 03b | Independence of the reviews (protocol, section 4.3)
# Finds the pairs with an author in common and the pairs published more than
# 12 months apart. Both are checked again by hand during screening.

library(dplyr)      # tables
library(tidyr)      # one row per institution
library(stringr)    # text
library(readr)      # read and save csv files

read_text <- function(file) read_csv(file, col_types = cols(.default = "c"))
pairs   <- read_text("data/processed/02_pairs.csv")
reviews <- read_text("data/processed/02_unique_reviews.csv")
authors <- read_text("data/raw/03_authors.csv")

# 1. Prepare names and institutions ------------------------------------------
# Remove accents, capital letters, spaces and punctuation
simplify <- function(x) {
  x |> stringi::stri_trans_general("Latin-ASCII") |> str_to_lower() |> str_remove_all("[^a-z]")
}

authors <- authors |>
  mutate(
    author     = str_squish(paste(coalesce(first_name, initials, ""), last_name)),
    # First name without middle initials: "Thiago F A" becomes "thiago"
    first      = simplify(str_remove_all(coalesce(first_name, ""), "\\b\\p{L}\\b\\.?")),
    full_name  = if_else(first == "", NA, paste(first, simplify(last_name))),
    short_name = paste(str_sub(simplify(coalesce(first_name, initials, "")), 1, 1), simplify(last_name))
  )

# One row per institution of each author
institutions <- authors |>
  separate_longer_delim(affiliation, delim = regex("[,;|]")) |>
  filter(str_detect(affiliation, regex("univers|hospital|institut|academy|college|cent(er|re)", ignore_case = TRUE))) |>
  mutate(institution = simplify(affiliation)) |>
  distinct(review_id, author, full_name, short_name, institution)

# 2. Compare the authors of the two reviews of each pair ---------------------
# Returns the pairs in which an author has the same value in the given columns
same <- function(data, columns) {
  data <- filter(data, if_all(all_of(columns), \(x) !is.na(x)))
  data <- select(data, review_id, author, all_of(columns))
  pairs |>
    inner_join(data, by = c("review_a" = "review_id"), relationship = "many-to-many") |>
    inner_join(data, by = c("review_b" = "review_id", columns), suffix = c("", "_b"),
               relationship = "many-to-many") |>
    summarise(author = paste(unique(author), collapse = "; "), .by = pair_id)
}

same_orcid       <- same(authors, "orcid")
same_name_place  <- same(institutions, c("full_name", "institution"))
same_name        <- same(authors, "full_name")
same_short_place <- same(institutions, c("short_name", "institution"))

# 3. Compare the publication dates -------------------------------------------
# Exactly 12 months apart is still accepted
within_months <- function(date_1, date_2, limit) {
  first  <- pmin(date_1, date_2)
  last   <- pmax(date_1, date_2)
  part   <- function(date, format) as.integer(format(date, format))
  months <- 12 * (part(last, "%Y") - part(first, "%Y")) + part(last, "%m") - part(first, "%m")
  months < limit | (months == limit & part(last, "%d") <= part(first, "%d"))
}

dates <- transmute(reviews, id, date = as.Date(first_date))

# 4. Join everything ---------------------------------------------------------
result <- pairs |>
  left_join(rename(dates, date_a = date), by = c("review_a" = "id")) |>
  left_join(rename(dates, date_b = date), by = c("review_b" = "id")) |>
  mutate(
    days_apart = abs(as.integer(date_a - date_b)),
    shared_author = coalesce(same_orcid$author[match(pair_id, same_orcid$pair_id)],
                             same_name_place$author[match(pair_id, same_name_place$pair_id)]),
    # Only the name, or only the initials and the institution: to check by hand
    possible_author = if_else(is.na(shared_author),
                              coalesce(same_name$author[match(pair_id, same_name$pair_id)],
                                       same_short_place$author[match(pair_id, same_short_place$pair_id)]), NA),
    within_12_months = within_months(date_a, date_b, 12),
    within_6_months  = within_months(date_a, date_b, 6),
    status = case_when(!is.na(shared_author)  ~ "Shared author",
                       !within_12_months      ~ "More than 12 months apart",
                       TRUE                   ~ "Candidate")
  )

# 5. Save --------------------------------------------------------------------
write_csv(result, "data/processed/03_pairs.csv", na = "")

candidates <- filter(result, status == "Candidate")
print(count(result, status))
message(nrow(candidates), " candidate pairs, ", n_distinct(c(candidates$review_a, candidates$review_b)),
        " reviews. In ", sum(!is.na(candidates$possible_author)), " pairs an author must be checked.")
