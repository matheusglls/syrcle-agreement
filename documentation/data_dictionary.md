# Data dictionary

Meaning of every column in the shared data files. Updated whenever a file is added.

| File | Column | Meaning |
|---|---|---|
| `data/raw/01_reviews.csv` | `id` | Record identifier in Europe PMC |
| `data/raw/01_reviews.csv` | `source` | Europe PMC source: MED (PubMed), PMC (PubMed Central) or AGR (Agricola) |
| `data/raw/01_reviews.csv` | `pmid` | PubMed identifier |
| `data/raw/01_reviews.csv` | `pmcid` | PubMed Central identifier |
| `data/raw/01_reviews.csv` | `doi` | Digital Object Identifier |
| `data/raw/01_reviews.csv` | `title` | Title of the article |
| `data/raw/01_reviews.csv` | `authors` | Authors, as listed by Europe PMC |
| `data/raw/01_reviews.csv` | `journal` | Journal |
| `data/raw/01_reviews.csv` | `first_date` | Date of first publication, as listed by Europe PMC |
| `data/raw/01_reviews.csv` | `open_access` | Open access in Europe PMC: Y (yes) or N (no) |
| `data/raw/01_reviews.csv` | `mention` | TRUE if found by the search for "SYRCLE" |
| `data/raw/01_reviews.csv` | `full_name` | TRUE if found by the search for the full name of SYRCLE |
| `data/raw/01_reviews.csv` | `citation` | TRUE if found by the search for articles citing Hooijmans et al. (2014) |
| `data/raw/01_search_log.csv` | `strategy` | Name of the search strategy |
| `data/raw/01_search_log.csv` | `query` | Exact text sent to Europe PMC |
| `data/raw/01_search_log.csv` | `records` | Number of records found |
| `data/raw/01_search_log.csv` | `run_at` | Date and time of the search |
| `data/processed/02_unique_reviews.csv` | all | Same columns as `data/raw/01_reviews.csv`, without the duplicates |
| `data/processed/02_duplicates.csv` | `id` | Identifier of the record that was removed |
| `data/processed/02_duplicates.csv` | `kept_id` | Identifier of the record of the same article that was kept |
| `data/processed/02_duplicates.csv` | `source` | Europe PMC source of the removed record |
| `data/processed/02_duplicates.csv` | `title` | Title of the article |
| `data/raw/02_references.csv` | `review_id` | Identifier of the review |
| `data/raw/02_references.csv` | `source` | Europe PMC source of the reference |
| `data/raw/02_references.csv` | `ref_id` | Identifier of the reference in that source (for MED, the PMID) |
| `data/raw/02_references.csv` | `doi` | DOI of the reference, when given |
| `data/raw/02_references.csv` | `title` | Title of the reference |
| `data/raw/02_references.csv` | `authors` | Authors of the reference |
| `data/raw/02_references.csv` | `journal` | Abbreviated journal name |
| `data/raw/02_references.csv` | `year` | Year of publication |
| `data/raw/02_reference_counts.csv` | `review_id` | Identifier of the review |
| `data/raw/02_reference_counts.csv` | `reported` | Number of references that Europe PMC says it has |
| `data/raw/02_reference_counts.csv` | `downloaded` | Number of references downloaded |
| `data/processed/02_matched_references.csv` | `review_id` | Identifier of the review |
| `data/processed/02_matched_references.csv` | `ref_key` | Identifier given to the reference. The same reference has the same value in all reviews |
| `data/processed/02_frequent_references.csv` | `ref_key` | Identifier given to the reference |
| `data/processed/02_frequent_references.csv` | `n_reviews` | Number of reviews that cite it (10 or more) |
| `data/processed/02_frequent_references.csv` | `title` | Title |
| `data/processed/02_frequent_references.csv` | `authors` | Authors |
| `data/processed/02_frequent_references.csv` | `journal` | Abbreviated journal name |
| `data/processed/02_frequent_references.csv` | `year` | Year of publication |
| `data/manual/02_reference_decisions.csv` | `ref_key` | Identifier given to the reference |
| `data/manual/02_reference_decisions.csv` | `decision` | Include (may be a primary animal study), Exclude or Unsure. If a reference appears twice, the last decision counts |
| `data/manual/02_reference_decisions.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/02_reference_decisions.csv` | `decided_at` | Date and time of the decision |
| `data/processed/02_pairs.csv` | `pair_id` | Identifier of the pair |
| `data/processed/02_pairs.csv` | `review_a` | Identifier of the first review |
| `data/processed/02_pairs.csv` | `review_b` | Identifier of the second review |
| `data/processed/02_pairs.csv` | `n_shared` | Number of references that both reviews cite, without the excluded ones |
| `data/processed/02_pair_references.csv` | `pair_id` | Identifier of the pair |
| `data/processed/02_pair_references.csv` | `ref_key` | Identifier of a reference that both reviews cite |
| `data/raw/03_authors.csv` | `review_id` | Identifier of the review |
| `data/raw/03_authors.csv` | `position` | Position in the list of authors |
| `data/raw/03_authors.csv` | `first_name` | First name, as listed by Europe PMC |
| `data/raw/03_authors.csv` | `last_name` | Last name |
| `data/raw/03_authors.csv` | `initials` | Initials |
| `data/raw/03_authors.csv` | `orcid` | ORCID identifier, when given |
| `data/raw/03_authors.csv` | `affiliation` | Institutions, as listed by Europe PMC |
| `data/processed/03_pairs.csv` | `pair_id` | Identifier of the pair |
| `data/processed/03_pairs.csv` | `review_a` | Identifier of the first review |
| `data/processed/03_pairs.csv` | `review_b` | Identifier of the second review |
| `data/processed/03_pairs.csv` | `n_shared` | Number of references that both reviews cite |
| `data/processed/03_pairs.csv` | `date_a` | Date of first publication of the first review |
| `data/processed/03_pairs.csv` | `date_b` | Date of first publication of the second review |
| `data/processed/03_pairs.csv` | `days_apart` | Days between the two dates |
| `data/processed/03_pairs.csv` | `shared_author` | Authors in common: same ORCID, or same full name and same institution |
| `data/processed/03_pairs.csv` | `possible_author` | Authors to check by hand: only the full name is the same, or only the initials, last name and institution |
| `data/processed/03_pairs.csv` | `within_12_months` | TRUE if published up to 12 calendar months apart |
| `data/processed/03_pairs.csv` | `within_6_months` | TRUE if published up to 6 calendar months apart (sensitivity analysis) |
| `data/processed/03_pairs.csv` | `status` | Candidate, Shared author, or More than 12 months apart |
| `data/manual/04_review_decisions.csv` | `review_id` | Identifier of the review |
| `data/manual/04_review_decisions.csv` | `decision` | Include, Exclude or Unsure. If a review appears twice, the last decision counts |
| `data/manual/04_review_decisions.csv` | `reason` | Reason for exclusion |
| `data/manual/04_review_decisions.csv` | `rob_location` | Where the judgments for each study are: Table, Figure, Supplement or Repository |
| `data/manual/04_review_decisions.csv` | `rob_detail` | Which table, figure or file |
| `data/manual/04_review_decisions.csv` | `note` | Comments of the reviewer |
| `data/manual/04_review_decisions.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/04_review_decisions.csv` | `decided_at` | Date and time of the decision |
| `data/processed/04_shared_references.csv` | `ref_key` | Identifier of a reference that both reviews of a pair cite |
| `data/processed/04_shared_references.csv` | `label` | First author and year |
| `data/processed/04_shared_references.csv` | `title` | Title |
| `data/processed/04_shared_references.csv` | `year` | Year of publication |
| `data/processed/04_shared_references.csv` | `pub_types` | Types of publication in PubMed |
| `data/processed/04_shared_references.csv` | `may_be_primary` | TRUE if it may be a primary animal study: not a review or guideline, and not a study only in humans |
| `data/processed/04_pairs.csv` | `pair_id` | Identifier of the pair. Only pairs with both reviews included |
| `data/processed/04_pairs.csv` | `review_a` | Identifier of the first review |
| `data/processed/04_pairs.csv` | `review_b` | Identifier of the second review |
| `data/processed/04_pairs.csv` | `n_shared` | Number of references that both reviews cite |
| `data/processed/04_pairs.csv` | `date_a` | Date of first publication of the first review |
| `data/processed/04_pairs.csv` | `date_b` | Date of first publication of the second review |
| `data/processed/04_pairs.csv` | `days_apart` | Days between the two dates |
| `data/processed/04_pairs.csv` | `names_to_check` | Authors with the same last name and first initial in both reviews |
| `data/processed/04_pairs.csv` | `n_primary` | Number of references in common that may be primary animal studies |
| `data/manual/04_topic_decisions.csv` | `pair_id` | Identifier of the pair |
| `data/manual/04_topic_decisions.csv` | `decision` | Possible (the reviews could include the same study), No study in common, or To check (decision undone). If a pair appears twice, the last decision counts |
| `data/manual/04_topic_decisions.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/04_topic_decisions.csv` | `decided_at` | Date and time of the decision |
| `data/manual/05_pair_decisions.csv` | `pair_id` | Identifier of the pair |
| `data/manual/05_pair_decisions.csv` | `decision` | Include, Exclude or Unsure. If a pair appears twice, the last decision counts |
| `data/manual/05_pair_decisions.csv` | `reason` | Reason for exclusion |
| `data/manual/05_pair_decisions.csv` | `note` | Comments of the reviewer |
| `data/manual/05_pair_decisions.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/05_pair_decisions.csv` | `decided_at` | Date and time of the decision |
| `data/manual/05_judgments.csv` | `review_id` | Identifier of the review |
| `data/manual/05_judgments.csv` | `study_key` | Identifier of the primary study: PMID (MED:) or DOI (DOI:) when there is one |
| `data/manual/05_judgments.csv` | `study_label` | First author and year |
| `data/manual/05_judgments.csv` | `assessment` | Number of the assessment, when a review judged the same study more than once |
| `data/manual/05_judgments.csv` | `assessment_name` | Experiment or outcome of the assessment |
| `data/manual/05_judgments.csv` | `status` | Assessed, Not assessed (the review did not judge this study) or Not sure (it may not be the same study). The items only count when the status is Assessed |
| `data/manual/05_judgments.csv` | `item_1` | Sequence generation: Low, Unclear, High, Not reported, or a new category of the review. The same values are used in the next items |
| `data/manual/05_judgments.csv` | `item_2` | Baseline characteristics |
| `data/manual/05_judgments.csv` | `item_3` | Allocation concealment |
| `data/manual/05_judgments.csv` | `item_4` | Random housing |
| `data/manual/05_judgments.csv` | `item_5` | Blinding of caregivers |
| `data/manual/05_judgments.csv` | `item_6` | Random outcome assessment |
| `data/manual/05_judgments.csv` | `item_7` | Blinding of outcome assessors |
| `data/manual/05_judgments.csv` | `item_8` | Incomplete outcome data |
| `data/manual/05_judgments.csv` | `item_9` | Selective outcome reporting |
| `data/manual/05_judgments.csv` | `item_10` | Other sources of bias |
| `data/manual/05_judgments.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/05_judgments.csv` | `updated_at` | Date and time of the last change |
| `data/manual/05_review_details.csv` | `review_id` | Identifier of the review |
| `data/manual/05_review_details.csv` | `level` | What was judged: Study, Experiment, Outcome or Not clear |
| `data/manual/05_review_details.csv` | `legend` | Original legend of the judgments, such as Yes = Low |
| `data/manual/05_review_details.csv` | `new_categories` | Categories used by the review that are not low, unclear or high |
| `data/manual/05_review_details.csv` | `reviewer` | Initials of the reviewer |
| `data/manual/05_review_details.csv` | `updated_at` | Date and time of the last change |
| `data/manual/05_added_studies.csv` | `pair_id` | Identifier of the pair |
| `data/manual/05_added_studies.csv` | `study_key` | Identifier of a study in common that was added by hand |
| `data/manual/05_added_studies.csv` | `label` | First author and year |
