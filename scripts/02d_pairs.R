# 02d | Pairs of reviews (protocol, section 4.2)
# Removes the references excluded in the app and pairs the reviews that still
# have at least one reference in common.

library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

references <- read_csv("data/processed/02_matched_references.csv", col_types = cols(.default = "c"))
frequent   <- read_csv("data/processed/02_frequent_references.csv", col_types = cols(.default = "c"))

# If a reference was decided more than once, the last decision counts
decisions <- read_csv("data/manual/02_reference_decisions.csv", col_types = cols(.default = "c")) |>
  slice_tail(n = 1, by = ref_key)

# 1. All frequently cited references must have been checked ------------------
not_checked <- setdiff(frequent$ref_key, decisions$ref_key)
if (length(not_checked) > 0) stop(length(not_checked), " references were not checked yet.")
print(count(decisions, decision))

# 2. Remove the excluded references. Include and Unsure stay -----------------
# Guidelines such as PRISMA and ARRIVE were published in several journals, each
# with its own PMID. Copies with the same title as an excluded one also leave.
titles <- read_csv("data/raw/02_references.csv", col_types = cols(.default = "c")) |>
  filter(!is.na(ref_id)) |>
  transmute(ref_key = paste0(source, ":", ref_id),
            simple_title = str_remove_all(str_to_lower(title), "[^[:alnum:]]")) |>
  filter(str_length(simple_title) >= 30) |>
  distinct()

excluded <- filter(decisions, decision == "Exclude")
copies   <- titles |>
  filter(simple_title %in% simple_title[ref_key %in% excluded$ref_key],
         !ref_key %in% excluded$ref_key)
kept     <- filter(references, !ref_key %in% c(excluded$ref_key, copies$ref_key))

# 3. Pair the reviews that cite the same reference ---------------------------
shared <- inner_join(kept, kept, by = "ref_key", suffix = c("_a", "_b"),
                     relationship = "many-to-many") |>
  filter(review_id_a < review_id_b) |>          # each pair appears once
  rename(review_a = review_id_a, review_b = review_id_b)

pairs <- shared |>
  count(review_a, review_b, name = "n_shared") |>
  arrange(desc(n_shared), review_a, review_b) |>
  mutate(pair_id = sprintf("P%05d", row_number()), .before = 1)

# Which references each pair has in common
pair_references <- shared |>
  inner_join(select(pairs, pair_id, review_a, review_b), by = c("review_a", "review_b")) |>
  select(pair_id, ref_key) |>
  arrange(pair_id, ref_key)

# 4. Save --------------------------------------------------------------------
write_csv(pairs,           "data/processed/02_pairs.csv")
write_csv(pair_references, "data/processed/02_pair_references.csv")

message(nrow(excluded), " references excluded, plus ", nrow(copies), " copies of them")
message(nrow(pairs), " pairs, ", n_distinct(c(pairs$review_a, pairs$review_b)),
        " reviews with at least one pair")
