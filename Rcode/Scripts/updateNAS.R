library(dplyr)
library(jsonlite)
library(sf)

BtSInvasivesList = read.csv("inputs/Static/invasives_list_revised_2026_v2.csv", encoding = "UTF-8")
lakesDB = readRDS("inputs/Static/allMNlakepolygons.rds")

init = jsonlite::fromJSON(
  "https://nas.er.usgs.gov/api/v2/occurrence/search?state=MN"
)$results %>%
  dplyr::select(species = scientificName,
                latitude = decimalLatitude,
                longitude = decimalLongitude,
                year, 
                status) 

init2 = init %>% 
  dplyr::filter( #REMOVE INVALID COORDS AND VAGUE SPECIES
    !is.na(latitude), !is.na(longitude), 
    longitude >= -97.22904, longitude <= -89.48923,
    latitude >= 43.49952, latitude <= 49.38436,
    !species %in% c("Dreissena sp.", "Helisoma sp.")) %>% 
  sf::st_as_sf(crs = 4326, coords = c("longitude", "latitude"))

#FILTER TO ONLY TAXA WE CONSIDER INVASIVE
overlaps = intersect(x = init2$species, BtSInvasivesList$scientific)

init3 = init2 %>% 
  filter(species %in% overlaps)

#CONVERT TO COMMON NAMES
sci2common = BtSInvasivesList$common
names(sci2common) = BtSInvasivesList$scientific
init3$species = unname(sci2common[init3$species])


##NEW SECTION--SMARTER SPATIAL JOINING
init3$matchingLake = NA #PRE-ALLOCATE JOINING KEY COLUMN.

exactTest = st_intersects(init3, lakesDB) #WHAT WBS DO THESE RECORDS EXIST IN?
exactMatches = which(lengths(exactTest) == 1) #THESE ONES EXIST IN EXACTLY 1
init3$matchingLake[exactMatches] = unlist(exactTest[exactMatches]) #RECORD THE MATCHING LAKE

nearEnoughTest = st_is_within_distance(init3, lakesDB, dist = 50) #NEXT, SEE WHO'S WITHIN THE BUFFER DISTANCE
nearEnough1Match = setdiff(which(lengths(nearEnoughTest) == 1), exactMatches)
init3$matchingLake[nearEnough1Match] = unlist(nearEnoughTest[nearEnough1Match])

twoPlusMatches = setdiff(which(lengths(nearEnoughTest) > 1), c(nearEnough1Match, exactMatches)) #WHO IS NEAR TWO OR MORE INSTEAD?

#COMPARE ONLY THE LAKES WITHIN 50 M OF EACH POINT TO FIGURE OUT IF THERE'S AN UNAMBGIOUS WINNER.
for(i in twoPlusMatches) {
  nearbyLakes = nearEnoughTest[[i]] #THIS ACKNOWLEDGES nearEnoughTest IS A LIST WITH SUBLISTS OF LAKE ROW NUMBERS OF MATCHES.
  dists = st_distance(init3[i, ], lakesDB[nearbyLakes, ]) #BY USING THOSE HERE TO SUBSET, WE SPEED UP THE TEST. 
  closestMatch = which(dists == min(dists))
  
  if(length(closestMatch) == 1) { #ONLY GIVE CREDIT TO UNAMBIGUOUS WINNERS. 
    init3$matchingLake[i] = nearbyLakes[closestMatch]
  }
}

init4 = init3 %>%  #NOW, FILTER OUT ANY NOT ASSIGNED A MATCHING LAKE RECORD.
  filter(!is.na(matchingLake))

lakesDB$matchingLake = 1:nrow(lakesDB) #ADD THE KEY COLUMN HERE AS WELL. 
lakesJoin = lakesDB %>% 
  st_drop_geometry() #DROP AS NO LONGER NEEDED AND CAN THUS AVOID A SPATIAL JOIN. 

init5 = left_join(init4, lakesJoin, by = "matchingLake") %>% 
  filter(!is.na(DOW)) %>%  #MAKE SURE IT JOINS TO SOMETHING.
  dplyr::select(-matchingLake) %>% 
  st_drop_geometry() %>% 
  st_as_sf(crs = 26915, coords = c("center_utm", "center_u_1")) %>% 
  st_transform(crs = 4326) %>% 
  arrange(DOW, species, year)

#NOW, FILTER BY STATUSES
init5$status[is.na(init5$status)] = "unknown" #FOR CONSISTENCY
init5$status[init5$status == ""] = "unknown" #FOR CONSISTENCY
init5$status[init5$status == "locally established"] = "established"

#AS WITH OTHER SOURCES, WE KEEP THE LAST NEGATIVE RECORD PLUS ALL POSITIVE YEARLY RECORDS AND THEN FILTER TO THE FIRST OF THESE DOWNSTREAM
init6 = init5 %>%
  filter(status != "stocked", !is.na(year)) %>%
  mutate(new_status = case_when(
    status %in% c("collected", "established", "unknown") ~ "positive", #CHANGE--IAN @ NAS SAID TO TREAT UNKNOWNS AS POSITIVES, AS THAT STATUS HAS NOT BEEN CONSISTENTLY USED REALLY EVER.
    status %in% c("failed", "extirpated", "eradicated") ~ "negative",
    TRUE ~ "positive" #JUST IN CASE.
  )) %>%
  mutate(yearly_status = case_when( #TO MATCH ACROSS SOURCES IN TERMINOLOGY.
    any(new_status == "positive") ~ "positive", #UNKNOWNS ARE POSITIVES.
    TRUE ~ "negative",
  ), .by = c(DOW, species, year)) %>%
  mutate(last_neg_year = {
    if(any(yearly_status == "negative")) {
    max(year[yearly_status == "negative"])
    } else { NA }
    }, #TO ALIGN W/ OTHER TERMINOLOGY
         .by = c(DOW, species)) %>% 
  filter_out(yearly_status == "negative" & year < last_neg_year) %>% 
  distinct(DOW, species, year, yearly_status, .keep_all = TRUE) %>% 
  select(-c(status, new_status))

init6$source = "Nonindigenous Aquatic Species (NAS) Database"
init6$connected = FALSE
init6$species = tolower(init6$species)

saveRDS(init6, file = "inputs/Dynamic/NAS-current.rds")
