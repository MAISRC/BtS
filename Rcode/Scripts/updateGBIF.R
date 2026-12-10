library(rgbif)
library(dplyr)
library(sf)

gbif = read.csv("upstream/Admin/InvasiveSpeciesReview2026/invasives_list_revised_2026_v2_gbif_keys.csv")

col_xr = "7ddf754f-d193-4cc9-b351-99906754a03b"

allTaxonKeysV = unique(gbif$accepted_taxon_key[gbif$query_role == "primary"])

MN_GBIF_download = rgbif::occ_download(
  rgbif::pred("gadm", "USA.24_1"),
  rgbif::pred_in("taxonKey", allTaxonKeysV, checklistKey = col_xr),
  rgbif::pred("occurrenceStatus", "DETECTED"),
  checklistKey = col_xr,
  format = "SIMPLE_CSV"
)

rgbif::occ_download_wait(MN_GBIF_download)
MN_GBIF = rgbif::occ_download_import(rgbif::occ_download_get(MN_GBIF_download, overwrite = TRUE, path = "upstream/")) %>% 
  dplyr::select(decimalLatitude, decimalLongitude, year, taxonKey) %>% 
  dplyr::filter(!is.na(year),
                !is.na(decimalLatitude), !is.na(decimalLongitude),
                decimalLongitude >= -97.22904, decimalLongitude <= -89.48923, 
                decimalLatitude >= 43.49952, decimalLatitude <= 49.38436,)

newNames = gbif$common
oldNames = gbif$accepted_taxon_key
names(newNames) = oldNames
MN_GBIF$species = unname(newNames[MN_GBIF$taxonKey])
MN_GBIF$taxonKey = NULL
MN_GBIF$species = tolower(MN_GBIF$species) #FOR PROPER MATCHING.

#CONVERT TO SF ONCE
gbif_sf = MN_GBIF %>% 
  sf::st_as_sf(crs = 4326, coords = c("decimalLongitude", "decimalLatitude"))

lakesDB = readRDS("inputs/Static/allMNlakepolygons.rds") #MATCHING TO POLYGONS

gbif_joined = sf::st_join(x = gbif_sf, y = lakesDB, 
                    join = st_is_within_distance, dist = 50) %>% #JOIN TO WATERBODIES W/ BUFFER OF 50M
  dplyr::filter(!is.na(DOW)) %>% #MUST HAVE JOINED (WOULD RECEIVE A DOW)
  sf::st_drop_geometry() %>% #TRANSITION FROM OBSERVATION LOCATION TO WB CENTROID LOCATION FOR MAPPING
  sf::st_as_sf(crs = 26915, coords = c("center_utm", "center_u_1")) %>% 
  sf::st_transform(crs = 4326) %>% 
  dplyr::arrange(DOW, species, year)

#THERE ARE NO NEGATIVE RECORDS KEPT IN GBIF, TO MY UNDERSTANDING, SO I DON'T NEED TO APPLY NEGATIVE YEAR LOGIC HERE.

gbif_trimmed = gbif_joined %>% 
  dplyr::distinct(DOW, species, year, .keep_all = TRUE)

#FILL IN OTHER COLUMNS THE COMBINED OBJECT WILL NEED. 
gbif_trimmed$source = "Global Biodiversity Information Facility (GBIF)"
gbif_trimmed$connected = FALSE

saveRDS(gbif_trimmed, "inputs/Dynamic/GBIF-current.rds")