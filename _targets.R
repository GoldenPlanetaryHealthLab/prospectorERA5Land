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
library(logger)

run_id <- format(Sys.time(), "%Y-%m-%d_%H%M%S")

log_dir <- file.path("logs", run_id)
dir.create(log_dir, recursive = TRUE)

#logger::log_appender(
#  logger::appender_tee(
#    file.path(log_dir, "pipeline.log")
#  )
#)

logger::log_info("Starting targets run")

# Set target options:
tar_option_set(
  packages = c("tibble", "glue", "here", "stringr", "purrr", "logger"), # Packages that your targets need for their tasks.

  # controller = crew_controller_local(workers = parallelly::availableCores()-2)

  controller = crew_controller_local(
    workers = 42,
    options_local = crew_options_local(
      log_directory = file.path(log_dir, "workers"),
      log_join = TRUE
    )
  )
)

# Run the R scripts in the R/ folder with your custom functions:
tar_source()
# tar_source("other_functions.R") # Source other scripts as needed.

# Replace the target list below with your own:
tar_plan(
  tar_tangle("notebooks/pipeline/10_request_grid.qmd"),
  tar_target(
    raw_era5_downloads,
    run_quarto_download_era5(cds_api_config_dict, download_era5_nb),
    pattern = map(cds_api_config_dict),
    iteration = "list",
    format = "file",
    deployment = "worker",
    error = "null"
  )
)
