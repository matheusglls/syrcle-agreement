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
