# install.packages("OpenStreetMap")
library("OpenStreetMap")
# install.packages("osmdata")
library(osmdata)
library(sf)
library(leaflet)

pub_accesses = read_sf("upstream/UpstreamInputs/shor_waspt3.shp") %>%
  # st_drop_geometry() %>%
  select(DOW = DOWLKNUM) %>%
  filter(!is.na(DOW))

pub_accesses$DOW = paste0(str_sub(pub_accesses$DOW, 1, 6), "00") #ELIMINATE SUBBASINS

pub_accessesT = pub_accesses %>%
  distinct(DOW, .keep_all = T) %>% 
  st_transform(crs = 4326)

mn_query <- getbb("Minnesota", format_out = "sf_polygon") %>%
  opq(timeout = 60) %>%  # Increase timeout to 60s for a whole state
  add_osm_feature(key = "leisure", value = "slipway")

# 2. Execute the query and return as sf (simple features) objects
mn_slipways <- osmdata_sf(mn_query)

# 3. Inspect the results
# Slipways are usually mapped as points or lines
slipway_points <- mn_slipways$osm_points
truePoints = subset(slipway_points, !is.na(leisure))

slipway_lines <- mn_slipways$osm_lines
trueLines = subset(slipway_lines, !is.na(leisure))

test2 = st_intersection(st_transform(truePoints, crs = 4326), MN)
test3 = st_intersection(st_transform(trueLines, crs = 4326), MN)

ggplot() + 
  geom_sf(data=pub_accessesT, fill = "red", alpha = 0.5, color = "red", size = 2) + 
  geom_sf(data=bind_rows(test2, test3), fill = "blue", alpha = 0.5, color = "blue", size = 2)

leaflet() %>% 
  addTiles() %>% 
  addCircleMarkers(data = pub_accessesT %>% st_transform(crs = 4326),radius = 15, stroke = F, fillColor = "red", fillOpacity = 0.5
                   ) %>% 
  addCircleMarkers(data = test2 %>% st_transform(crs = 4326),radius = 15, stroke = F, fillColor = "blue", fillOpacity = 0.5
  ) %>%
  leaflet::addPolylines(data = test3 %>% st_transform(crs = 4326), weight = 15, color = "blue", opacity = 0.5)

not2 = which(lengths(st_is_within_distance(test2, c(pub_accessesT$geometry, test3$geometry), 1000)) > 0)
not3 = which(lengths(st_is_within_distance(test3, c(pub_accessesT$geometry, test2$geometry), 1000)) > 0)

leaflet() %>% 
  addTiles() %>% 
  addCircleMarkers(data = pub_accessesT %>% st_transform(crs = 4326),radius = 15, stroke = F, fillColor = "red", fillOpacity = 0.5
  ) %>% 
  addCircleMarkers(data = test2[-not2,] %>% st_transform(crs = 4326),radius = 15, stroke = F, fillColor = "blue", fillOpacity = 0.5
  ) %>%
  leaflet::addPolylines(data = test3[-not3,] %>% st_transform(crs = 4326), weight = 15, color = "blue", opacity = 0.5)

OSM_slipways = bind_rows(test2, test3) 

OSM_slipways$lakeMatch = NA

exactTest = st_intersects(OSM_slipways, lakesDB)
exactMatch = which(lengths(exactTest) == 1)
OSM_slipways$lakeMatch[exactMatch] = exactTest[exactMatch]

nearMatches = st_is_within_distance(OSM_slipways, lakesDB, dist = 150)
only1NearMatch = setdiff(which(lengths(nearMatches) == 1), exactMatch)
OSM_slipways$lakeMatch[only1NearMatch] = nearMatches[only1NearMatch]

nonMatches = setdiff(1:nrow(OSM_slipways), c(exactMatch, only1NearMatch))

for(i in nonMatches) {

 if(length(nearMatches[[i]]) > 0) {
 dists = st_distance(OSM_slipways[i,], lakesDB[nearMatches[[i]],])
 winner = which(dists == min(dists))
 OSM_slipways$lakeMatch[i] = nearMatches[[i]][winner]
 } else {
   OSM_slipways$lakeMatch[i] = NA_integer_
 }
}

OSM_slipways2 = OSM_slipways %>% 
  filter(!is.na(lakeMatch)) %>% 
  mutate(lakeMatch = as.numeric(lakeMatch))

OSM_slipways3 = left_join(OSM_slipways2, lakesDB %>% st_drop_geometry() %>% mutate(lakeMatch = row_number())) %>% 
  filter(!is.na(DOW))

newDOWs = OSM_slipways3$DOW %>% unique() %>% setdiff(pub_accessesT$DOW)

OSM_new = OSM_slipways3 %>% 
  filter(DOW %in% newDOWs)

# test3 = test2 %>% 
#   select(name, access, description, )