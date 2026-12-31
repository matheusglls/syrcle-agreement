# App | Pairs of reviews: shared studies and their judgments
# (protocol, sections 4.5 and 5.2)
# Shows the two reviews of a pair side by side. For each study in common, the
# judgments of each review are recorded for the ten SYRCLE items.
# What is recorded for a review appears again in its other pairs.

library(shiny)      # app
library(bslib)      # appearance
library(dplyr)      # tables
library(purrr)      # repeat a step over a list
library(stringr)    # text
library(readr)      # read and save csv files

reviewer <- "MGL"   # initials saved with each decision
items <- c("Sequence generation", "Baseline characteristics", "Allocation concealment", "Random housing",
           "Blinding of caregivers", "Random outcome assessment", "Blinding of outcome assessors",
           "Incomplete outcome data", "Selective outcome reporting", "Other sources of bias")
short_items  <- c("Seq", "Base", "Alloc", "House", "Blind care", "Rand out", "Blind out", "Incompl", "Select", "Other")
item_columns <- paste0("item_", 1:10)
basic <- c("Not reported", "Low", "Unclear", "High")

pair_reasons   <- c("No study in common", "Shared author", "One is an update of the other",
                    "Reused risk-of-bias assessment", "More than 12 months apart")
review_reasons <- c("No meta-analysis", "No in vivo animal studies", "SYRCLE's tool not used",
                    "Only aggregated results", "Individual judgments not accessible", "Protocol", "Preprint")

# 1. Files -------------------------------------------------------------------
data_file <- function(file) file.path("../../data", file)
read_text <- function(file) read_csv(data_file(file), col_types = cols(.default = "c"))
now       <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%S")

# Files that keep the history: one new line per decision, the last one counts
add_line <- function(line, file) write_csv(line, data_file(file), append = file.exists(data_file(file)), na = "")
last_lines <- function(file, id, empty) {
  if (!file.exists(data_file(file))) return(empty)
  slice_tail(read_text(file), n = 1, by = all_of(id))
}
# Files with the present situation: saved again after each change
read_or <- function(file, empty) if (file.exists(data_file(file))) read_text(file) else empty
save_all <- function(table, file) {
  temporary <- paste0(data_file(file), ".tmp")
  write_csv(table, temporary, na = "")
  file.rename(temporary, data_file(file))
}
text_table <- function(columns) as_tibble(set_names(rep(list(character()), length(columns)), columns))

file_reviews   <- "manual/04_review_decisions.csv"
file_topics    <- "manual/04_topic_decisions.csv"
file_pairs     <- "manual/05_pair_decisions.csv"
file_judgments <- "manual/05_judgments.csv"
file_details   <- "manual/05_review_details.csv"
file_added     <- "manual/05_added_studies.csv"

empty_pairs     <- text_table(c("pair_id", "decision", "reason", "note", "reviewer", "decided_at"))
empty_judgments <- text_table(c("review_id", "study_key", "study_label", "assessment", "assessment_name", "status",
                                item_columns, "reviewer", "updated_at"))
empty_details   <- text_table(c("review_id", "level", "legend", "new_categories", "reviewer", "updated_at"))
empty_added     <- text_table(c("pair_id", "study_key", "label"))

# 2. Reviews, references and pairs -------------------------------------------
locations <- last_lines(file_reviews, "review_id", NULL)
reviews <- read_text("processed/02_unique_reviews.csv") |>
  mutate(title = title |> str_replace_all(c("&lt;" = "<", "&gt;" = ">")) |> str_remove_all("<[^>]+>"),
         link  = if_else(is.na(doi), paste0("https://europepmc.org/article/", source, "/", id), paste0("https://doi.org/", doi))) |>
  inner_join(select(locations, id = review_id, rob_location, rob_detail), by = "id")

references <- read_text("processed/04_shared_references.csv") |> mutate(may_be_primary = may_be_primary == "TRUE")
in_common  <- read_text("processed/02_pair_references.csv") |> inner_join(references, by = "ref_key")
authors    <- read_text("raw/03_authors.csv")

