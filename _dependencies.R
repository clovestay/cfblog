# Declares packages for renv that are not loaded via library() in R/ scripts.
# renv scans this file on snapshot; Quarto ignores it (leading underscore).
library(knitr)      # Quarto's R engine (for posts with R chunks)
library(rmarkdown)  # Quarto's R engine
library(yaml)       # reading/writing data/feed.yml
