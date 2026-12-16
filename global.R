# LOADING LIBRARIES -----------------------------------------------

library(shiny) #ESSENTIAL.
library(dplyr) #DATA MANIPULATION.
library(stringr) #STRING MANIPULATION.
library(shinyjs) #COMMON JAVASCRIPT OPERATIONS.
library(waiter) #WAITERS, SPINNERS, AND PRELOADERS.
library(shinydisconnect) #CUSTOM DISCONNECT SCREEN.
library(viridis) #COLORBLIND-FRIENDLY PALETTES
library(shinyWidgets) #FOR IMPROVED INPUTS. 
library(plotly) #PLOTLY GRAPHS
library(sf) #WORKING W/ SPATIAL DATA FOR MAPS (IF USING LEAFLET)
library(leaflet) #LEAFLET MAPS
library(lubridate) #WORKING WITH DATES
library(httr) #THESE FOUR, FOR READING IN AND PROCESSING THE IWL.
library(readr)
library(readxl)
library(knitr)
library(htmlwidgets) #FOR SAVEWIDGET
library(jsonlite) #FOR LOADING JSON FILES
library(htmltools) #FOR SHINYTUTORIAL

# GLOBAL OPTIONS ------------------------------------------

# LOAD MODULES ----------------------------------------------------

source("Rcode/Modules/tutorialModule.R")

# CONVENIENCE FUNCTIONS --------------------------------

source("Rcode/Scripts/shinyConvenienceFunctions.R")

make_infest_graph = function(currDF, pal2use) { #CURRDF HERE IS ALREADY SUMMARIZED
  
  currDF = dplyr::ungroup(currDF)
  currDF = dplyr::arrange(currDF, species, year)
  
  currDF$tooltip_text = paste0(
    "Year: ", currDF$year, "<br>",
    "Taxon: ", currDF$species, "<br>",
    "# new infestations: ", currDF$n
  )
  
  currDF = currDF %>% 
    mutate(.by = species,
           shapes = sample(c("circle", "square", "cross", "hexagon", "diamond", "star-triangle-up"), 
                         size = 1))

  plot_ly(
    data = currDF,
    y = ~n, 
    x = ~year,
    color = ~species,
    colors = pal2use,
    name = ~stringr::str_to_sentence(as.character(species)),
    type = "scatter",
    mode = "lines+markers",
    hoverinfo = "text",
    text = ~tooltip_text,
    symbol = I(currDF$shapes),
    marker = list(size = 10)
  ) %>%
    layout(paper_bgcolor = 'white', 
           plot_bgcolor = 'white',
           xaxis = list(title = "<b>Year</b>",
                        gridcolor = 'lightgrey', 
                        linecolor = "black", 
                        linewidth = 2, 
                        tickfont = list(family = "Open Sans", color='black', size = 14),
                        titlefont = list(family = "Open Sans", color="black", size = 18),
                        fixedrange = FALSE), 
           yaxis = list(title = "New confirmed infestations", 
                        linecolor = "black", 
                        linewidth = 2, 
                        tickfont = list(family = "Open Sans", color='black', size = 14),
                        fixedrange = TRUE
           )) 

}

make_tooltip = function(tooltipText, 
                        tooltipIcon = "question-circle", 
                        pos = "auto", 
                        tooltipLabel = "") {
  
  tags$p(
    class = "inline-tooltips",
    tooltipLabel,
    tags$span(
      icon(tooltipIcon),
      tabindex = "0",
      role = "button",
      `aria-label` = if(nzchar(tooltipLabel)) tooltipLabel else "More information",
      `data-toggle` = "popover",
      `data-trigger` = "click",
      `data-html` = "true",
      onclick = "event.preventDefault()",
      onkeydown = "if(event.key === 'Enter' || event.key === ' ') { event.preventDefault(); this.click(); }",
      `data-placement` = pos, # options: top, bottom, left, right, auto
      `data-content` = as.character(tooltipText)
    )
  )
  
}
 