# The pairs of the same review come together, so that its article stays open
all_pairs <- read_text("processed/04_pairs.csv") |>
  mutate(n_primary = as.integer(n_primary), days_apart = as.integer(days_apart))
size      <- table(c(all_pairs$review_a, all_pairs$review_b))
all_pairs <- all_pairs |>
  mutate(size_a = as.integer(size[review_a]), size_b = as.integer(size[review_b]),
         main   = if_else(size_a >= size_b, review_a, review_b)) |>
  arrange(n_primary == 0, desc(pmax(size_a, size_b)), main, desc(n_primary), pair_id)

study_link <- function(key) case_when(
  str_starts(key, "MED:") ~ paste0("https://pubmed.ncbi.nlm.nih.gov/", str_remove(key, "MED:")),
  str_starts(key, "DOI:") ~ paste0("https://doi.org/", str_remove(key, "DOI:")),
  TRUE ~ NA)

# 3. Appearance --------------------------------------------------------------
css <- "
.study { border-top: 1px solid #d9dcdc; padding: .8rem 0; }
.line { display: grid; grid-template-columns: 8.5rem repeat(10, minmax(0, 1fr)) 20rem; gap: 4px; align-items: center; margin-top: 4px; }
.line .name { font-size: .85rem; overflow: hidden; text-overflow: ellipsis; }
.head { font-size: .75rem; text-align: center; color: #5c6262; line-height: 1.1; }
.cell { height: 34px; border: 1px solid #c9cdcd; border-radius: 6px; background: #fff; font-size: .85rem; padding: 0; overflow: hidden; }
.cell[data-value='Low'] { background: #cfe3f1; color: #123c5a; }
.cell[data-value='Unclear'] { background: #e4e4e4; color: #2b2b2b; }
.cell[data-value='High'] { background: #f8d3b0; color: #5f2c00; }
.cell.new { background: #e3d8f0; color: #3b2160; }
.line[data-status='Not assessed'] .cell { opacity: .3; }
.act { font-size: .75rem; padding: 2px 6px; border: 1px solid #c9cdcd; border-radius: 6px; background: #fff; }
.act.on { background: #2b2b2b; color: #fff; }
#pair .card-body { gap: .4rem; }
#studies .card-body { gap: 0; }
mark { background: #ffe9a8; padding: 0 2px; }
"
# A click on an item changes it: not reported, low, unclear, high, new categories
js <- "
function show(cell) {
  var v = cell.dataset.value, basic = {'Not reported': '\\u2013', 'Low': 'L', 'Unclear': 'U', 'High': 'H'};
  cell.textContent = basic[v] || v.slice(0, 4);
  cell.classList.toggle('new', !basic[v]);
}
document.addEventListener('click', function(e) {
  var line = e.target.closest('.line');
  if (!line) return;
  var info = {review: line.dataset.review, key: line.dataset.key, assessment: line.dataset.assessment, n: Math.random()};
  if (e.target.classList.contains('cell')) {
    var options = JSON.parse(line.dataset.options);
    var next = options[(options.indexOf(e.target.dataset.value) + 1) % options.length];
    e.target.dataset.value = next;
    e.target.title = e.target.dataset.item + ': ' + next;
    show(e.target);
    line.dataset.status = 'Assessed';
    line.querySelectorAll('.act').forEach(function(b) { b.classList.remove('on'); });
    info.item = e.target.dataset.n; info.value = next;
    Shiny.setInputValue('cell', info, {priority: 'event'});
  } else if (e.target.classList.contains('act')) {
    info.action = e.target.dataset.action;
    Shiny.setInputValue('action', info, {priority: 'event'});
  }
});
document.addEventListener('change', function(e) {
  if (!e.target.classList.contains('part')) return;
  var line = e.target.closest('.line');
  Shiny.setInputValue('part', {review: line.dataset.review, key: line.dataset.key, assessment: line.dataset.assessment,
                               value: e.target.value, n: Math.random()}, {priority: 'event'});
});
"
ui <- page_fluid(
  title = "Pairs of reviews",
  theme = bs_theme(primary = "#8c1515", base_font = font_collection("Source Sans 3", "Helvetica Neue", "Arial", "sans-serif")),
  tags$style(HTML(css)), tags$script(HTML(js)),
  div(style = "max-width: 1300px; margin: 1.2rem auto;",
    uiOutput("progress"),
    div(class = "d-flex gap-3 align-items-end",
      selectInput("show", "Show", c("To check", "Include", "Unsure", "Exclude", "All")),
      textInput("search", "Search title, PMID or pair"),
      div(class = "mb-3", actionButton("back", "Back", class = "btn-link"), actionButton("skip", "Next", class = "btn-link"))),
    uiOutput("pair"),
    uiOutput("studies"),
    card(card_body(
      h5("Add a study in common that is not in the list"),
      div(class = "d-flex gap-3 align-items-end",
        textInput("new_label", "Author and year", placeholder = "Wang 2019"),
        textInput("new_id", "PMID or DOI"),
        div(class = "mb-3", actionButton("add", "Add study"))),
      p(class = "text-muted mb-0", "The PMID or DOI is needed to recognize the same study in other pairs. Use the PMID when there is one."))),
    card(card_body(
      h5("Decision for the pair"),
      textInput("note", "Note (optional, public on GitHub)", width = "100%"),
      div(class = "d-flex flex-wrap gap-2",
        actionButton("include", "Include: there is a study in common", class = "btn-success"),
        actionButton("unsure", "Unsure", class = "btn-secondary")),
      h6(class = "mt-3", "Exclude because"),
      div(class = "d-flex flex-wrap gap-2",
        lapply(seq_along(pair_reasons), \(i) actionButton(paste0("reason", i), pair_reasons[i], class = "btn-outline-primary btn-sm"))),
      h6(class = "mt-3", "One of the reviews should not be here"),
      div(class = "d-flex gap-3 align-items-end",
        selectInput("wrong_review", "Review", c("A", "B"), width = "90px"),
        selectInput("wrong_reason", "Reason", review_reasons, width = "300px"),
        div(class = "mb-3", actionButton("wrong", "Exclude this review and all its pairs", class = "btn-outline-primary"))))))
)

# 4. Behavior ----------------------------------------------------------------
server <- function(input, output, session) {
  decisions <- reactiveVal(last_lines(file_pairs, "pair_id", empty_pairs))
  excluded  <- reactiveVal(locations$review_id[locations$decision == "Exclude"])
  topics    <- last_lines(file_topics, "pair_id", tibble(pair_id = character(), decision = character()))
  position  <- reactiveVal(1)

  # The judgments are kept here. "redraw" draws the studies again and "changed"
  # only updates the count, so that a click on an item is immediate.
  store   <- new.env()
  store$judgments <- read_or(file_judgments, empty_judgments)
  store$details   <- read_or(file_details, empty_details)
  store$added     <- read_or(file_added, empty_added)
  redraw  <- reactiveVal(0)
  changed <- reactiveVal(0)
  again   <- function(x) x(isolate(x()) + 1)

  # Pairs to work on: with a possible study in common, or "Possible" in the check
  # by title. The pairs of an excluded review leave.
  queue <- reactive({
    all_pairs |>
      filter(n_primary > 0 | pair_id %in% topics$pair_id[topics$decision == "Possible"],
             !review_a %in% excluded(), !review_b %in% excluded()) |>
      left_join(select(decisions(), pair_id, decision, reason, note), by = "pair_id") |>
      mutate(decision = coalesce(decision, "To check"))
  })
  shown <- reactive({
    x <- queue()
    if (input$show != "All") x <- filter(x, decision == input$show)
    if (input$search != "") {
      found <- reviews$id[str_detect(paste(reviews$title, reviews$id), fixed(input$search, ignore_case = TRUE))]
      x <- filter(x, review_a %in% found | review_b %in% found | pair_id == str_to_upper(input$search))
    }
    x
  })
  current <- reactive({
    req(nrow(shown()) > 0)
    shown()[min(position(), nrow(shown())), ]
  })
  pair_id <- reactive(if (nrow(shown()) > 0) current()$pair_id else "")
  sides   <- reactive(c(A = current()$review_a, B = current()$review_b))

  move <- function(step) position(max(1, min(position() + step, nrow(shown()))))
  observeEvent(list(input$show, input$search), position(1))
  observeEvent(input$back, move(-1))
  observeEvent(input$skip, move(1))
  observeEvent(pair_id(), {
    updateTextInput(session, "note", value = if (pair_id() == "") "" else coalesce(current()$note, ""))
    updateTextInput(session, "new_label", value = "")
    updateTextInput(session, "new_id", value = "")
  })

  # Judgments ----
  line_of <- function(review, key, number) {
    which(store$judgments$review_id == review & store$judgments$study_key == key & store$judgments$assessment == number)
  }
  # Changes one line of the table of judgments, or creates it
  change <- function(review, key, number, values) {
    i <- line_of(review, key, number)
    if (length(i) == 0) {
      new <- c(list(review_id = review, study_key = key, study_label = studies()$label[match(key, studies()$study_key)],
                    assessment = number, assessment_name = NA_character_, status = "Assessed"),
               set_names(as.list(rep("Not reported", 10)), item_columns))
      store$judgments <- bind_rows(store$judgments, as_tibble(new))
      i <- nrow(store$judgments)
    }
    values <- c(values, reviewer = reviewer, updated_at = now())
    for (column in names(values)) store$judgments[[column]][i] <- values[[column]]
    save_all(store$judgments, file_judgments)
    again(changed)
  }
  observeEvent(input$cell, {
    x <- input$cell
    req(x$review %in% sides())
    change(x$review, x$key, x$assessment, set_names(list(x$value, "Assessed"), c(paste0("item_", x$item), "status")))
  })
  observeEvent(input$part, {                 # name of the experiment or outcome
    x <- input$part
    req(x$review %in% sides())
    change(x$review, x$key, x$assessment, list(assessment_name = str_squish(x$value)))
  })
  observeEvent(input$action, {
    x <- input$action
    req(x$review %in% sides())
    if (x$action %in% c("Not assessed", "Not sure")) change(x$review, x$key, x$assessment, list(status = x$action))
    if (x$action == "All unclear") change(x$review, x$key, x$assessment, c(set_names(as.list(rep("Unclear", 10)), item_columns), status = "Assessed"))
    if (x$action == "Clear") {
      store$judgments <- store$judgments[-line_of(x$review, x$key, x$assessment), ]
      save_all(store$judgments, file_judgments)
      again(changed)
    }
    if (x$action == "Another") {
      numbers <- as.integer(store$judgments$assessment[store$judgments$review_id == x$review & store$judgments$study_key == x$key])
      if (length(numbers) == 0) showNotification("Fill in the first assessment before adding another.", type = "warning")
      else change(x$review, x$key, as.character(max(numbers) + 1), list(status = "Assessed"))
    }
    again(redraw)
  })

  # Studies of the pair: shared references, studies added by hand, and studies
  # already recorded for both reviews in other pairs
  studies <- reactive({
    redraw(); id <- pair_id(); req(id != "")
    recorded <- filter(store$judgments, review_id %in% sides(), status != "Not assessed") |>
      distinct(review_id, study_key, label = study_label) |>
      filter(n_distinct(review_id) == 2, .by = study_key) |>
      distinct(study_key, .keep_all = TRUE)
    bind_rows(
      filter(in_common, pair_id == id, may_be_primary) |> select(study_key = ref_key, label, title),
      filter(store$added, pair_id == id) |> select(study_key, label),
      select(recorded, study_key, label)
    ) |>
      distinct(study_key, .keep_all = TRUE)
  })
  status_of <- function(review, key) {
    x <- store$judgments$status[store$judgments$review_id == review & store$judgments$study_key == key]
    if (length(x) == 0) "" else if ("Assessed" %in% x) "Assessed" else x[1]
  }
  situation <- reactive({
    changed()
    x <- studies()
    a <- map_chr(x$study_key, \(k) status_of(sides()[["A"]], k))
    b <- map_chr(x$study_key, \(k) status_of(sides()[["B"]], k))
    list(both = sum(a == "Assessed" & b == "Assessed"),
         doubt = sum(a == "Not sure" | b == "Not sure"),
         open = sum((a == "" | b == "") & !a %in% c("Not assessed", "Not sure") & !b %in% c("Not assessed", "Not sure")))
  })

  add_study <- function(key, label) {
    if (!key %in% studies()$study_key) {
      store$added <- bind_rows(store$added, tibble(pair_id = pair_id(), study_key = key, label = label))
      save_all(store$added, file_added)
    }
    again(redraw)
  }
  observeEvent(input$add, {
    label <- str_squish(input$new_label); id <- str_squish(input$new_id)
    if (label == "") return(showNotification("Write the author and the year.", type = "warning"))
    id  <- str_remove(id, regex("^(https?://)?((dx\\.)?doi\\.org/|pubmed\\.ncbi\\.nlm\\.nih\\.gov/)|^pmid:? *|^doi:? *", ignore_case = TRUE)) |> str_remove("/$")
    key <- if (str_detect(id, "^[0-9]+$")) paste0("MED:", id)
           else if (str_detect(id, "^10\\.")) paste0("DOI:", str_to_lower(id))
           else if (id == "") paste0("NAME:", label, " (", pair_id(), ")")
           else return(showNotification("This does not look like a PMID or a DOI.", type = "warning"))
    add_study(key, label)
    updateTextInput(session, "new_label", value = ""); updateTextInput(session, "new_id", value = "")
  })
  observeEvent(input$use_reference, {
    add_study(input$use_reference, references$label[match(input$use_reference, references$ref_key)])
  })

  # Details of each review ----
  detail <- function(review, column) {
    x <- store$details[[column]][store$details$review_id == review]
    if (length(x) == 0 || is.na(x)) "" else x
  }
  set_detail <- function(review, column, value) {
    if (detail(review, column) == value) return()
    if (!review %in% store$details$review_id) store$details <- bind_rows(store$details, tibble(review_id = review))
    i <- match(review, store$details$review_id)
    store$details[[column]][i] <- value
    store$details$reviewer[i] <- reviewer; store$details$updated_at[i] <- now()
    save_all(store$details, file_details)
  }
  categories <- function(review) c(basic, str_split_1(detail(review, "new_categories"), "; ")) |> setdiff("")
  observeEvent(input$detail, {
    x <- input$detail
    req(x$review %in% sides())
    if (x$column == "new_categories") {      # written as a list: "Moderate; Some concerns"
      names <- str_squish(str_split_1(x$value, ";")) |> setdiff(c("", basic))
      set_detail(x$review, "new_categories", paste(names, collapse = "; "))
      again(redraw)
    } else set_detail(x$review, x$column, x$value)
  })

  # Decisions ----
  save <- function(decision, reason = "") {
    id <- current()$pair_id
    add_line(tibble(pair_id = id, decision, reason, note = input$note, reviewer, decided_at = now()), file_pairs)
    decisions(last_lines(file_pairs, "pair_id", empty_pairs))
    if (id %in% shown()$pair_id) move(1)     # the pair stayed in this group
  }
  observeEvent(input$include, {
    x <- situation()
    if (x$both == 0) showNotification("No study has judgments in both reviews yet.", type = "warning")
    else if (x$open > 0) showNotification(paste0("Studies that still need an answer in A or B: ", x$open, "."), type = "warning")
    else save("Include")
  })
  observeEvent(input$unsure, save("Unsure"))
  lapply(seq_along(pair_reasons), \(i) observeEvent(input[[paste0("reason", i)]], {
    if (i == 1 && situation()$both > 0) showNotification("There is a study with judgments in both reviews.", type = "warning")
    else save("Exclude", pair_reasons[i])
  }))
  observeEvent(input$wrong, showModal(modalDialog(
    title = paste("Exclude review", input$wrong_review, "and all its pairs?"),
    reviews$title[match(sides()[[input$wrong_review]], reviews$id)], p(strong(input$wrong_reason)),
    footer = tagList(modalButton("Cancel"), actionButton("confirm", "Exclude", class = "btn-primary")))))
  observeEvent(input$confirm, {
    removeModal()
    review <- sides()[[input$wrong_review]]
    add_line(tibble(review_id = review, decision = "Exclude", reason = input$wrong_reason, rob_location = "", rob_detail = "",
                    note = "Changed during the check of the pairs", reviewer, decided_at = now()), file_reviews)
    excluded(c(excluded(), review))
  })

  # What appears on the screen ----
  output$progress <- renderUI({
    n <- \(x) sum(queue()$decision == x)
    waiting <- sum(all_pairs$n_primary == 0 & !all_pairs$pair_id %in% topics$pair_id[topics$decision != "To check"] &
                     !all_pairs$review_a %in% excluded() & !all_pairs$review_b %in% excluded())
    tagList(p(class = "mb-1", strong(n("To check")), " pairs left. ", n("Include"), " included, ", n("Exclude"), " excluded, ",
              n("Unsure"), " unsure.", if (waiting > 0) paste0(" ", waiting, " pairs still wait for the check by title.")),
            div(class = "progress mb-3", style = "height: 8px;",
                div(class = "progress-bar", style = paste0("width:", 100 * (1 - n("To check") / max(1, nrow(queue()))), "%"))))
  })

  # Names of the authors, with the ones to check highlighted
  author_line <- function(review, names) {
    x <- filter(authors, review_id == review)
    full  <- str_squish(paste(coalesce(x$first_name, x$initials, ""), x$last_name))
    check <- paste(x$last_name, str_sub(coalesce(x$first_name, x$initials, ""), 1, 1))
    simple <- \(y) str_to_lower(stringi::stri_trans_general(y, "Latin-ASCII"))
    hit <- simple(check) %in% simple(names)
    tagList(
      p(class = "mb-1", style = "font-size: .9rem;", HTML(paste(if_else(hit, paste0("<mark>", htmltools::htmlEscape(full), "</mark>"), htmltools::htmlEscape(full)), collapse = ", "))),
      map(which(hit), \(i) p(class = "mb-1", style = "font-size: .8rem;", tags$mark(full[i]), " ", str_trunc(coalesce(x$affiliation[i], "no institution"), 220))))
  }
  review_card <- function(side) {
    x <- filter(reviews, id == sides()[[side]])
    names <- str_split_1(coalesce(current()$names_to_check, ""), "; ")
    send  <- \(column) sprintf("Shiny.setInputValue('detail', {review: '%s', column: '%s', value: this.value, n: Math.random()}, {priority: 'event'})", x$id, column)
    level <- detail(x$id, "level")
    card(card_body(
      h5(paste0(side, ". ", x$title)),
      p(class = "mb-0", em(x$journal), " ", strong(x$first_date), " PMID ", x$id),
      p(class = "mb-0", strong("Judgments: "), str_squish(paste0(coalesce(x$rob_location, ""), ". ", coalesce(x$rob_detail, "")))),
      div(a("Open the article", href = x$link, target = "_blank", class = "btn btn-primary btn-sm"),
          if (!is.na(x$pmcid)) a("Free version (PMC)", target = "_blank", class = "btn btn-outline-primary btn-sm",
                                 href = paste0("https://pmc.ncbi.nlm.nih.gov/articles/", x$pmcid, "/"))),
      author_line(x$id, names),
      div(class = "d-flex flex-wrap gap-2", style = "font-size: .85rem;",
        tags$label("Judged by ", tags$select(onchange = send("level"),
          map(c("", "Study", "Experiment", "Outcome", "Not clear"), \(o) tags$option(value = o, selected = if (o == level) NA, o)))),
        tags$label("Legend ", tags$input(type = "text", value = detail(x$id, "legend"), placeholder = "Yes = Low, No = High", onchange = send("legend"), size = 22)),
        tags$label("New categories ", tags$input(type = "text", value = detail(x$id, "new_categories"), placeholder = "Moderate", onchange = send("new_categories"), size = 11)))
    ))
  }
  output$pair <- renderUI({
    if (nrow(shown()) == 0) return(card(card_body("No pairs in this group.")))
    pair_id(); decisions()        # drawn again only when one of these changes
    x <- isolate(current())
    isolate(tagList(
      layout_columns(review_card("A"), review_card("B")),
      p(strong(x$pair_id), " ", round(x$days_apart / 30.4, 1), " months apart. ",
        if (x$days_apart > 335) tags$mark("Close to 12 months: check the dates in the articles. "),
        if (!is.na(x$names_to_check)) tags$mark("Same last name and initial: check if it is the same person. "),
        if (x$decision != "To check") strong("Decision: ", x$decision, " ", coalesce(x$reason, "")))
    ))
  })

  study_line <- function(side, key, number, row, several = FALSE) {
    review <- sides()[[side]]
    value  <- \(column, default) if (is.null(row) || is.na(row[[column]])) default else row[[column]]
    status <- value("status", "")
    act <- \(action, text) tags$button(class = paste("act", if (status == action) "on"), `data-action` = action, text)
    div(class = "line", `data-review` = review, `data-key` = key, `data-assessment` = number, `data-status` = status,
        `data-options` = jsonlite::toJSON(categories(review)),
        div(class = "name", strong(side), if (several) tags$input(type = "text", class = "part", value = value("assessment_name", ""),
                                                                placeholder = "experiment or outcome", style = "width: 7.5rem;")),
        map(1:10, \(i) {
          v <- value(item_columns[i], "Not reported")
          text <- c("Not reported" = "\u2013", Low = "L", Unclear = "U", High = "H")[v]
          tags$button(class = paste("cell", if (is.na(text)) "new"), `data-value` = v, `data-n` = i, `data-item` = items[i],
                      title = paste0(items[i], ": ", v), if (is.na(text)) str_sub(v, 1, 4) else unname(text))
        }),
        div(act("All unclear", "All unclear"), act("Not assessed", "Did not assess"), act("Not sure", "Not sure"),
            act("Another", "+"), if (!is.null(row)) act("Clear", "Clear")))
  }
  output$studies <- renderUI({
    redraw(); id <- pair_id(); req(id != "")
    list_of <- studies()
    other <- filter(in_common, pair_id == id, !may_be_primary, !ref_key %in% list_of$study_key)
    isolate(card(card_body(
      uiOutput("count"),
      div(class = "line", div(), map2(short_items, items, \(s, i) div(class = "head", title = i, s)), div()),
      if (nrow(list_of) == 0) p("No study in the list. Compare the two articles and add the studies in common below."),
      pmap(list_of, \(study_key, label, title = NA, ...) div(class = "study",
        strong(label), " ", coalesce(title, ""), " ",
        if (!is.na(study_link(study_key))) a("Open", href = study_link(study_key), target = "_blank"),
        map(c("A", "B"), \(side) {
          rows <- filter(store$judgments, review_id == sides()[[side]], .data$study_key == .env$study_key)
          if (nrow(rows) == 0) study_line(side, study_key, "1", NULL)
          else map(seq_len(nrow(rows)), \(i) study_line(side, study_key, rows$assessment[i], as.list(rows[i, ]), nrow(rows) > 1))
        }))),
      if (nrow(other) > 0) tags$details(tags$summary(nrow(other), " other references in common (reviews, guidelines, human studies)"),
        map(seq_len(nrow(other)), \(i) p(class = "mb-1", style = "font-size: .85rem;", coalesce(other$title[i], other$label[i]), " ",
          tags$button(class = "act", onclick = sprintf("Shiny.setInputValue('use_reference', %s, {priority: 'event'})",
                                                      jsonlite::toJSON(other$ref_key[i], auto_unbox = TRUE)), "It is a study: add it"))))
    )))
  })
  output$count <- renderUI({
    x <- situation()
    p(class = "mb-0", "Studies with judgments in both reviews: ", strong(x$both), "| Still need an answer: ", strong(x$open),
      if (x$doubt > 0) paste("| Not sure:", x$doubt))
  })
}

shinyApp(ui, server)
