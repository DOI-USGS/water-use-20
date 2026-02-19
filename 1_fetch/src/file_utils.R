################################################################################
#                                  Unzip data                                  #
################################################################################
#' Unzip data
#'
#' Unzip zip files and return file paths
#'
#' @param zip_files character; vector of zip file paths to unzip
#' @param path_out character; string of the path to unzip files to
#' @param unzip_file_pattern character; REGEX pattern used to identify the files
#'   in each zip file that should be unzipped. If NULL, all files returned.
#' @param file_out_pattern character; REGEX pattern used to identify which
#'   unzipped files should be listed in the output vector. To return the parent
#'   directory of the output files (useful for .gdb geodatabase files), use
#'    `".."`.
#'
#' @return A character vector of  files paths (or a subset of them if
#'   file_out_pattern is specified) of unzipped files
#'
unzip_files <- function(zip_files, path_out, unzip_file_pattern = NULL,
                        file_out_pattern = "|") {
  
  # List files that should be unzipped
  files_to_unzip <- purrr::map(
    zip_files,
    \(.x) index_zipped_files(.x, unzip_file_pattern)
  )
  
  # Unzip files
  files_out <- purrr::map2(
    zip_files,
    files_to_unzip,
    \(.x, .y) {
      archive::archive_extract(
        archive = .x,
        dir = path_out,
        files = .y
      )
    }
  )
  
  # Output only the those unzipped files that are specified with
  #   file_out_pattern argument
  if (file_out_pattern == "..") {
    out <- file.path(
      path_out,
      stringr::str_remove(files_out[[1]][[1]], "/[^ ]+$")
    )
  } else {
    out <- file.path(
      path_out,
      stringr::str_subset(unlist(files_out), file_out_pattern)
    )
  }
  
  return(out)
}


#' Get index files matching pattern within archive
#'
#' Helper for `unzip_files`
#'
#' @param zip_files character; vector of zip file paths to unzip
#' @param unzip_file_pattern character; REGEX pattern used to identify the files
#'   in each zip file that should be unzipped. If NULL, NULL is returned.
#'
#' @return num; index of files matching pattern within archive
#'
index_zipped_files <- function(zip_files, unzip_file_pattern = NULL) {
  if (is.null(unzip_file_pattern)) {
    return(NULL)
  }
  
  archive::archive(zip_files)[["path"]] |>
    grepl(pattern = unzip_file_pattern, x = _) |>
    which()
}
