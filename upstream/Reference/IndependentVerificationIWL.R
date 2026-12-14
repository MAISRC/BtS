possibleCorrob = IWL_allSources %>% 
  filter(.by = c(DOW, species),
         any(connected == TRUE) & any(connected == FALSE) &
           sum(source == "MN DNR's Infested Waters List") < 2) %>% 
  arrange(DOW, species, year, desc(connected)) %>% 
  select(DOW, species, year, COUNTY, LAKE_NAME, source) %>% 
  st_drop_geometry()

write.csv(possibleCorrob, "upstream/Reference/PossibleIndependentConfirmations_IWL.csv", row.names = F)