# FUNCTION FROM CODEX THAT CREATES THE FORMULA SHOWN IN THE TOOLTIP FOR THE SATURATION CALCULATION.
make_saturation_caption = function(byArea = FALSE) {
  tags$figcaption(
    if(byArea) "Approx. % of MN waterbody area invaded." else "Approx. % of MN waterbodies invaded.",
    make_tooltip(
      pos = "bottom",
      tooltipText = tagList(
        tags$p("Estimated invasion saturation (%):"),
        if(byArea) {
          tags$p("\\[\\widehat{S}_A = 100 \\times \\frac{(I_A / p_d)\\,(1 - p_e)}{A \\, T \\, p_h}\\]")
        } else {
          tags$p("\\[\\widehat{S} = 100 \\times \\frac{(I / p_d)\\,(1 - p_e)}{W \\, T \\, p_h}\\]")
        },
        tags$ul(
          tags$li(tags$strong(if(byArea) "\\(I_A\\): " else "\\(I\\): "),
                  if(byArea) "Total areas of waterbodies with documented invasions, each multiplied by the number of invaders documented." else "Numbers of waterbodies with documented invasions multiplied by the number of invaders documented at each."),
          tags$li(tags$strong(if(byArea) "\\(A\\): " else "\\(W\\): "),
                  if(byArea) "Total area of all waterbodies that meet your selections." else "Total number of waterbodies that meet your selections."),
          tags$li(tags$strong("\\(T\\): "), "Total number of invaders that meet your selections."),
          tags$li(tags$strong("\\(p_d\\): "), "Fraction of true infestations that have been successfully documented (your percentage divided by 100)."),
          tags$li(tags$strong("\\(p_e\\): "), "Fraction of past documented infestations assumed to be gone/extirpated (your percentage divided by 100)."),
          tags$li(tags$strong("\\(p_h\\): "), "Fraction of lakes/area actually inhabitable (your percentage divided by 100).")
        ),
        if(byArea) tags$p("In area mode, the gone fraction is also assumed to apply to invaded area."),
        if(byArea) tags$p("Note: Lake Superior is excluded from both area totals due to its disproportionate size.")
      )
    )
  )
}

# LOAD NECESSARY INPUTS -------------------------------------------

## BASIC INPUTS -------------------------------------------

# STATE OUTLINE
MN = readRDS("inputs/Static/MN") 

#DEFINITIVE LIST OF INVASIVES
allInvasivesList = read.csv("inputs/Static/invasives_list_revised_2026_v2.csv")

### LAKES DATABASE -------------------------------------------

# OBJECT CONTAINING LAKE POLYGONS, DOWS, COUNTIES, WB_NAMES, CENTROIDS, AND ACREAGE.
# polys = read_sf("H:\\Shared drives\\MAISRC\\Quantification, Data, and Computation\\Projects\\Hansen lab EWM SDM Project\\Hansen EWM Viz\\data\\dnr_hydro_features_all.shp")


#I CHOSE TO BE PRETTY LOOSE IN MY KEEPING OF SELECT WATERBODY TYPES SO THAT WE INCLUDE THINGS WITH A MORE TERRESTRIAL BENT AND ALSO SO THAT THE USER CAN BE THE ONE TO DETERMINE HOW THEY WANT TO FILTER THESE BY, IF AT ALL. 
# polys2 = polys %>%
#   filter(!is.na(dowlknum), outside_mn != "Y") %>% #IRRELEVANT FOR OUR PURPOSES
#   rename(DOW = dowlknum) %>%
#   filter(wb_class %in% c("Lake or Pond", "Wetland", "Intermittent Water", "Riverine polygon", "Reservoir",   "Artificial Basin")) %>% 
#   select(DOW, geometry, COUNTY = cty_name, LAKE_NAME = map_label, center_utm, center_u_1, LAKE_SIZE = acres, wb_class) %>%
#   st_simplify(preserveTopology = TRUE,
#               dTolerance = 50) %>%
#   st_transform(crs = 4326) %>%
#   st_make_valid() #MAKE SURE ALL THE POLYGON EDGES ARE OK AFTER SIMPLIFICATION
# 
# # #GET RID OF SUBBASINS
# polys2$DOW[str_sub(polys2$DOW, 7, 8) != "00"] = paste0(str_sub(polys2$DOW[str_sub(polys2$DOW, 7, 8) != "00"], 1, 6), "00")
# 
# #THERE IS ONE ERRANT VALUE IN THE LAKE CENTROID DATA FOR GULL LAKE IN CASS COUNTY.
# polys2$center_utm[polys2$DOW == "11030500"] = 396218 #THIS, FROM CODEX, SHOULD FIX IT.
# 
# #SOME DOWS HAVE NO NAMES
# polys2$LAKE_NAME[is.na(polys2$LAKE_NAME)] = "Unnamed"
# 
# 
# #NOW, COLLAPSE TO LARGEST POLYGON FOR EACH DOW SO AS TO NOT GET DUPLICATES.
# polys3 = polys2 %>%
#   filter(LAKE_SIZE == max(LAKE_SIZE), .by = "DOW") %>%
#   distinct(DOW, .keep_all = TRUE) #THE ABOVE DOESN'T QUITE ELIMINATE EVERY DUPE, SO THIS CLEANS UP THE REST.

