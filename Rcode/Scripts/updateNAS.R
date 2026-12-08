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


#JOIN TO KNOWN WBS BY PROXIMITY, THEN ELIMINATE OBSERVATION GEOMETRY AND REPLACE W/ WB CENTROID GEOMETRY. 
init4 = st_join(x = init3, y = lakesDB, 
                     join = st_is_within_distance, dist = 50) %>% 
  filter(!is.na(DOW)) %>%  #MAKE SURE IT JOINS TO SOMETHING.
  st_drop_geometry() %>% 
  st_as_sf(crs = 26915, coords = c("center_utm", "center_u_1")) %>% 
  st_transform(crs = 4326) %>% 
  arrange(DOW, species, year)

#NOW, FILTER BY STATUSES
init4$status[is.na(init4$status)] = "unknown" #FOR CONSISTENCY
init4$status[init4$status == ""] = "unknown" #FOR CONSISTENCY
init4$status[init4$status == "locally established"] = "established"

#AS WITH OTHER SOURCES, WE KEEP THE LAST NEGATIVE RECORD PLUS ALL POSITIVE YEARLY RECORDS AND THEN FILTER TO THE FIRST OF THESE DOWNSTREAM
init5 = init4 %>%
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

init5$source = "Nonindigenous Aquatic Species (NAS) Database"
init5$connected = FALSE
init5$species = tolower(init5$species)

saveRDS(init5, file = "inputs/Dynamic/NAS-current.rds")
