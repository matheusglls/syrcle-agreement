# App | Screening of the reviews, one at a time (protocol, sections 4.4 and 4.5)
# Main question: does the review report SYRCLE judgments for each study?
# Each decision is saved at once in data/manual/04_review_decisions.csv.

library(shiny)      # app
library(bslib)      # appearance
library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

reviewer  <- "MGL"  # initials saved with each decision
save_file <- "../../data/manual/04_review_decisions.csv"

reasons <- c("No meta-analysis",
             "No in vivo animal studies",
             "SYRCLE's tool not used",
             "Only aggregated results",
             "Individual judgments not accessible",
             "Protocol",
             "Preprint")

# 1. Reviews, in the order they will be shown --------------------------------
read_text <- function(file) read_csv(file.path("../../data", file), col_types = cols(.default = "c"))

pairs <- read_text("processed/03_pairs.csv") |>
  filter(status == "Candidate") |>
  mutate(n_shared = as.integer(n_shared)) |>
  arrange(desc(n_shared), pair_id)

# Each review with each of its partners
partners <- bind_rows(transmute(pairs, id = review_a, partner = review_b, n_shared),
                      transmute(pairs, id = review_b, partner = review_a, n_shared))

# Reviews of the pairs with more references in common come first
reviews <- tibble(id = unique(c(rbind(pairs$review_a, pairs$review_b)))) |>
  left_join(read_text("processed/02_unique_reviews.csv"), by = "id") |>
  left_join(read_text("private/01_abstracts.csv"), by = "id") |>
  left_join(summarise(partners, n_partners = n(), max_shared = max(n_shared), .by = id), by = "id") |>
  mutate(
    title    = title |> str_replace_all(c("&lt;" = "<", "&gt;" = ">")) |> str_remove_all("<[^>]+>"),
    abstract = str_remove_all(coalesce(abstract, "No abstract available."), "</?(?!(h4|b|i|sub|sup)>)[A-Za-z][^>]*>"),
    link     = if_else(is.na(doi), paste0("https://europepmc.org/article/", source, "/", id),
                       paste0("https://doi.org/", doi))
  )

# 2. Decisions already saved. If there are two for a review, the last one counts
empty <- tibble(id = character(), decision = character(), reason = character(),
                rob_location = character(), rob_detail = character(), note = character())
read_decisions <- function() {
  if (!file.exists(save_file)) return(empty)
  read_csv(save_file, col_types = cols(.default = "c")) |>
    rename(id = review_id) |>
    slice_tail(n = 1, by = id) |>
    select(all_of(names(empty)))
}

# 3. Appearance --------------------------------------------------------------
ui <- page_fluid(
  title = "Screening of the reviews",
  theme = bs_theme(primary = "#8c1515", base_font = font_collection("Source Sans 3", "Helvetica Neue", "Arial", "sans-serif")),
  div(style = "max-width: 1250px; margin: 1.5rem auto;",
    uiOutput("progress"),
    layout_columns(
      col_widths = c(7, 5),
      div(
        div(class = "d-flex gap-3 align-items-end",
          selectInput("show", "Show", c("To check", "Include", "Exclude", "Unsure", "No pair left", "All")),
          textInput("search", "Search title or PMID"),
          div(class = "mb-3 ms-auto", actionButton("back", "Back", class = "btn-link"),
              actionButton("skip", "Next", class = "btn-link"))),
        uiOutput("review")),
      card(card_body(
        h4("Are there SYRCLE judgments for each study?"),
        textAreaInput("note", "Note (optional, write it before deciding)", rows = 2, width = "100%"),
        h5("Yes"),
        checkboxGroupInput("rob_location", "Where are they?", inline = TRUE,
                           c("Table", "Figure", "Supplement", "Repository")),
        textInput("rob_detail", "Which one?", placeholder = "For example: Figure 2, Table S3", width = "100%"),
        actionButton("include", "Include", class = "btn-success"),
        h5(class = "mt-3", "No, exclude because"),
        div(class = "d-grid gap-2",
            lapply(seq_along(reasons), \(i) actionButton(paste0("reason", i), reasons[i],
                                                         class = "btn-outline-primary btn-sm text-start"))),
        h5(class = "mt-3", "I do not know yet"),
        actionButton("unsure", "Unsure", class = "btn-secondary")
      ))
    )
  )
)

