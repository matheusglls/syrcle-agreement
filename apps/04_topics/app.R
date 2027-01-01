# App | First check of the pairs (protocol, section 4.5)
# Only for pairs that share no reference that looks like a primary animal study.
# The two articles are compared. Question: could they have included the same study?
# Each decision is saved at once in data/manual/04_topic_decisions.csv.

library(shiny)      # app
library(bslib)      # appearance
library(dplyr)      # tables
library(stringr)    # text
library(readr)      # read and save csv files

reviewer  <- "MGL"  # initials saved with each decision
save_file <- "../../data/manual/04_topic_decisions.csv"
read_text <- function(file) read_csv(file.path("../../data", file), col_types = cols(.default = "c"))

# Title, links and place of the judgments (recorded in the first part of the screening)
places  <- read_text("manual/04_review_decisions.csv") |>
  slice_tail(n = 1, by = review_id) |>
  select(id = review_id, rob_location, rob_detail)
reviews <- read_text("processed/02_unique_reviews.csv") |>
  mutate(title = title |> str_replace_all(c("&lt;" = "<", "&gt;" = ">")) |> str_remove_all("<[^>]+>"),
         link  = if_else(is.na(doi), paste0("https://europepmc.org/article/", source, "/", id), paste0("https://doi.org/", doi))) |>
  left_join(places, by = "id")

in_common <- read_text("processed/02_pair_references.csv") |>
  inner_join(read_text("processed/04_shared_references.csv"), by = "ref_key") |>
  summarise(references = paste(coalesce(title, label), collapse = "\n"), .by = pair_id)

# The pairs of the same review come together, to read each title fewer times
pairs <- read_text("processed/04_pairs.csv") |>
  filter(n_primary == "0") |>
  add_count(review_a, name = "size_a") |>
  add_count(review_b, name = "size_b") |>
  mutate(first  = if_else(size_a >= size_b, review_a, review_b),
         second = if_else(size_a >= size_b, review_b, review_a)) |>
  arrange(desc(pmax(size_a, size_b)), first) |>
  left_join(in_common, by = "pair_id")

read_decisions <- function() {
  if (!file.exists(save_file)) return(tibble(pair_id = character(), decision = character()))
  read_csv(save_file, col_types = cols(.default = "c")) |>
    slice_tail(n = 1, by = pair_id) |>
    select(pair_id, decision)
}

review_card <- function(review) {
  x <- filter(reviews, id == review)
  card(card_body(gap = ".4rem",
    h5(x$title),
    p(class = "mb-0", em(x$journal), " ", strong(x$first_date), " PMID ", x$id),
    p(class = "mb-0", strong("Judgments: "), paste(na.omit(c(x$rob_location, x$rob_detail)), collapse = ". ")),
    div(a("Open the article", href = x$link, target = "_blank", class = "btn btn-primary btn-sm"),
        if (!is.na(x$pmcid)) a("Free version (PMC)", target = "_blank", class = "btn btn-outline-primary btn-sm",
                               href = paste0("https://pmc.ncbi.nlm.nih.gov/articles/", x$pmcid, "/")))))
}

ui <- page_fluid(
  title = "First check of the pairs",
  theme = bs_theme(primary = "#8c1515", base_font = font_collection("Source Sans 3", "Helvetica Neue", "Arial", "sans-serif")),
  tags$script(HTML("document.addEventListener('keydown', function(e) {
    var b = {'1': 'possible', '2': 'none'}[e.key];
    if (b && !e.repeat) document.getElementById(b).click();
  });")),
  div(style = "max-width: 1000px; margin: 2rem auto;",
    h3("Could these two reviews have included the same study?"),
    uiOutput("progress"),
    selectInput("show", NULL, c("To check", "Possible", "No study in common", "All")),
    div(class = "d-flex gap-2 my-3",
      actionButton("possible", "Possible (1)", class = "btn-success"),
      actionButton("none", "No study in common (2)", class = "btn-primary"),
      actionButton("undo", "Undo last", class = "btn-link ms-auto"),
      actionButton("back", "Back", class = "btn-link"),
      actionButton("skip", "Next", class = "btn-link")),
    uiOutput("pair"),
    p(class = "text-muted mt-3", "If in doubt, choose Possible. The pair will be checked again when the judgments are recorded."))
)

server <- function(input, output, session) {
  decisions <- reactiveVal(read_decisions())
  position  <- reactiveVal(1)
  last      <- reactiveVal(NULL)

  shown <- reactive({
    all <- left_join(pairs, decisions(), by = "pair_id") |>
      mutate(decision = coalesce(decision, "To check"))
    if (input$show == "All") all else filter(all, decision == input$show)
  })
  move <- function(step) position(max(1, min(position() + step, nrow(shown()))))
  observeEvent(input$show, position(1))
  observeEvent(input$back, move(-1))
  observeEvent(input$skip, move(1))

  write <- function(pair_id, decision) {
    write_csv(tibble(pair_id, decision, reviewer, decided_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
              save_file, append = file.exists(save_file))
    decisions(read_decisions())
  }
  save <- function(decision) {
    req(nrow(shown()) > 0)
    id <- shown()$pair_id[min(position(), nrow(shown()))]
    write(id, decision)
    last(id)
    if (id %in% shown()$pair_id) move(1)     # the pair stayed in this group
  }
  observeEvent(input$possible, save("Possible"))
  observeEvent(input$none, save("No study in common"))
  observeEvent(input$undo, {                 # the pair goes back to the list
    req(last())
    write(last(), "To check")
    last(NULL)
  })

  output$progress <- renderUI({
    d <- filter(decisions(), decision != "To check", pair_id %in% pairs$pair_id)
    tagList(p(class = "mb-1", strong(nrow(pairs) - nrow(d)), " left. ", sum(d$decision == "Possible"), " possible, ",
              sum(d$decision == "No study in common"), " with no study in common."),
            div(class = "progress mb-3", style = "height: 8px;",
                div(class = "progress-bar", style = paste0("width:", 100 * nrow(d) / nrow(pairs), "%"))))
  })

  output$pair <- renderUI({
    if (nrow(shown()) == 0) return(card(card_body("No pairs in this group.")))
    x <- shown()[min(position(), nrow(shown())), ]
    tagList(
      layout_columns(review_card(x$first), review_card(x$second)),
      strong("References in common"),
      div(class = "text-muted", style = "white-space: pre-line; font-size: .9rem;", str_trunc(x$references, 600))
    )
  })
}

shinyApp(ui, server)
