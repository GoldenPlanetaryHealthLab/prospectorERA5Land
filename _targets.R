# Created by use_targets().
# Follow the comments below to fill in this target script.
# Then follow the manual to check and run the pipeline:
#   https://books.ropensci.org/targets/walkthrough.html#inspect-the-pipeline

# Load packages required to define the pipeline:
library(targets)
library(tarchetypes) # Load other packages as needed.
library(glue)
library(crew)
library(here)
library(dplyr)
#library(crew.cluster)

# Set target options:
tar_option_set(
  packages = c("tibble", "glue", "here", "stringr", "purrr"), # Packages that your targets need for their tasks.

  controller = crew_controller_local(workers = parallelly::availableCores()-1)

  #controller = crew_controller_local(workers = 50)
)

# Run the R scripts in the R/ folder with your custom functions:
# tar_source()
# tar_source("other_functions.R") # Source other scripts as needed.

# Replace the target list below with your own:
tar_plan(
  tar_tangle("notebooks/Pipeline.qmd"),
  tar_target(
    raw_era5_downloads,
    {
      
      message(
        format(Sys.time(), "%H:%M:%OS3"),
        " | pid=", Sys.getpid(),
        " | ",
        cds_api_config_dict$variable,
        " ",
        cds_api_config_dict$year,
        "-",
        cds_api_config_dict$month
      )
      start_time <- Sys.time()

      config <- cds_api_config_dict

      render <- glue::glue(
        "{config$country}_{config$dataset}_{config$variable}_",
        "{config$year}-{config$month}.md"
      )

      render_file <- here(
        "notebooks",
        "download_era5",
        render
      )

      download_file <- here(
        "data",
        "intermediates",
        "download_era5_nb",
        stringr::str_replace(render, "\\.md$", ".grib")
      )

      output_dir <- here(
        "data",
        "intermediates",
        "download_era5_nb"
      )

      params <- config |>
        purrr::list_assign(
          output_dir = output_dir
        ) |>
        purrr::discard_at(c("time", "day"))

      quarto::quarto_render(
        here(
          "notebooks",
          "download_era5",
          "download_era5.qmd"
        ),
        execute_params = params,
        use_freezer = TRUE,
        execute_dir = here(),
        output_file = render,
        output_format = "gfm"
      )

      end_time <- Sys.time()

      message(
        "Completed ",
        basename(render_file),
        " in ",
        round(
          as.numeric(
            difftime(end_time, start_time, units = "secs")
          ),
          3
        ),
        " seconds"
      )

      if(file.exists(render_file) && file.exists(download_file)) {
        message("Render file exists: ", render_file)
        # format = "file" can track multiple files.
        c(
          render_file,
          download_file
        )
      } else {
        stop("Render file does not exist: ", render_file)
      }

    },
    pattern = map(cds_api_config_dict),
    iteration = "list",
    format = "file",
    deployment = "worker",
    error = "null"
  )
  )
