library(dplyr)
library(future)
library(furrr)
library(jsonlite)
library(sf)
library(lubridate)

#COURTESY OF CODEX
lakefinderNames = c(
  ALW = "alewife",
  BHC = "bighead carp",
  BNT = "brown trout",
  CAP = "common carp",
  FST = "fourspine stickleback",
  GAP = "grass carp", #JUST THE SPECIES OVERALL, NOT ANY SPECIFIC PLOIDY.
  GOF = "goldfish",
  LCP = "common carp",  # Leather carp
  MCP = "common carp",  # Mirror carp
  RBS = "rainbow smelt",
  RGB = "round goby",
  RIR = "ruffe",
  SEL = "sea lamprey",
  SIC = "silver carp",
  TNG = "western tubenose goby", #CODEX HAD A LITTLE TROUBLE W/ THIS ONE--POSSIBLY BASED ON SOME UNCERTAINTY AROUND NAMING CONVENTIONS. 
  WHP = "white perch"
)

lakesDBsimple = readRDS("inputs/Static/allMNlakecentroids.rds")

workers = max(1, availableCores() - 1)
plan(multisession, workers = workers)

sampleDOWs = unique(lakesDBsimple$DOW)

invaderDat = future_map_dfr(sampleDOWs, function(x) {

dow = x #LIST OF DOWS TO CHECK ON
url = paste0(
  "https://maps.dnr.state.mn.us/cgi-bin/lakefinder/detail.cgi",
  "?type=lake_survey&id=", dow
) #ADD THE DOW AS THE UNIQUE ID

response = jsonlite::fromJSON(url, simplifyVector = FALSE) #RESPONSE CONTAINS MESSAGE, STATUS, AND TIMESTAMP, WHICH ARE NOT LIKELY TO BE PARTICULARLY USEFUL, AND THEN RESULT WHICH IS WHERE ALL THE DATA ARE.
if(identical(response$status, "ERROR") &&
    identical(response$message, "The requested lake survey data is not available.")) {
  return(NULL)
}

if(!identical(response$status, "SUCCESS")) {
  stop("Unexpected LakeFinder response for DOW ", dow, ": ",
       response$message, call. = FALSE)
}

#THE FISH CATCHES ARE IN THE SURVEYS SUB-OBJECT, WHICH CONTAINS A SUB-OBJECT CALLED FISHCATCHSUMMARIES, WHICH CONTAINS INFO ON THE SPUE, SPECIES, TOTAL CATCH, TOTAL WEIGHT, GEAR USED, ETC.
catches = dplyr::bind_rows(lapply(response$result$surveys, function(survey) {
  fish = dplyr::bind_rows(survey$fishCatchSummaries)
  if(nrow(fish) == 0) { return(NULL) }
  dplyr::mutate(fish, DOW = dow, survey_date = survey$surveyDate)
}))

if(nrow(catches) == 0) { return(NULL) }

dplyr::filter(catches, species %in% names(lakefinderNames), 
                                 totalCatch > 0) %>% #WE'RE TRUSTING THE TOTALCATCH COLUMN HERE--IT TENDS TO HAVE VALUES EVEN WHEN THE TOTALWEIGHT COLUMN HAS 0S. 
  mutate(species = unname(lakefinderNames[species]),
         year = year(as_date(survey_date))) %>%
  filter(!is.na(year)) %>% 
  select(DOW, species, year) %>%
  distinct()

}, .options = furrr_options(seed = TRUE))

plan(sequential)

invaderDat2 = left_join(invaderDat, lakesDBsimple, by = "DOW")

invaderDat2$connected = FALSE
invaderDat2$source = "MN DNR Fisheries lake surveys (LakeFinder)"

saveRDS(invaderDat2, "inputs/Dynamic/LakeFinder.rds")
