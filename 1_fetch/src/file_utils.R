download_wbd_national <- function(out_dir) {
  url <- 'https://prd-tnm.s3.amazonaws.com/StagedProducts/Hydrography/WBD/National/GDB/WBD_National_GDB.zip'
  
  # set destination, download, and unzip file
  dest_file <- sprintf('%s/%s', out_dir, basename(url))
  options(timeout=2000) # Extend allowable download time
  download.file(url, dest_file)
  utils::unzip(dest_file, exdir = out_dir)
  
  # Build geodatabase path
  gdb_path <- sprintf('%s/%s.gdb', out_dir, tools::file_path_sans_ext(basename(dest_file)))
  
  return(gdb_path)
}