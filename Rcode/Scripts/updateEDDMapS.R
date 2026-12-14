library(jsonlite) #TO GRAB THE DATA FROM EDDMAPS AS JSON
library(dplyr)
library(stringr)
library(lubridate)
library(sf)

taxonCodes = read.csv("upstream/Admin/EDDMapS/reference/EDDMapS-taxon-queries.csv") #PULL CODEX'S ASSEMBLED LIST OF SPECIES CODES AND CORRESPONDING NAMES FOR OUR INVASIVE SPECIES IN THE EDDMAPS DATABASE.

#SHORTCUTS
speciesCodes = taxonCodes$eddmaps_subject_id
acceptedSpecies = taxonCodes$eddmaps_name

allDat = data.frame() #PRE-ALLOCATED OUTPUT
t1 = Sys.time()

#LOOP THRU SPECIES
for(sp in speciesCodes) {
  
  morePages = TRUE
  page = 1 #START ON PAGE 1
  print(paste0("Now on species: ", sp))
  
  while(morePages == TRUE) {
    
    speciesCode = sp
    
    #PULL NEXT (UP TO) 1K RECORDS FOR THIS SPECIES FROM MINNESOTA
    url = paste0(
      "https://api.bugwoodcloud.org/v2/occurrence?state=27&pagesize=1000&subjectid=",
      speciesCode,
      "&page=",
      page
    )
    
    nextDat = jsonlite::fromJSON(url) #CONVERT FROM JSON TO CSV.
    if(length(nextDat) == 0) {break} #BAIL IF NO RECORDS PULLED.
    
    #SOME NOTES ON COLUMNS EDDMAPS REPORTS:
    #INFESTED AREA AND ABUNDANCE ARE PROBABLY UNRELIABLE AS THEY CAN PERSIST EVEN ONTO ABSENCE RECORDS AND ARE OFTEN NOT POPULATED
    #MANAGEMENT STATUS IS USUALLY EMPTY BUT SOMETIMES CONTAINS VALUES LIKE NOT FOUND, POSSIBLY ERADICATED, AND ERADICATED.
    #VERIFICATION METHOD IS ONLY EVER GOING TO CONTAIN MORE NUANCED POSITIVE INFORMATION AND ISN'T REALLY A GOOD DIVIDING LINE
    
    
    datTidy = nextDat %>% 
      select(scientificname, location, coordinates, identificationcredibility, reviewed, infestationstatus, observationdate, managementstatus, subjectnumber) %>% #USEFUL COLUMNS
      mutate(lat = as.numeric(stringr::str_split_i(coordinates, ", ", i = 1)), #CONVERT COORDINATES --> LAT/LONG
             long = as.numeric(stringr::str_split_i(coordinates, ", ", i = 2)),
             year = year(suppressWarnings(as_date(observationdate)))) %>% #PULL JUST YEAR FROM OBSERVATION DATE
      filter(grepl("Minnesota", location), #MUST BE IN MN, USA (STATE CODE 27 IS NON EXCLUSIVE)
             grepl("United States", location),
             scientificname %in% acceptedSpecies, #MUST BE A SPECIES IN OUR LIST (JUST IN CASE OF BLEED)
             subjectnumber %in% speciesCodes,
             !is.na(lat), !is.na(long), #MUST HAVE VALID COORDINATE DATA.
             long >= -97.22904, long <= -89.48923, 
             lat >= 43.49952, lat <= 49.38436,
             !infestationstatus %in% "Negative", #MEGAN LET ME KNOW THAT THESE TWO CODES PROBABLY TELL US NOTHING ABOUT THE TAXA THEY APPLY TO THAT'S VALUABLE.
             !managementstatus %in% "Not Found", #NEED TO USE THE MATCH OPERATOR HERE BECAUSE == WOULD EVAL TO NA FOR MISSING STATUSES AND THEN DROP THEM! 
             !identificationcredibility %in% c("Negative", "Incorrect", "Unable to Confirm"), #THESE ARE FUNCTIONALLY NEGATIVE OBSERVATIONS, SO REMOVE.
             is.na(reviewed) | reviewed == TRUE, #ONLY ACCEPT REVIEWED RECORDS
             !is.na(year) #MUST HAVE A VALID YEAR
             ) %>%
      select(-c(location, coordinates, observationdate, reviewed, identificationcredibility, subjectnumber)) #JUNK THESE
    
    allDat = bind_rows(allDat, datTidy) #GROW OUTPUT
    
    #CONTINUE ONLY IF WE PULLED A FULL RECORD OF 1K
    if(nrow(nextDat) < 1000) {
      break
    } else {
      page = page + 1
    }
  }
}

#TRANSITION TO NEW TAXA NAMES ONCE
newNames = taxonCodes$canonical_common
names(newNames) = taxonCodes$eddmaps_name
allDat$species = unname(newNames[allDat$scientificname])
allDat$scientificname = NULL

#CONVERT TO SF ONCE
allDat_sf = allDat %>% 
  st_as_sf(crs = 4326, coords = c("long", "lat"))

#PRODUCE A BRIEF SUMMARY OF THE NUMBERS OF TOTAL REPORTS TO EDDMAPS OVER TIME.
em_reports = allDat_sf %>% 
  st_drop_geometry() %>% 
  group_by(year) %>% 
  summarize(reports = n()) %>% 
  arrange(year)

saveRDS(em_reports, "inputs/Dynamic/EDDMapS-reports.rds")

lakesDB = readRDS("inputs/Static/allMNlakepolygons.rds") #MATCHING TO POLYGONS