# saveRDS(polys3, "inputs/Static/allMNlakepolygons.rds")

#MORE COMPLEX VERSION FOR JOINING IN NON-MN DATABASES
lakesDB = readRDS("inputs/Static/allMNlakepolygons.rds")

#A SIMPLER VERSION FOR IWL AND PI CHARTER JOINING THAT DOESN'T HAVE POLYGON GEOMETRIES OR DUPLICATE DOWS, HAS NO ERRANT CENTROID DATA, AND HAS CENTROID GEOMETRIES.

# lakesDBsimple = lakesDB %>%
#   st_drop_geometry() %>%
#   distinct(DOW, .keep_all = TRUE)
# 
# lakesDBsimple = st_as_sf(lakesDBsimple, crs = 26915, coords = c("center_utm", "center_u_1"))
# lakesDBsimple = st_transform(lakesDBsimple, crs = 4326)
# 
#  saveRDS(lakesDBsimple, "inputs/Static/allMNlakecentroids.rds")

lakesDBsimple = readRDS("inputs/Static/allMNlakecentroids.rds")

### LAKES W/ PUBLIC ACCESSES -------------------------------------------

# pub_accesses = read_sf("upstream/UpstreamInputs/shor_waspt3.shp") %>%
#   st_drop_geometry() %>%
#   select(DOW = DOWLKNUM) %>%
#   filter(!is.na(DOW))
# 
# pub_accesses$DOW = paste0(str_sub(pub_accesses$DOW, 1, 6), "00") #ELIMINATE SUBBASINS
# 
# pub_accesses = pub_accesses %>% 
#   distinct(DOW) %>% #ELIMINATE DUPLICATES
#   pull()
# 
# saveRDS(pub_accesses, "inputs/Static/pub_accesses.rds")

pub_accesses = readRDS("inputs/Static/pub_accesses.rds")

## CLEANED, CURRENT IWL -------------------------------------------

#RUN LATEST VERSION OF MNDNR IWL CLEANING CODE FROM MY GITHUB
suppressWarnings(knitr::purl("Rcode/Markdown/MNDNR_IWF_Transformation.qmd", 
                             output = "temp_script.R"))

source("temp_script.R", local = TRUE)

unlink("temp_script.R")

IWL = infestedWaters %>% 
  dplyr::select(DOW, species, connected, year = confirmed_year_inc) %>% 
  dplyr::filter(!is.na(DOW)) %>% #ELIMINATES NON-LAKES.
  dplyr::distinct(DOW, species, connected, year, .keep_all = TRUE) %>%  #ELIMINATE DUPLICATED RECORDS THAT REFLECT SEPARATE SUBBASINS GETTING INFESTED.
  dplyr::filter( #THIS CODE SAYS KEEP ONLY THE CONFIRMED YEARS FOR LAKES AND SPECIES WITH LISTING BOTH DUE TO CONNECTIONS AND NOT DUE TO CONNECTIONS. 
    !connected | !any(!connected), 
    .by = c(DOW, species)
  )

#MATCH THE DNR'S VHS ABBREVIATION TO THE COMMON NAME USED BY THE SPECIES LIST AND NAS.
IWL$species[IWL$species == "VHS"] = "viral hemorrhagic septicemia virus"
IWL$species[IWL$species == "New Zealand mud snail"] = "new zealand mudsnail"

#JOIN CENTROID AND LAKE INFO TO IWL
IWL_sf = left_join(IWL, lakesDBsimple, relationship = "many-to-one", by = "DOW") %>% 
  st_as_sf() #MAINTAIN THE SF STATUS

IWL_sf$source = "MN DNR's Infested Waters List"

#***COMBINE RELATED TAXA
IWL_sf$species[IWL_sf$species == "Eurasian watermilfoil"] = "eurasian or hybrid watermilfoil"
IWL_sf$species = tolower(IWL_sf$species)

## CLEANED, CURRENT PI CHARTER GRAB -------------------------------------------

#LOAD IN PI CHARTER SUPPLEMENTAL FOR AQUATIC PLANTS
piCharterSupp_sf = readRDS("inputs/Dynamic/PI_Charter-current.rds") %>% 
  filter_out(.by = c(DOW, species),
             yearly_status == "negative") %>% 
  select(-yearly_status, -last_neg_year)

IWL_allSources = bind_rows(IWL_sf, piCharterSupp_sf)

## CLEANED NAS DATABASE -------------------------------------------
NAS_file = tempfile(fileext = ".rds")

download.file(
  "https://raw.githubusercontent.com/MAISRC/BtS/main/inputs/Dynamic/NAS-current.rds",
  destfile = NAS_file,
  mode = "wb"
)

