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
  # format = "qs", # Optionally set the default storage format. qs is fast.
  #
  # Pipelines that take a long time to run may benefit from
  # optional distributed computing. To use this capability
  # in tar_make(), supply a {crew} controller
  # as discussed at https://books.ropensci.org/targets/crew.html.
  # Choose a controller that suits your needs. For example, the following
  # sets a controller that scales up to a maximum of two workers
  # which run as local R processes. Each worker launches when there is work
  # to do and exits if 60 seconds pass with no tasks to run.
  #
  #   controller = crew::crew_controller_local(workers = 2, seconds_idle = 60)
  #
  # Alternatively, if you want workers to run on a high-performance computing
  # cluster, select a controller from the {crew.cluster} package.
  # For the cloud, see plugin packages like {crew.aws.batch}.
  # The following example is a controller for Sun Grid Engine (SGE).
  #
  #   controller = crew.cluster::crew_controller_sge(
  #     # Number of workers that the pipeline can scale up to:
  #     workers = 10,
  #     # It is recommended to set an idle time so workers can shut themselves
  #     # down if they are not running tasks.
  #     seconds_idle = 120,
  #     # Many clusters install R as an environment module, and you can load it
  #     # with the script_lines argument. To select a specific version of R,
  #     # you may need to include a version string, e.g. "module load R/4.3.2".
  #     # Check with your system administrator if you are unsure.
  #     script_lines = "module load R"
  #   )
  #
  # Set other options as needed.
  # controller = crew_controller_slurm(
  #   workers = 3,
  #   options_cluster = crew_options_slurm(
  #     time_minutes = 15,
  #     partition = "hsph",
  #     cpus_per_task = 1,
  #     n_tasks = 5,
  #     script_lines = c("#SBATCH --time=00:15:00")
  #   )
  # )
  #controller = crew_controller_local(workers = parallelly::availableCores()-1)

  controller = crew_controller_local(workers = 50)
)

# Run the R scripts in the R/ folder with your custom functions:
# tar_source()
# tar_source("other_functions.R") # Source other scripts as needed.

# Replace the target list below with your own:
tar_plan(
  tar_tangle("notebooks/Pipeline.qmd"),
  tar_quarto_rep(
	  name = era5_raw_quarto,
	  path = here("notebooks/download_era5.qmd"),
	  execute_params = {
	    cds_api_config %>% 
	      select(-c(hours, days)) %>% 
	    distinct() %>%
	    select(
		country=countries, dataset=datasets, variable=variables, 
		year=years, month=months, data_format=data_format, 
		download_format=download_format
		) %>% 
	    mutate(
	      output_file = here(
				"notebooks", "logs", 
				"download_era5", 
				glue("{dataset}_{country}_{variable}_{year}_{month}.md")
				)
	      )
	},
	working_directory = here("notebooks"),
	rep_worker = 1,
	quiet=FALSE,
	#batches=12,
	extra_files = here("data", "intermediates", "download_era5_nb", "*.grib")
 ),
tar_target(
  download_era5_results,
  {
    output_name <- sprintf(
      "%s_%s_%s_%s-%s.md",
      cds_api_config_dict$country,
      cds_api_config_dict$dataset,
      cds_api_config_dict$variable,
      cds_api_config_dict$year,
      cds_api_config_dict$month
    )

    source_qmd <- here::here(
      "notebooks",
      "download_era5",
      "download_era5.qmd"
    )

    final_output <- here::here(
      "notebooks",
      "download_era5",
      "logs",
      output_name
    )

    dir.create(
      dirname(final_output),
      recursive = TRUE,
      showWarnings = FALSE
    )

    # Creates and later removes one isolated directory for this branch.
    render_dir <- withr::local_tempdir(
      pattern = "era5-quarto-",
      tmpdir = here::here(".quarto-render")
    )

    render_qmd <- file.path(
      render_dir,
      basename(source_qmd)
    )

    file.copy(
      source_qmd,
      render_qmd,
      overwrite = TRUE
    )

    # Prevent discovery of the shared notebooks/_quarto.yml.
    writeLines(
      c(
        "project:",
        "  type: default",
        "format: gfm",
        "execute:",
        "  freeze: false",
        "  cache: false"
      ),
      file.path(render_dir, "_quarto.yml")
    )

    quarto::quarto_render(
      input = render_qmd,
      output_file = output_name,
      execute_dir = here::here(),
      execute_params = cds_api_config_dict,
      quarto_args = "--no-cache",
      quiet = FALSE
    )

    file.copy(
      file.path(render_dir, output_name),
      final_output,
      overwrite = TRUE
    )

    final_output
  },
  pattern = map(cds_api_config_dict),
  format = "file",
  deployment = "worker",
  error = "null"
)
  )
