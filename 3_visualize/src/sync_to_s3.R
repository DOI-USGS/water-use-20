#' Sync a local directory to S3
#'
#' A thin wrapper around `aws s3 sync` for any file type. Credentials come from
#' the environment (set your profile with `AWS_PROFILE`, e.g.
#' `aws sso login --profile wma-prod`), so no secrets live in the pipeline.
#'
#' @param local_dir character; directory to sync from
#' @param s3_uri character; destination, e.g. "s3://bucket/prefix"
#' @param ... additional flags passed to `aws s3 sync` (e.g. "--exclude", "*")
#'
#' @returns character; `s3_uri`
#'
sync_to_s3 <- function(local_dir, s3_uri, ...) {
  if (!nzchar(Sys.which("aws"))) {
    stop("aws CLI not found on PATH; install it and authenticate first.")
  }
  # shQuote every argument: system2() pastes them into a shell command line
  # without quoting, so a bare glob like `--exclude *` gets expanded by the shell
  # against the working directory before aws ever sees it.
  status <- system2("aws", shQuote(c("s3", "sync", local_dir, s3_uri, ...)))
  if (status != 0) {
    stop("aws s3 sync failed (status ", status, "). Check the aws output above; ",
         "if it mentions credentials, run `aws sso login` and set AWS_PROFILE.")
  }
  s3_uri
}