NAS_current = readRDS(NAS_file) %>% 
  filter_out(.by = c(DOW, species, geometry), #ALSO NEEDS THE GEOM HERE.
             yearly_status == "negative") %>% 
  select(-yearly_status, -last_neg_year)

unlink(NAS_file)
IWL_allSources = bind_rows(IWL_allSources, NAS_current)

## CLEANED EDDMAPS DATABASE -------------------------------------------
EM_file = tempfile(fileext = ".rds")

download.file(
  "https://raw.githubusercontent.com/MAISRC/BtS/main/inputs/Dynamic/EDDMapS-current.rds",
  destfile = EM_file,
  mode = "wb"
)

EM_current = readRDS(EM_file) %>% 
  filter_out(.by = c(DOW, species, geometry), #ALSO NEEDS THE GEOM HERE.
             yearly_status == "negative") %>% 
  select(-yearly_status, -last_neg_year)

unlink(EM_file)
IWL_allSources = bind_rows(IWL_allSources, EM_current)

## CLEANED GBIF DATABASE -------------------------------------------
GBIF_file = tempfile(fileext = ".rds")

download.file(
  "https://raw.githubusercontent.com/MAISRC/BtS/main/inputs/Dynamic/GBIF-current.rds",
  destfile = GBIF_file,
  mode = "wb"
)

GBIF_current = readRDS(GBIF_file) 

unlink(GBIF_file)
IWL_allSources = bind_rows(IWL_allSources, GBIF_current)

## CLEANED LAKEFINDER FISH SURVEY DATABASE -------------------------------------------
LF_file = tempfile(fileext = ".rds")

download.file(
  "https://raw.githubusercontent.com/MAISRC/BtS/main/inputs/Dynamic/LakeFinder.rds",
  destfile = LF_file,
  mode = "wb"
)

LF_current = readRDS(LF_file) 

unlink(LF_file)
IWL_allSources = bind_rows(IWL_allSources, LF_current)

# LOAD EFFORT MEASURES DATA SETS ------------------------------------------

## MN DNR INSPECTION RECORDS -------------------------------------------

MN_inspects = read.csv("inputs/MadeUpstream/MN_AIS_inspections_1993_2025.csv") %>% 
  select(year, reported_inspections, dnr_program_inspections, partner_inspections)

## MN DNR MANAGEMENT/CONTROL EXPENDITURES -------------------------------------------

manag_expend = read_excel("inputs/MadeUpstream/AIS management and control spending FY1993-FY2025.xlsx", sheet = "Annual spending")

## LCCMR AIS GRANTS -------------------------------------------

lccmr_funds = read_excel(sheet = "AIS awards", "inputs/MadeUpstream/lccmr_ais_awards_1991_2025.xlsx") %>% 
  summarize(.by = `Appropriation year`,
            total_money = sum(`Award (FY2026 USD)`),
            total_awards = n())

## EDDMAPS RECORDS -------------------------------------------

em_reports = readRDS("inputs/Dynamic/EDDMapS-reports.rds")

# PRE-BAKE GLOBAL OBJECTS -----------------------------

#SPECIES TO BE OPTIONALLY EXCLUDED DUE TO RARITY
rares = IWL_allSources %>% 
  st_drop_geometry() %>% 
  distinct(DOW, species, .keep_all = TRUE) %>%  #YOU JUST NEED ONE SPECIES/DOW PAIRING FOR THIS, IRRESPECTIVE OF YEAR.
  summarize(n = n(), .by = species) %>% 
  arrange(desc(n))

#COLOR PALETTES FOR THE NEW INFESTATIONS OVER TIME GRAPH
spp_pal_all = sample(viridis(
  n = length(unique(IWL_allSources$species)) + 1,
  option = "viridis"
))

names(spp_pal_all) = c(unique(IWL_allSources$species), "All")

spp_pal_one = sample(viridis(
  n = length(unique(IWL_allSources$species)),
  option = "viridis"
))

names(spp_pal_one) = unique(IWL_allSources$species)

#STARTING SPECIES CHOICES
taxa2pick = sort(unique(IWL_allSources$species))
names(taxa2pick) = stringr::str_to_sentence(taxa2pick) #NICER NAMES

#REMOVE SOME PROBLEMATIC TAXA TO START.
speciesExcludedOnStart = c("Narrow-leaved or hybrid cattail", "Nonnative common reed", "Purple loosestrife", "Yellow iris") #MUST BE CAPITALIZED HERE! 
names(taxa2pick)[names(taxa2pick) %in% speciesExcludedOnStart] =
  paste0("*", names(taxa2pick)[names(taxa2pick) %in% speciesExcludedOnStart])


