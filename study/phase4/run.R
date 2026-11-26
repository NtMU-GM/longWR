# Run from the repository root against an installed checkout of longWR.
# Usage: Rscript study/phase4/run.R [pilot|full|figures]
library(longWR)
args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) match.arg(args[[1L]], c("pilot", "full", "figures")) else "pilot"
study_dir <- "study/phase4"
sizes <- c(200L, 500L, 1000L, 3000L)

write_log <- function(file, ...) {
  output <- capture.output(...)
  writeLines(trimws(output, which = "right"), file)
}

if (mode == "pilot") {
  timing <- system.time(v <- longwr_validate(n = sizes, reps = 10, truth_pairs = 100000, seed = 615))
  projection <- unname(timing[["elapsed"]]) * 50
  cat("Pilot seconds:", timing[["elapsed"]], "\nConservative projection (seconds):", projection, "\n")

  profile <- tempfile()
  Rprof(profile, interval = 0.005)
  invisible(longwr_validate(n = 3000, reps = 10, truth_pairs = 100000, seed = 615))
  Rprof(NULL)
  cpu <- utils::head(summaryRprof(profile)$by.total, 12)
  unlink(profile)

  mem <- tempfile()
  cohort <- longwr_simulate(3000, "poor_overlap", 615)
  Rprofmem(mem)
  invisible(longWR:::validation_cohort(cohort))
  Rprofmem(NULL)
  bytes <- as.numeric(sub(" .*", "", grep("^[0-9]+ ", readLines(mem, warn = FALSE), value = TRUE)))
  unlink(mem)

  write_log(file.path(study_dir, "pilot.txt"), timing,
            cat("Conservative projected seconds:", projection, "\n"), cpu,
            cat("Cumulative allocated MiB, one 3000-subject cohort:", sum(bytes)/2^20, "\n"))
} else if (mode == "full") {
  timing <- system.time(v <- longwr_validate(n = sizes, reps = 500, truth_pairs = 1000000, seed = 615))
  saveRDS(v, file.path(study_dir, "validation.rds"), compress = "xz")
  tables <- c("truth", "truth_map", "summary", "status_counts")
  for (name in tables)
    utils::write.csv(v[[name]], file.path(study_dir, paste0(name, ".csv")), row.names = FALSE)
  packages <- c("longWR", "stats", "parallel", "ggplot2", "WeightIt", "WINS", "testthat", "roxygen2")
  versions <- sapply(packages, function(p) if (requireNamespace(p, quietly = TRUE))
    as.character(utils::packageVersion(p)) else "unavailable")
  write_log(file.path(study_dir, "run-info.txt"), timing, versions, utils::sessionInfo())
  print(timing)
} else {
  v <- readRDS(file.path(study_dir, "validation.rds"))
  device_type <- if (capabilities("aqua")) "quartz" else "cairo"
  for (metric in c("bias", "rmse", "distribution", "ess_error", "failures")) {
    width <- if (metric %in% c("distribution", "failures")) 11 else 9
    height <- if (metric == "distribution") 8 else 6.3
    path <- file.path(study_dir, paste0(metric, ".png"))
    grDevices::png(path, width = width, height = height,
                   units = "in", res = 300, type = device_type, bg = "white")
    tryCatch(plot_longwr(v, "performance", metric), finally = grDevices::dev.off())
    # Quartz sets the requested pixel dimensions but tags the image at 72 dpi.
    if (device_type == "quartz") {
      result <- system2("sips", c("-s", "dpiWidth", "300", "-s", "dpiHeight", "300", shQuote(path)),
                        stdout = FALSE)
      if (result != 0L) stop("Could not set PNG print resolution for ", path)
    }
  }
}
