library(rgbif)
library(dplyr)
library(sf)

#CODEX PROVIDED A LIST OF KEYS <--> SPECIES NAMES MATCHES FOR US TO USE. 
gbif = read.csv("upstream/Admin/InvasiveSpeciesReview2026/invasives_list_revised_2026_v2_gbif_keys.csv")

col_xr = "7ddf754f-d193-4cc9-b351-99906754a03b" #A CHECKLIST KEY--CODEX SAYS IT'S OPTIONAL AS THIS IS THE CURRENT DEFAULT ANYWAY.

allTaxonKeysV = unique(gbif$accepted_taxon_key[gbif$query_role == "primary"]) #THESE SHOULD PULL RECORDS OF ALL ASSOCIATED SYNONYMS AND SUBSPECIES.

#YOU SPECIFY HERE WHAT FILTERS IF ANY YOU WANT TO APPLY--USA.24_1 IS MINNESOTA COORDINATES. 
MN_GBIF_download = rgbif::occ_download(
  rgbif::pred("gadm", "USA.24_1"),
  rgbif::pred_in("taxonKey", allTaxonKeysV, checklistKey = col_xr),
  rgbif::pred("occurrenceStatus", "DETECTED"),
  checklistKey = col_xr,
  format = "SIMPLE_CSV"
)

#YOU ASYNC REQUEST THE DOWNLOAD, THEN GET IT ONCE IT'S READY AND OPEN IT. FILTER AS WE WOULD OTHER INPUTS.
rgbif::occ_download_wait(MN_GBIF_download)
MN_GBIF = rgbif::occ_download_import(rgbif::occ_download_get(MN_GBIF_download, overwrite = TRUE, path = "upstream/")) %>% 
  dplyr::select(decimalLatitude, decimalLongitude, year, taxonKey, speciesKey) %>% 
  dplyr::filter(!is.na(year),
                !is.na(decimalLatitude), !is.na(decimalLongitude),
                decimalLongitude >= -97.22904, decimalLongitude <= -89.48923, 
                decimalLatitude >= 43.49952, decimalLatitude <= 49.38436)

#SYNC UP THE TAXONOMIC NAMES TO THOSE USED ELSEWHERE IN THE DASHBOARD.
primary = gbif[gbif$query_role == "primary", ] #PULL AND USE THE PRIMARY NAMES PRIMARILY.
newNames = tolower(primary$common) #LOWERCASE THEM TO MATCH WHAT THE WHOLE DB USES.
names(newNames) = primary$accepted_taxon_key #NEW-OLD NAME MATCHING CONSTRUCT. 

MN_GBIF$species = unname(newNames[as.character(MN_GBIF$taxonKey)]) #DO THE NAME SWAP.

#USE THE SPECIES-LEVEL KEY WHEN THE RECORD'S TAXON KEY DOES NOT MATCH--THIS RESCUES A FEW MATCHABLE RECORDS.
unmatched = is.na(MN_GBIF$species)
MN_GBIF$species[unmatched] = unname(newNames[as.character(MN_GBIF$speciesKey[unmatched])])

MN_GBIF = MN_GBIF %>%
  dplyr::filter(!is.na(species)) %>% #CUT ANYTHING THAT STILL DIDN'T MATCH AND DITCH THE NOW-UNNEEDED COLUMNS.
  dplyr::select(-taxonKey, -speciesKey)

#CONVERT TO SF ONCE
gbif_sf = MN_GBIF %>% 
  sf::st_as_sf(crs = 4326, coords = c("decimalLongitude", "decimalLatitude"))

lakesDB = readRDS("inputs/Static/allMNlakepolygons.rds") #MATCHING TO POLYGONS

gbif_sf$matchingLake = NA #PRE-ALLOCATE JOINING KEY COLUMN.