##NEW SECTION--SMARTER SPATIAL JOINING

allDat_sf$matchingLake = NA #PRE-ALLOCATE JOINING KEY COLUMN.

exactTest = st_intersects(allDat_sf, lakesDB) #WHAT WBS DO THESE RECORDS EXIST IN?
exactMatches = which(lengths(exactTest) == 1) #THESE ONES EXIST IN EXACTLY 1
allDat_sf$matchingLake[exactMatches] = unlist(exactTest[exactMatches]) #RECORD THE MATCHING LAKE

nearEnoughTest = st_is_within_distance(allDat_sf, lakesDB, dist = 50) #NEXT, SEE WHO'S WITHIN THE BUFFER DISTANCE
nearEnough1Match = setdiff(which(lengths(nearEnoughTest) == 1), exactMatches)
allDat_sf$matchingLake[nearEnough1Match] = unlist(nearEnoughTest[nearEnough1Match])

twoPlusMatches = setdiff(which(lengths(nearEnoughTest) > 1), c(nearEnough1Match, exactMatches)) #WHO IS NEAR TWO OR MORE INSTEAD?

#COMPARE ONLY THE LAKES WITHIN 50 M OF EACH POINT TO FIGURE OUT IF THERE'S AN UNAMBGIOUS WINNER.
for(i in twoPlusMatches) {
  nearbyLakes = nearEnoughTest[[i]] #THIS ACKNOWLEDGES nearEnoughTest IS A LIST WITH SUBLISTS OF LAKE ROW NUMBERS OF MATCHES.
  dists = st_distance(allDat_sf[i, ], lakesDB[nearbyLakes, ]) #BY USING THOSE HERE TO SUBSET, WE SPEED UP THE TEST. 
  closestMatch = which(dists == min(dists))
  
  if(length(closestMatch) == 1) { #ONLY GIVE CREDIT TO UNAMBIGUOUS WINNERS. 
    allDat_sf$matchingLake[i] = nearbyLakes[closestMatch]
  }
}

allDat_sf2 = allDat_sf %>%  #NOW, FILTER OUT ANY NOT ASSIGNED A MATCHING LAKE RECORD.
  filter(!is.na(matchingLake))

lakesDB$matchingLake = 1:nrow(lakesDB) #ADD THE KEY COLUMN HERE AS WELL. 
lakesJoin = lakesDB %>% 
  st_drop_geometry() #DROP AS NO LONGER NEEDED AND CAN THUS AVOID A SPATIAL JOIN. 

EM_joined = left_join(allDat_sf2, lakesJoin, by = "matchingLake")  %>% #JOIN TO WATERBODIES W/ BUFFER OF 50M
  filter(!is.na(DOW)) %>% #MUST HAVE JOINED (WOULD RECEIVE A DOW)
  dplyr::select(-matchingLake) %>% 
  st_drop_geometry() %>% #TRANSITION FROM OBSERVATION LOCATION TO WB CENTROID LOCATION FOR MAPPING
  st_as_sf(crs = 26915, coords = c("center_utm", "center_u_1")) %>% 
  st_transform(crs = 4326) %>% 
  arrange(DOW, species, year) %>% 
  mutate(possiblyGone = case_when( #SIMPLIFY INTO VALID POSITIVE VERSUS NEGATIVE OBSERVATIONS
    infestationstatus %in% c("Eradicated") | managementstatus %in% c("Possibly Eradicated") ~ TRUE, #MEGAN LET ME KNOW THAT IN EDDMAPS, NEGATIVES FOR INFESTATION STATUS MIGHT SIMPLY INDICATE MIS-IDED RECORDS. MEANWHILE, FOR MANAGEMENTSTATUS, A "NOT FOUND" IS JUST SEEMINGLY THE SAME THING AS "NEGATIVE" IS FOR PLANTS, BUT FOR ANIMALS. SO, TO BE A NEGATIVE, THESE ARE THE ONLY TWO REASONABLE OPTIONS.
    TRUE ~ FALSE
  ),
  .keep = "unused") %>% 
  mutate(.by = c(DOW, species, year),
        yearly_status = case_when( #IF, FOR A GIVEN DOW+SPECIES+YEAR, ALL OBSERVATIONS WERE "NEGATIVES", MARK AS SUCH
          all(possiblyGone == TRUE) ~ "negative",
          TRUE ~ "positive"
         ),
        .keep = "unused") %>% 
  mutate(.by = c(DOW, species), #FIND LAST SUCH NEGATIVE YEAR + ALL POSITIVE YEARS.
         last_neg_year = {
           goneYears = year[yearly_status == "negative" & !is.na(year)]
           if(length(goneYears) > 0) {
             max(goneYears)
           } else { NA }
         }) %>% 
  dplyr::filter_out(.by = c(DOW, species, geometry), #NIX ALL OTHER NEGATIVE YEARS, AS ONLY THE MOST RECENT IS RELEVANT. WEIRDLY, NEEDS TO INCLUDE GEOMETRY HERE TO WORK.
             yearly_status == "negative" & year < last_neg_year) %>% 
  distinct(DOW, species, year, yearly_status, .keep_all = TRUE) #REMOVE DUPLICATES.

#FILL IN OTHER COLUMNS THE COMBINED OBJECT WILL NEED. 
EM_joined$source = "EDDMapS Database"
EM_joined$connected = FALSE
EM_joined$species = tolower(EM_joined$species)

t2 = Sys.time()
print(t2-t1)

saveRDS(EM_joined, "inputs/Dynamic/EDDMapS-current.rds")