# 4. Behavior ----------------------------------------------------------------
server <- function(input, output, session) {
  decisions <- reactiveVal(read_decisions())
  position  <- reactiveVal(1)

  # Situation of each review. If all partners of a review were excluded, there is
  # nothing to compare it with, and it does not need to be checked.
  all_reviews <- reactive({
    excluded  <- decisions()$id[decisions()$decision == "Exclude"]
    with_pair <- unique(partners$id[!partners$partner %in% excluded])
    reviews |>
      left_join(decisions(), by = "id") |>
      mutate(group = case_when(!is.na(decision)    ~ decision,
                               !id %in% with_pair ~ "No pair left",
                               TRUE               ~ "To check"))
  })
  shown <- reactive({
    x <- all_reviews()
    if (input$show != "All") x <- filter(x, group == input$show)
    if (input$search != "") x <- filter(x, str_detect(paste(title, id), fixed(input$search, ignore_case = TRUE)))
    x
  })
  current <- reactive(shown()[min(position(), nrow(shown())), ])

  move <- function(step) position(max(1, min(position() + step, nrow(shown()))))
  observeEvent(list(input$show, input$search), position(1))
  observeEvent(input$back, move(-1))
  observeEvent(input$skip, move(1))

  # When the review changes, show what was already filled in for it
  observeEvent(current()$id, {
    req(nrow(shown()) > 0)
    x <- current()
    updateTextAreaInput(session, "note", value = coalesce(x$note, ""))
    updateTextInput(session, "rob_detail", value = coalesce(x$rob_detail, ""))
    updateCheckboxGroupInput(session, "rob_location",
                             selected = str_split_1(coalesce(x$rob_location, ""), "; "))
  })

  # Save one decision and go to the next review
  save <- function(decision, reason = "") {
    req(nrow(shown()) > 0)
    included <- decision == "Include"
    new <- tibble(review_id    = current()$id, decision, reason,
                  rob_location = if (included) paste(input$rob_location, collapse = "; ") else "",
                  rob_detail   = if (included) input$rob_detail else "",
                  note = input$note, reviewer,
                  decided_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
    write_csv(new, save_file, append = file.exists(save_file))
    id <- current()$id
    decisions(read_decisions())
    if (id %in% shown()$id) move(1)          # the review stayed in this group
  }
  observeEvent(input$include, {
    if (length(input$rob_location) == 0) showNotification("Mark where the judgments are.", type = "warning")
    else save("Include")
  })
  observeEvent(input$unsure, save("Unsure"))
  lapply(seq_along(reasons), \(i) observeEvent(input[[paste0("reason", i)]], save("Exclude", reasons[i])))

  output$progress <- renderUI({
    n <- \(x) sum(all_reviews()$group == x)
    done <- nrow(reviews) - n("To check")
    tagList(p(class = "mb-1", strong(n("To check")), " left to check. ", n("Include"), " included, ",
              n("Exclude"), " excluded, ", n("Unsure"), " unsure, ", n("No pair left"), " with no pair left."),
            div(class = "progress mb-3", style = "height: 8px;",
                div(class = "progress-bar", style = paste0("width:", 100 * done / nrow(reviews), "%"))))
  })

  output$review <- renderUI({
    if (nrow(shown()) == 0) return(card(card_body("No reviews in this group.")))
    x <- current()
    card(card_body(
      h4(x$title),
      p(class = "mb-0", str_trunc(coalesce(x$authors, ""), 200)),
      p(class = "mb-0", em(x$journal), " ", x$first_date),
      div(a("Open the article", href = x$link, target = "_blank", class = "btn btn-primary btn-sm"),
          if (!is.na(x$pmcid)) a("Free version (PMC)", target = "_blank", class = "btn btn-outline-primary btn-sm",
                                 href = paste0("https://pmc.ncbi.nlm.nih.gov/articles/", x$pmcid, "/"))),
      p(class = "mb-0", paste0("In ", x$n_partners, " pair(s). Most references in common: ", x$max_shared, ".")),
      if (!is.na(x$decision)) p(class = "mb-0", strong("Decision: ", x$decision), " ", coalesce(x$reason, "")),
      div(style = "max-height: 420px; overflow-y: auto; font-size: .95rem;",
          tags$style("#review h4 ~ div h4 { font-size: 1rem; margin: .8rem 0 .2rem; }"), HTML(x$abstract)),
      p(class = "text-muted mb-0", min(position(), nrow(shown())), " of ", nrow(shown()), " in this group. PMID ", x$id)
    ))
  })
}

shinyApp(ui, server)