## EXTIRPATIONS FROM DNR ---------------------------------------------------

#DNR DOES HAVE A SMALL NUMBER OF INFESTATIONS THEY'VE DOCUMENTED THAT WE CAN USE TO RESET A FEW:
extirps = data.frame(
  DOW = c("02001400", "77015000", "27001400", "27009500"),
  species = c("flowering rush", "eurasian or hybrid watermilfoil", "brazilian waterweed", "eurasian or hybrid watermilfoil"),
  year = c(1968, 1994, 2007, 1998)
)

for(r in 1:nrow(extirps)) {
  IWL_allSources = IWL_allSources %>%
    filter_out(DOW == extirps$DOW[r] &
                 species == extirps$species[r] &
                 year <= extirps$year[r])
}


## STARTING DF -------------------------------------------------------------
#EFFECTS OPINIONATED STARTING CONDITIONS SET BY ME
excludeRaresStart = 10
excludeConnectionsStart = TRUE
startingAcreFilter = 10
startingRecency = min(IWL_allSources$year, na.rm=T) - 1
endingRecency = max(IWL_allSources$year, na.rm=T) - 1
startingKnown = 60
startingHabitability = 50
startingCounties = sort(unique(IWL_allSources$COUNTY))
startingWBTypes = c("Lake or Pond", "Reservoir", "Riverine polygon", "Wetland")
speciesExcludedOnStart = tolower(speciesExcludedOnStart) #LOWER CASE FOR PROPER MATCHING ONCE USED FOR FILTERING ABOVE. 

startingDF = IWL_allSources %>% 
  dplyr::filter(
    species %in% rares$species[rares$n >= excludeRaresStart], 
    if(excludeConnectionsStart) { !connected } else { TRUE },
    LAKE_SIZE >= startingAcreFilter,
    wb_class %in% startingWBTypes,
    !species %in% speciesExcludedOnStart,
    year > startingRecency
)


## TUTORIAL INPUT OBJ ---------------------------------------------------------

tutorialsDF = data.frame(
  Els = c("", "#infest_map", "#map_download_div", "#reporting_div",
          "#scope_filtering_div", "#infest_graph_div", "#saturation_fig_div", "#prevention_actions_div", "#purpose_button", "#referral_link"),
  infoDirs = c("none", "top", "right", "bottom", "top", "top", "left", "top", "bottom", "top"),
  infoText = c(
  "Welcome to \"Beating The Spread\" (BtS for short), powered by the Minnesota Aquatic Invasive Species Research Center (MAISRC) at the University of Minnesota! Let's show you around. (Heads up: Don't resize the screen during the tutorial!)",
  "BtS's #1 goal is to pull together data from many (six, at time of writing) sources to assemble as complete a picture of Minnesota's current AIS invasion status as possible. This map shows which waterbodies may currently be invaded, according to those data. The map can be panned and zoomed, and its points can be hovered for more info.",
  "Note: All the graphs and data in BtS are downloadable with the click of a button! Look for links like these throughout the app!",
  "If you know of any invasions that aren't being shown, it's possible they haven't been reported yet. If that's the case, we encourage you to report them! Similarly, if you have information to suggest an invasion shown is no longer occurring, report that too! BtS's #2 goal is to enlist everyone's help in ensuring an accurate picture of Minnesota's current AIS invasion status.",
  "Of course, even just compiling all these data to show them to you requires making many assumptions, including what waterbodies to consider, what invaders to include, what sources to pull from, etc. The app starts with default settings in place, but you can customize all its assumptions in this section.",
  "BtS's #3 goal is to help you visualize the data it's compiled in informative ways. In this section, you can explore how the rate of new AIS invasions has changed over the years (as a function of your assumptions)...",
  "...and, in this section, you can explore how close to \"fully invaded\" Minnesota's waterbodies are (also as a function of your assumptions).",
  "This last section's still a work in progress! It shows some measures of how Minnesota has invested our state's time, money, and personnel over the years towards preventing and managing AIS. Watch this space as we continue to compile data!",
  "That's the quick version--to learn more, check out this section; we explain our motivations for building BtS in more detail here!",
  "If you have questions or concerns, don't hesitate to reach out to Dr. Bajcz, the app's developer/maintainer!"
  ),
  continueLabs = c(rep("Continue", 9), "End")
)

beforeList = list(
  function(session, state) {
    state$tutorial_start(rnorm(1))
  },
  NULL,
  NULL,
  NULL,
  NULL,
  NULL,
  NULL,
  NULL,
  NULL,
  NULL
)