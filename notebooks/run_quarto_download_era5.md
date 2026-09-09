# Running `download_era5` As A Targets Job Executable


In this notebook, we’re just going to wrap the `download_era5` notebook
in a `targets` job so that it can get parallelised and handled
efficiently.

To render one of these jobs, we first have to get the variables ready to
be parameterized into the Quarto notebook. The `download_era5` notebook
expects the following:

Day and time are hardcoded, but we’ll pass the rest of the parameters in
as a list to the `quarto_render` function.

``` r
box::use(
    here[here],
    purrr[discard_at, list_assign],
    quarto[quarto_render],
    glue[glue],
    stringr[str_replace],
    logger[log_info, log_error]
)
```

We first capture the start time and print a concise log line so parallel
workers can be traced.

Next we derive the file names and ensure stale logs are removed before
rendering.

We copy the source QMD to a temporary file so Quarto’s execution does
not remove intermediates in the original location.

Ask Quarto to render the temporary notebook with the appropriate
parameters. We discard the `time` and `day` parameters since they are
hardcoded in the notebook.

After rendering we compute the elapsed time and report completion.

Now, here’s the whole thing as a function:

``` r
#' Render and run a parameterized ERA5 download notebook
#'
#' Executes a Quarto notebook for a single ERA5 request configuration. The
#' function creates a uniquely named temporary copy of the source notebook to
#' avoid collisions between Quarto intermediate files during parallel
#' execution, renders the notebook with the supplied parameters, and verifies
#' that both the rendered Markdown log and downloaded GRIB file were created.
#'
#' Existing rendered Markdown logs for the same request are removed before the
#' notebook is rendered. Existing GRIB files may be handled idempotently by the
#' notebook itself.
#'
#' @param cds_api_config_dict A named list containing the ERA5 request
#'   configuration. Expected elements include `country`, `dataset`, `variable`,
#'   `year`, `month`, and any additional parameters consumed by the notebook.
#'   Elements named `time` and `day` are removed before passing parameters to
#'   Quarto because those values are derived within the notebook. This is
#'   only a single instance of the cds_api_config, which is a long list of requests.
#'
#' @param download_era5_nb Path to the canonical `download_era5.qmd` source
#'   notebook. A temporary uniquely named copy is created in the same directory
#'   for each render so that concurrent executions do not share
#'   source-derived Quarto intermediate files.
#'
#' @return A character vector of length two containing the paths to:
#'   \enumerate{
#'     \item the rendered Markdown execution log;
#'     \item the downloaded GRIB file.
#'   }
#'
#' @details
#' The temporary `.qmd` copy is created alongside `download_era5_nb` so that it
#' remains part of the same Quarto project while receiving a unique source
#' basename. This prevents concurrent renders from competing over
#' source-derived Quarto intermediate files such as `.quarto_ipynb` files.
#'
#' The temporary notebook is removed when the function exits.
#'
#' @seealso [quarto::quarto_render()]
#'
#' @export
run_quarto_download_era5 <- function(
  cds_api_config_dict,
  download_era5_nb
) {
      logger::log_appender(logger::appender_stdout())
      branch <- targets::tar_name()
      logger::log_info(
        "STARTING run_quarto_download_era5 for branch: {branch}"
      )

      logger::log_info(
        "{format(Sys.time(), '%H:%M:%OS3')} | ",
        "pid={Sys.getpid()} | ",
        "{cds_api_config_dict$variable} ",
        "{cds_api_config_dict$year}-{cds_api_config_dict$month}"
      )
      start_time <- Sys.time()

      # get the target registered in the pipeline
      config <- cds_api_config_dict

      # create the log file name and output path for the rendered page
      log_md <- glue::glue(
        "{config$country}_{config$dataset}_{config$variable}_",
        "{config$year}-{config$month}.md"
      )
      log_path <- here(
        "notebooks",
        "download_era5",
        log_md
      )
      
      # remove old logmd if it exists
      if(file.exists(log_path)) invisible(file.remove(log_path))
      
      # create the downloaded file path and dir
      grib_file <- here(
        "data",
        "intermediates",
        "download_era5_nb",
        stringr::str_replace(log_md, "\\.md$", ".grib")
      )
      output_dir <- here(
        "data",
        "intermediates",
        "download_era5_nb"
      )

      # hack: to avoid quarto removing intermediates, copy the individual qmd to temp
      temp_qmd <- tempfile(
        pattern = paste0(
          "download_era5_",
          config$country, "_",
          config$year, "_",
          config$month, "_"
        ),
        tmpdir = dirname(download_era5_nb),
        fileext = ".qmd"
      )

      copied <- file.copy(
        download_era5_nb,
        temp_qmd,
        overwrite = TRUE
      )

      if (!copied) {
        stop("Failed to create temporary QMD: ", temp_qmd)
      }

      on.exit(
        unlink(temp_qmd, force = TRUE),
        add = TRUE
      )

      params <- config |>
        purrr::list_assign(
          output_dir = output_dir
        ) |>
        purrr::discard_at(c("time", "day"))

      quarto::quarto_render(
        temp_qmd,
        execute_params = params,
        use_freezer = TRUE,
        execute_dir = here(),
        output_file = log_md,
        output_format = "gfm",
        quiet = FALSE
      )

      end_time <- Sys.time()

      log_info(
        "Render complete for ",
        basename(log_path),
        " in ",
        round(
          as.numeric(
            difftime(end_time, start_time, units = "secs")
          ),
          3
        ),
        " seconds"
      )

      missing_files <- c(log_path, grib_file)[
        !file.exists(c(log_path, grib_file))
      ]

      if (length(missing_files)) {
        stop(
          "Expected output files do not exist: ",
          paste(missing_files, collapse = ", ")
        )
      }
      log_info(
        "COMPLETE run_quarto_download_era5 for branch: ", branch,
        namespace = branch
      )
      c(log_path, grib_file)
}
```

# Script file

The code for this document can be found here:

- [../R/run_download_era5_nb.R](../R/run_download_era5_nb.R)
