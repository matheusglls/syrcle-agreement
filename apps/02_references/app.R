# App | Check the frequently cited references (protocol, section 4.2)
# Question for each reference: could it be a primary animal study?
# Each decision is saved at once in data/manual/02_reference_decisions.csv.

library(shiny)      # app
library(bslib)      # appearance
library(dplyr)      # tables
library(readr)      # read and save csv files

reviewer  <- "MGL"  # initials saved with each decision
save_file <- "../../data/manual/02_reference_decisions.csv"

references <- read_csv("../../data/processed/02_frequent_references.csv",
                       col_types = cols(.default = "c")) |>
  mutate(id   = sub("^[A-Z]+:", "", ref_key),
         link = if_else(startsWith(ref_key, "DOI:"), paste0("https://doi.org/", id),
                        paste0("https://europepmc.org/article/", sub(":.*", "", ref_key), "/", id)))

# Decisions already saved. If a reference was decided twice, the last one counts.
read_decisions <- function() {
  if (!file.exists(save_file)) return(tibble(ref_key = character(), decision = character()))
  read_csv(save_file, col_types = cols(.default = "c")) |>
    slice_tail(n = 1, by = ref_key) |>
    select(ref_key, decision)
}

# Appearance -----------------------------------------------------------------
ui <- page_fluid(
  title = "Frequently cited references",
  theme = bs_theme(primary = "#8c1515", base_font = font_collection("Source Sans 3", "Helvetica Neue", "Arial", "sans-serif")),
  tags$script(HTML("document.addEventListener('keydown', function(e) {
    var b = {'1': 'include', '2': 'exclude', '3': 'unsure'}[e.key];
    if (b && !e.repeat) document.getElementById(b).click();
  });")),
  div(style = "max-width: 760px; margin: 2rem auto;",
    h3("Could this be a primary animal study?"),
    uiOutput("progress"),
    selectInput("show", NULL, c("Not checked", "Include", "Exclude", "Unsure", "All")),
    uiOutput("reference"),
    div(class = "d-flex gap-2 my-3",
      actionButton("include", "Include (1)", class = "btn-success"),
      actionButton("exclude", "Exclude (2)", class = "btn-primary"),
      actionButton("unsure",  "Unsure (3)",  class = "btn-secondary"),
      actionButton("back", "Back", class = "btn-link ms-auto"),
      actionButton("skip", "Next", class = "btn-link")),
    p(class = "text-muted",
      "Include: may be a primary animal study. Exclude: methods, guideline, software, review or human study. Unsure: decide later.")
  )
)

# Behavior -------------------------------------------------------------------
server <- function(input, output, session) {
  decisions <- reactiveVal(read_decisions())
  position  <- reactiveVal(1)

  # References in the selected group
  shown <- reactive({
    all <- references |>
      left_join(decisions(), by = "ref_key") |>
      mutate(decision = coalesce(decision, "Not checked"))
    if (input$show == "All") all else filter(all, decision == input$show)
  })
  current <- reactive(shown()[min(position(), nrow(shown())), ])

  move <- function(step) position(max(1, min(position() + step, nrow(shown()))))
  observeEvent(input$show, position(1))
  observeEvent(input$back, move(-1))
  observeEvent(input$skip, move(1))

  # Save one decision and go to the next reference
  save <- function(decision) {
    req(nrow(shown()) > 0)
    new <- tibble(ref_key = current()$ref_key, decision, reviewer,
                  decided_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
    write_csv(new, save_file, append = file.exists(save_file))
    before <- nrow(shown())
    decisions(read_decisions())
    if (nrow(shown()) == before) move(1)   # the reference stayed in this group
  }
  observeEvent(input$include, save("Include"))
  observeEvent(input$exclude, save("Exclude"))
  observeEvent(input$unsure,  save("Unsure"))

  output$progress <- renderUI({
    done <- nrow(decisions())
    tagList(p(class = "mb-1", done, " of ", nrow(references), " checked"),
            div(class = "progress mb-3", style = "height: 8px;",
                div(class = "progress-bar", style = paste0("width:", 100 * done / nrow(references), "%"))))
  })

  output$reference <- renderUI({
    if (nrow(shown()) == 0) return(card(card_body("No references in this group.")))
    x <- current()
    card(card_body(
      h4(coalesce(x$title, x$id)),
      p(coalesce(x$authors, "")),
      p(em(coalesce(x$journal, "")), coalesce(x$year, "")),
      p(strong(x$n_reviews), " reviews cite it. ", a("Open the article", href = x$link, target = "_blank")),
      p(class = "text-muted mb-0", "Current decision: ", x$decision,
        " | ", min(position(), nrow(shown())), " of ", nrow(shown()), " in this group")
    ))
  })
}

shinyApp(ui, server)