exactTest = st_intersects(gbif_sf, lakesDB) #WHAT WBS DO THESE RECORDS EXIST IN?
exactMatches = which(lengths(exactTest) == 1) #THESE ONES EXIST IN EXACTLY 1
gbif_sf$matchingLake[exactMatches] = unlist(exactTest[exactMatches]) #RECORD THE MATCHING LAKE

nearEnoughTest = st_is_within_distance(gbif_sf, lakesDB, dist = 50) #NEXT, SEE WHO'S WITHIN THE BUFFER DISTANCE
nearEnough1Match = setdiff(which(lengths(nearEnoughTest) == 1), exactMatches)
gbif_sf$matchingLake[nearEnough1Match] = unlist(nearEnoughTest[nearEnough1Match])

twoPlusMatches = setdiff(which(lengths(nearEnoughTest) > 1), c(nearEnough1Match, exactMatches)) #WHO IS NEAR TWO OR MORE INSTEAD?

#COMPARE ONLY THE LAKES WITHIN 50 M OF EACH POINT TO FIGURE OUT IF THERE'S AN UNAMBGIOUS WINNER.
for(i in twoPlusMatches) {
  nearbyLakes = nearEnoughTest[[i]] #THIS ACKNOWLEDGES nearEnoughTest IS A LIST WITH SUBLISTS OF LAKE ROW NUMBERS OF MATCHES.
  dists = st_distance(gbif_sf[i, ], lakesDB[nearbyLakes, ]) #BY USING THOSE HERE TO SUBSET, WE SPEED UP THE TEST. 
  closestMatch = which(dists == min(dists))

  if(length(closestMatch) == 1) { #ONLY GIVE CREDIT TO UNAMBIGUOUS WINNERS. 
    gbif_sf$matchingLake[i] = nearbyLakes[closestMatch]
  }
}

gbif_sf2 = gbif_sf %>%  #NOW, FILTER OUT ANY NOT ASSIGNED A MATCHING LAKE RECORD.
  filter(!is.na(matchingLake))

lakesDB$matchingLake = 1:nrow(lakesDB) #ADD THE KEY COLUMN HERE AS WELL. 
lakesJoin = lakesDB %>% 
  st_drop_geometry() #DROP AS NO LONGER NEEDED AND CAN THUS AVOID A SPATIAL JOIN. 

# gbif_joined = sf::st_join(x = gbif_sf, y = lakesDB, 
#                     join = st_is_within_distance, dist = 50) %>% #JOIN TO WATERBODIES W/ BUFFER OF 50M
gbif_joined = left_join(gbif_sf2, lakesJoin, by = "matchingLake") %>% 
  dplyr::filter(!is.na(DOW)) %>% #MUST HAVE JOINED (WOULD RECEIVE A DOW)
  dplyr::select(-matchingLake) %>% 
  sf::st_drop_geometry() %>% #TRANSITION FROM OBSERVATION LOCATION TO WB CENTROID LOCATION FOR MAPPING
  sf::st_as_sf(crs = 26915, coords = c("center_utm", "center_u_1")) %>% 
  sf::st_transform(crs = 4326) %>% 
  dplyr::arrange(DOW, species, year)

#THERE ARE NO NEGATIVE RECORDS KEPT IN GBIF, TO MY UNDERSTANDING (AT LEAST AS I QUERIED IT HERE SO FAR), SO I DON'T NEED TO APPLY NEGATIVE YEAR LOGIC HERE.

gbif_trimmed = gbif_joined %>% 
  dplyr::distinct(DOW, species, year, .keep_all = TRUE) #GET DOWN TO NO MORE THAN ONE RECORD PER YEAR PER TAXON PER WATERBODY.

#FILL IN OTHER COLUMNS THE COMBINED OBJECT WILL NEED. 
gbif_trimmed$source = "Global Biodiversity Information Facility (GBIF)"
gbif_trimmed$connected = FALSE

saveRDS(gbif_trimmed, "inputs/Dynamic/GBIF-current.rds")