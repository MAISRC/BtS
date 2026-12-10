#IT'S USEFUL TO WRAP EVERYTHING IN THE UI IN A FLUIDPAGE BECAUSE FLUIDPAGE CAN HANDLE BEING STUFFED FULL OF SHINY ADMINISTRATIVE CODE, WHEREAS OTHER UI ELEMENTS LIKE NAVBARPAGE DOESN'T LIKE THEM. 
ui = fluidPage(
  id = "whole_page",
  
  title = "Beating the Spread", #THIS IS THE TEXT THAT'LL GO IN THE BROWSER TAB FOR YOUR USER WHEN YOUR APP IS OPEN.
  
  tags$html(lang = "en"), #SET THE PAGE LANGUAGE TO ENGLISH FOR SCREEN READERS. MUST BE DONE AS "HIGH" IN THE APP STRUCTURE AS POSSIBLE!
  
# LOAD IN OUTSIDE FILES -----------------------------------------
  
  #LOAD IN OUR STYLE SHEET.
 tags$head(
    tags$link(
    rel = "stylesheet", 
    type = "text/css",
    href = "BtSCSS.css" #OR WHATEVER YOU RENAME THIS FILE TO.
  ),
  

# LOAD IN JS SCRIPTS ----------------------------

  #LOAD IN GOOGLE ANALYTICS SCRIPT, IF USING.
    shiny::tags$script(
      src = "https://www.googletagmanager.com/gtag/js?id=G-xxxxx", #YOU WILL NEED TO GET ONE OF THESE G-TAGS FROM GOOGLE ANALYTICS
      async = ""
    ),

    shiny::tags$script(
      src = "js/googleanalytics.js" #PLACE THE G-TAG IN THE CODE PROVIDED HERE ALSO.
    ),
  
  #LOAD CUSTOM SCRIPT THAT PREVENTS USERS FROM INPUTTING NEGATIVES OR ES INTO NUMERIC INPUTS (DISABLE IF NOT APPLICABLE.)
    tags$script(
      src = "js/numInputsPreventNegsE.js"
    ),

#UPON DISCONNECT, ENSURE THAT FOCUS SHIFTS TO THE CUSTOM DISCONNECT MESSAGE AND THAT TEXT IS INSERTED INTO THE REFRESH LINK.
tags$script(
  src = "js/shiftFocusOnDisconnect.js"
),

#GENERATE A FUNCTION THAT ALLOWS JS AND SHINY TO SEND MESSAGES TO THE ARIA LIVE REPORTING REGION TO BE REPORTED TO SCREEN-READER USERS.
tags$script(
  src = "js/shinyLiveReportingRegion.js"
),

#THIS SCRIPT ENSURES THAT EVERY TIME THE LEAFLET MAP GETS REBORN ON THIS PAGE, IT GETS ARIA-HIDDEN AND LOSES KEYBOARD NAV.
tags$script(HTML("
  function scrubLeafletAccessibility() {
    var tries = 0;
    var maxTries = 20;

    var interval = setInterval(function() {
      var mapContainer = document.getElementById('infest_map');
      if (!mapContainer) {
        tries++;
        if (tries >= maxTries) clearInterval(interval);
        return;
      }

      // Confirm map is rendered enough to modify
      var leafletSVG = mapContainer.querySelector('svg.leaflet-zoom-animated');

      if (leafletSVG || tries >= maxTries) {
        // Remove ARIA and tabindex from container
        mapContainer.setAttribute('aria-hidden', 'true');
        mapContainer.setAttribute('tabindex', '-1');
        mapContainer.removeAttribute('aria-live');

        // Remove all tabbable children (zoom buttons, links, etc.)
        var focusables = mapContainer.querySelectorAll('a, button, [tabindex]');
        focusables.forEach(function(el) {
          el.setAttribute('tabindex', '-1');
          el.setAttribute('aria-hidden', 'true');
        });

        clearInterval(interval);
      }

      tries++;
    }, 300);
  }

  // Run once Shiny has booted
  document.addEventListener('DOMContentLoaded', function() {
    // Also re-run if map is re-rendered (optional hook if dynamic)
    Shiny.addCustomMessageHandler('scrubLeafletMap', function(msg) {
      scrubLeafletAccessibility();
    });

    // Run it now (initial map load)
    scrubLeafletAccessibility();
  });
")),
         
#THIS SCRIPT ENABLES BOOTSTRAP-STYLE ON-CLICK TOOLTIPS. THESE REBIND THRU SHINY WHEN THEY OPEN AND DEBIND WHEN HTYE CLOSE, ALLOWING SHINY ELEMENTS TO GAIN INTERACTABILITY WITHIN THEM AS THEY OPEN.
tags$script(HTML("
      $(function () {
        // Delegate initialization so popovers in renderUI captions work too.
        $('body').popover({selector: '[data-toggle=\"popover\"]', container: 'body'});
      });

      $(document).on('shown.bs.popover', '[data-toggle=\"popover\"]', function () {
        var popover = document.getElementById(this.getAttribute('aria-describedby'));
        if (!popover) return;

        // Bootstrap inserts the content after Shiny's initial binding pass.
        Shiny.bindAll(popover);
        if (window.MathJax) MathJax.Hub.Queue(['Typeset', MathJax.Hub, popover]);
      });

      $(document).on('hide.bs.popover', '[data-toggle=\"popover\"]', function () {
        var popover = document.getElementById(this.getAttribute('aria-describedby'));
        if (popover) Shiny.unbindAll(popover);
      });

      // Remove the old body-level popover before Shiny replaces its caption.
      $(document).on('shiny:value', '#saturation_caption', function () {
        $(this).find('[data-toggle=\"popover\"]').popover('destroy');
      });
    "))         
),

# ### ENABLING OPTIONAL FUNCTIONALITY ### ------------------------------------------

#SOME SHINY-AFFILIATED PACKAGES NEED TO HAVE THEIR FEATURES "ENABLED" IN THE UI. I PUT THOSE FUNCTION CALLS HERE. COMMENT OUT OR DELETE IF THE ASSOCIATED PACKAGES AREN'T BEING USED.

waiter::useWaiter(), #NECESSARY TO TURN ON THE WAITER PACKAGE'S FEATURES.
shinyjs::useShinyjs(), #ENABLE SHINYJS
withMathJax(), #TYPESET EQUATIONS WHEN A CALCULATION POPOVER OPENS.


#   ### ADD POLISHING UI ELEMENTS ### -------------------------------------

  #USING THE SHINYDISCONNECT PACKAGE, WE CAN SET A CUSTOM DISCONNECT MESSAGE SO IT'S ABUNDANTLY CLEAR TO USERS THAT THE APP HAS CLOSED (IT'S NOT OBVIOUS OTHERWISE). 
disconnectMessage(text = " ",  #THIS DOESN'T MATTER AS WE'RE GONNA REPLACE IT WITH A JS SCRIPT ANYWAY.
                  refresh = "Refresh the page", 
                  width = "full", 
                  top = "center", 
                  size = 22, 
                  background = "#7a0019", 
                  colour = "white", 
                  refreshColour = "#ffb71e", 
                  css = "z-index: 100000 !important;"),

#USING THE WAITER PACKAGE, WE CAN ADD IN A "PRELOADER WAITER" THAT SITS ON SCREEN WHILE THE APP BOOTS UP, WHICH IS REALLY ONLY NECESSARY IF START-UP TAKES KIND OF A WHILE. 
   waiter::waiter_preloader(html = shiny::tagList(
     waiter::spin_loaders(6), shiny::br(), shiny::br(),
     shiny::HTML("Spreading out..."), #Provides more text so that it doesn't need to go into the alt text.
     shiny::br(), shiny::br(),
     shiny::img(src = "maisrc-white.png", alt = "")
   ), #THIS ALT CAN BE EMPTY--THE TEXT ABOVE CONVEYS ALL NECCESSARY INFO. 
   color = "#7a0019",
   fadeout = 500
),


# ### CORE APP UI ELEMENTS ### --------------------------------------------

## ### HEADER, H1, NAV ### -------------------------------------------------

#THE FIRST ELEMENT OF THE PAGE SHOULD PROBABLY BE A HEADER, IF APPLICABLE. 
tags$header(
    class = "flexthis flexcol width100 justifycenter flexwrap",
    #THE TITLE OF THE APP SHOULD BE IN THE HEADER, AND PROBABLY ALSO BEAR THE H1 TAG.
    h1(tagList(
      img(src = "maisrc-black.png",
          alt = "MAISRC logo.",#THIS ALT SHOULD JUST BE THE TEXT SIGHTED PERSONS WOULD SEE HERE.
          style = "min-width: 320px; max-height: 75px;"),
      img(src = "beating-the-spread.png",
          alt = "Beating the Spread",#THIS ALT SHOULD JUST BE THE TEXT SIGHTED PERSONS WOULD SEE HERE.
          style = "min-width: 320px; max-height: 200px;")
    )
), 
    #IF THERE'S A NAV BAR IN THE HEADER, IT SHOULD BEAR THIS SEMANTIC TAG.
    class = "flexthis flexcol width100 justifycenter flexwrap",
    tags$nav( 
      class = "flexthis flexwrap justifycenter"
   )
),


## ### MAIN CONTENT/MODULES ### --------------------------------------------

tags$main(
  id = "map_main",
  
### PURPOSE DIV ---------------------------------------------------------
actionButton("purpose_button", 
             label = div(h2("What is \"Beating the Spread\" for?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(tags$section(
  id = "purpose_div",
  tags$div(
    id = "purpose_explainer",
  tags$p(HTML("<i>MAISRC is building \"Beating the Spread\" (BtS for short) to try to meet a nested set of needs currently not being met by anything/anyone else:</i>")),
  
  actionButton("purpose_one", 
               label = div(tags$h3("We need as complete a record of what waterbodies are invaded with which AIS as possible")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  shinyjs::hidden(
    div(id = "purpose-sub1",
  tags$h4("Why do we need this? For many reasons, including: "),
  tags$ul(
    tags$li("To know which waterbodies need protection, study, and/or management"),
    tags$li("To accurately account for the status of Minnesota's aquatic invasion and"),
    tags$li("To better align behaviors with waterbody status (e.g., prioritizing monitoring at uninfested waterbodies near infested ones).")
  ),
  tags$h4(HTML("Isn't that what the <a href = 'https://www.dnr.state.mn.us/invasives/ais/infested.html' target = '_blank'>Infested Waters List</a> is?")),
  tags$p("Intentionally, no. The Infested Waters List (IWL) is primarily a legal document rather than a tracking document. BtS supplements the IWL by pulling from additional data sources and adding in species the IWL isn't legally required to track."),
  tags$p("With a more complete record of Minnesota's AIS status, we could address a second need...")
  )),
  
  actionButton("purpose_two", 
               label = div(tags$h3(HTML("We need to know how *incomplete* even our best-available AIS record is"))),
               icon = icon("plus"),
               class = "subsection-buttons"),

  shinyjs::hidden(
    div(id = "purpose-sub2",
  tags$h4("Wait, why?"),
  tags$p(HTML("Sadly, there's 0 chance that every extant invasion has been documented! New invasions could pop up at any time, many stay small and hidden for a long time after they start, and monitoring will always be imperfect. We can't monitor everywhere in every waterbody for every invader at every moment. However, once we've compiled every invasion we <i>do</i> know about, we can...")),
  tags$ul(
          tags$li("More easily identify gaps in AIS reporting and"),
          tags$li("Better direct surveillance towards areas of increased risk.")),
  tags$p(HTML("In fact, one goal of BtS is to <i>support and incentivize more thorough surveillance and reporting of aquatic invasions in the state</i>.")),
  tags$p("A really accurate record of Minnesota's AIS status would allow us to address a third need..."),
    )),
  
  actionButton("purpose_three", 
               label = div(tags$h3("We need to know how rates of new invasions are changing over time")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub3",
  tags$p("Only with a reasonably complete record of Minnesota's invasion status can we ask how that status has evolved through time. Critically, we might wonder: Is the rate of new invasions increasing or decreasing? How quickly? If it's decreasing, what's working? If it's increasing, what do we maybe need to do differently?"),
  tags$p("The possibility that the rate of new invasions in the state could be decreasing relates to another need BtS is designed to serve..."),
    )),
  
  actionButton("purpose_four", 
              label = div(tags$h3("We need to know if the state is becoming \"saturated\" with invaders")),
              icon = icon("plus"),
              class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub4",
  tags$p("Prevention can only work if there's anything left to prevent! If all habitable waterbodies were already invaded by every possible invader, they'd be \"fully invaded\"--no further prevention would have anything left to prevent. With a more complete invasion record, we can more confidently estimate just how close to \"invader saturated\" we might be and thus how much benefit prevention could still have vis-a-vis management or adaptation."),
  tags$p("That relates to the last need BtS is designed to serve...")
    )),
  
  actionButton("purpose_five", 
               label = div(tags$h3("We need to estimate the benefit (if any) of our AIS spread prevention and management")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub5",
        tags$p("To evaluate how effective our anti-AIS efforts to date have been, we need to combine two very different data streams: "),
  tags$ul(
          tags$li(HTML("Measures of <i>outcomes</i> (e.g., how has the rate of new invasions changed?) and")), 
          tags$li(HTML("Measures of our <i>efforts</i> to influence those outcomes (e.g., how many watercraft inspections did we do?)")),
  ),
  tags$p("By compiling as complete a record of outcomes (invasions) as we can, BtS can hopefully enable investigations of the impacts, if any, our AIS prevention and management efforts have had.")
    )),
  tags$p("Across all of BtS's sections, you'll be able to..."),
         tags$ol(
           tags$li("See the best-available record of known invasions we've been able to assemble"),
           tags$li("Report new or previously unreported invasions to help address the AIS reporting gap"),
           tags$li("Examine changes in the rate of invasions over time"),
           tags$li("Predict the current level of invasion saturation in the state and"),
           tags$li("Analyze whether AIS prevention and management may have worked to slow the spread of new invasions.")
         ),
  tags$p(HTML("You'll also be able to consider the (many!) assumptions we must grapple with to even ask these questions! Indeed, another goal of BtS is <i>to ensure we're all having the same conversation using the same assumptions and terminology</i>. Or, at least, to appreciate that the answers we get may depend on the specific assumptions we make."))
  )
)),
br(),
  
### INFESTATION MAP DIV ---------------------------------------------------------

actionButton("infest_map_button", 
             label = div(h2("Which invaders have been documented at which waterbodies?")),
             icon = icon("minus"),
             class = "section-buttons",
             `aria-expanded` = "true"),
tags$section(
  id = "infest_map_div",
  
  #### INFESTATION MAP ---------------------------------------------------------
  tags$figure(
    tags$figcaption(HTML("Map showing waterbodies (points) with credible, documented observations of invaders, given your current filters (see next section). Hover points for more information. <strong>Note: The map shows infestations <em>ever</em> recorded at each waterbody, regardless of when the observation was; it may not reflect <em>current</em> infestation statuses due to under-reporting, extirpations, data-filtering assumptions, etc.</strong>")),
    downloadButton("download_map_records", 
                   label = HTML("Download the data as CSV."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    br(),
    downloadButton("map_HTML_download", 
                   label = HTML("Download the map as HTML."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    leafletOutput("infest_map", width = "100%", height = "450px"),
  ),
  tags$h3(HTML("Know of an invasion that's <em>not</em> shown here?")),
  tags$p(HTML("Please report it using the <a href= 'https://www.eddmaps.org/report/index.cfm#' target = '_blank'>EDDMapS submission portal!</a> Doing so helps everyone in the state better understand Minnesota's invasion status. Once confirmed by the Minnesota DNR, your report would show up here within a week."))
),
br(),

### SCOPE FILTERING FIELDSET ---------------------------------------------------------

actionButton("scope_filtering_button", 
             label = div(h2("Which waterbodies and taxa are we considering?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(
  tags$section(
  id = "scope_filtering_div",

  uiOutput("overfiltering_warning"), 
  
tags$fieldset(
  tags$legend("Control which infestations, waterbodies, and invaders are considered throughout the dashboard."),
  
  fluidRow(
    style = "width: 100%;",
    
    column(width = 4, offset = 1, 
           
           pickerInput("infest_spp", 
                       label = div("Invader(s)",
                                   make_tooltip(
                                     tooltipText = tagList(
                                       downloadLink("invasives_list",
                                                    label = "Download a CSV of the taxa MAISRC considers invasive for the purposes of this dashboard."),
                                       tags$span("Our criteria for inclusion were as follows:"),
                                       tags$ul(
                                         tags$li("An established population at a waterbody can be reasonably inferred by even a single credible observation. Observations should not regularly represent visitors, transients, or released organisms that are unlikely to survive."),
                                         tags$li("Once so established, a population is unlikely to disappear without eradication effort, which ought to be considerable."),
                                         tags$li("The taxon can plausibly survive Minnesota winters and reproduce here, via whatever means needed to sustain a population."),
                                         tags$li("The consensus amongst AIS entities in the state is to recognize the taxon as invasive and not merely as non-native."),
                                         tags$li("The taxon would warrant a concomitant response, such as surveillance, prevention, containment, control, or quarantine efforts."),
                                         tags$li("The taxon is an aquatic invader insofar as it is managed as one.")
                                       ),
                                       tags$span("It's not a requirement that the taxon already be documented as present within the state. Also, for simplicity, some taxa, such as narrow-leaf and hybrid cattails, are treated as a single taxon for the purposes of the dashboard even though, from a management perspective, they are often treated very differently."), br(), br(), 
                                       tags$span("*These taxa are considered both aquatic and terrestrial invasive species. Because we limit to only locations designated by the state as waterbodies, our record of them will under-report their prevalence in the state.")
                                     )
                                   )),
                       choices = taxa2pick, #SEE GLOBAL.R
                       selected = unique(startingDF$species), #SEE GLOBAL.R.
                       multiple = TRUE, 
                       options = pickerOptions(actionsBox = TRUE, 
                                               selectedTextFormat = "count > 2",
                                               countSelectedText = "{0} selected"
                       )
           ),
           stripPickerDuplicateTitles("infest_spp"),
           suppressNativeSelectAccessibility("infest_spp"),
           
           pickerInput("infest_ctys", 
                       label = "County(ies)",
                       choices = startingCounties, 
                       selected = startingCounties, 
                       multiple = TRUE, 
                       options = pickerOptions(actionsBox = TRUE, 
                                               selectedTextFormat = "count > 2",
                                               countSelectedText = "{0} selected"
                       )
           ),
           stripPickerDuplicateTitles("infest_ctys"),
           suppressNativeSelectAccessibility("infest_ctys"),
           
           pickerInput("infest_source", 
                       label = div("Source database(s)",
                                   make_tooltip(tooltipText = tagList(
                                  tags$span("Each source BtS pulls from has a different data structure and requires different data-cleaning assumptions. To see how we're filtering the records coming from EDDMapS, NAS, and GBIF, consult the "),
                                  tags$a(href = "https://github.com/MAISRC/BtS/tree/main/Rcode/Scripts", target = "_blank", class = "explainer-links", "update files in this directory"),
                                  tags$span(". Perhaps the biggest assumption we make is that, for those three data sources, a record must fall within 50m of a waterbody's state-assigned spatial polygon to be assigned to that polygon (if there are several polygons within 50m, the closest one wins). 50m is smaller than the margin of GPS measurement error in some cases, but it also seems to prevent over-joining in many instances.")
                                   ))),
                       choices = sort(unique(IWL_allSources$source)), 
                       selected = unique(IWL_allSources$source), 
                       multiple = TRUE, 
                       options = pickerOptions(actionsBox = TRUE, 
                                               selectedTextFormat = "count > 2",
                                               countSelectedText = "{0} selected"
                       )
           ),
           stripPickerDuplicateTitles("infest_source"),
           suppressNativeSelectAccessibility("infest_source"),
           
           pickerInput("wb_types", 
                       label = div("Waterbody types", make_tooltip(tooltipText = tagList(
                         tags$span("The MN DNR designates inland waterbodies into several classifications. We've included all those at all likely to receive aquatic invasive species management. For more details, consult "),
                         tags$a(href = "https://www.dnr.state.mn.us/waters/watermgmt_section/pwpermits/pw_definition.html", target = "_blank", "the statutes governing the definitions of different types of waterbodies.")
                       ))),
                       choices = sort(unique(IWL_allSources$wb_class)), 
                       selected = startingWBTypes, 
                       multiple = TRUE, 
                       options = pickerOptions(actionsBox = TRUE, 
                                               selectedTextFormat = "count > 2",
                                               countSelectedText = "{0} selected"
                       )
           ),
           stripPickerDuplicateTitles("wb_types"),
           suppressNativeSelectAccessibility("wb_types"),
           
    ), #END FIRST COL
    
    column(width = 4, offset = 2, 
  
  sliderInput("infest_years", 
              label = div("Year of first documented establishment",
                          make_tooltip(tooltipText = tagList(
                            tags$span("We define an invader as \"established\" in a waterbody once any credible observation is made at that waterbody (or within 50 meters of its edge) across any of the sources selected, with the year of that first credible observation being what this slider filters by.")))), 
              min = min(IWL_allSources$year, na.rm=T), 
              max = max(IWL_allSources$year, na.rm=T), 
              step = 1, 
              value = c(startingYear, max(IWL_allSources$year, na.rm=T)), #SEE GLOBAL.R FOR STARTINGYEAR VALUE.
              sep = ""
  ),
  
  checkboxInput("exclude_conns", 
                label = div("Exclude records listed due to connections with other waterbodies only.", make_tooltip(tooltipText = tagList(
                  tags$span("Statute states waterbodies connected to infested waterbodies are infested, whether or not this has been independently confirmed (and such confirmations rarely occur)."), 
                  tags$a(href = 'https://www.revisor.mn.gov/statutes/cite/84d.03', target = '_blank', "See the statute for more details."), 
                  tags$span("Only applies to the Infested Waters List.")))), 
                value = excludeConnectionsStart),
  
  numericInput("exclude_small_wbs", 
                label = div(tags$span("Exclude waterbodies < this many acres"), 
                            make_tooltip(tooltipText = tagList(
                              tags$span("Many MAISRC tools assume that only waterbodies of a certain minimum size are of interest in prevention work; 10 acres is a cutoff used on"),
                              tags$a(href = "https://www.aisexplorer.umn.edu/", target = "_blank", "AIS Explorer"),
                              tags$span(", for example. Acreage is as reported in the "),
                              tags$a(target = "_blank", href = "https://gis.data.mn.gov/datasets/minnesota::dnr-hydro-features-all-1/explore?location=46.435000%2C-93.380000%2C6", "MN DNR's hydrography features all data set"),
                              tags$span(", last downloaded on Aug. 4, 2022.")
                            )
                  )
                 ),
              min = 1,
              max = ceiling(max(IWL_allSources$LAKE_SIZE, na.rm = T)), 
              value = as.numeric(startingAcreFilter), 
              step = 1),
  
  checkboxInput("exclude_noaccess", 
                label = div("Exclude waterbodies without public accesses.",
                            make_tooltip(tooltipText = tagList(
                              tags$span("Research by MAISRC has repeatedly indicated that the movement of motorized boats and other boating equipment between waterbodies is the overwhelming cause of new invasions not due to natural waterbody connections. The MN DNR has a "),
                              tags$a(href = "https://gis.data.mn.gov/datasets/minnesota::public-water-access-sites-in-minnesota-1/explore?location=46.435000%2C-93.380000%2C6", target = "_blank", "database of public water access points suitable for motorized boats"),
                              tags$span("that we're using for this filter. In some cases, the waterbody listed for an access is not actually one accessible by boat from that access, e.g., due to the presence of a dam or other obstruction.")
                            ))), 
                value = FALSE),
  
  numericInput("exclude_rares", 
               label = div(tags$span("Exclude taxa < this many documented establishments ever."), 
                           make_tooltip(tooltipText = tagList(
                                                         tags$span("Most taxa thought to be invasive to Minnesota have not even arrived yet. For those that have, some have only recently become established, and others may be found in only a select few waterbodies. Use this toggle to filter those rare taxa out.")
                                                       ))
               ),
               min = 1,
               max = max(rares$n, na.rm=T), 
               value = excludeRaresStart, 
               step = 1)

     ) #END SECOND COL
   ) #END FLUID ROW
  ) #END FIELD SET

 ) #END SCOPE FILTERING DIV
),
br(),

### CHANGE GRAPH DIV ---------------------------------------------------------

actionButton("infest_graph_button", 
             label = div(h2("How have rates of new infestations changed over time?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(
  tags$section(
  id = "infest_graph_div",
  
  #### CHANGE GRAPH ---------------------------------------------------------
  tags$figure(
    tags$figcaption("Line graph showing numbers of new documented cases (y-axis) per year (x-axis) by invader (colors). Hover lines for more info. Double-click legend keys to select single species; single-click to remove species. Click and drag to zoom when zoom feature is selected; double-click to reset."),
    downloadButton("chgovertime_download", 
                   label = HTML("Download current graph as HTML."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    plotlyOutput("infest_graph", width = "100%", height = "500px")
  ) #END FIG
 ) #END GRAPH DIV
),
br(),

### SATURATION DIV ---------------------------------------------------------

actionButton("saturation_button", 
             label = div(h2("How \"invasion saturated\" are Minnesota's waterbodies?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(
  tags$section(
  id = "saturation_div",
  
  #### SATURATION EXPLANATION ---------------------------------------------------------
  tags$section(
    id = "saturation_explainer",
    p("Prevention can only work when there's something left to prevent! What fraction of Minnesota's waterbodies  haven't", em("yet"), "been invaded but remain invadable? Or, said differently, \"How close to fully invaded\" are we?"),
    p("The answer hinges on four factors: "),
    tags$ul(
      tags$li("Which waterbodies, regions, and taxa are we considering? (Here, we'll respect your selections in the earlier filters section)"),
      tags$li("What fraction of waterbodies is actually \"invadable?\""),
      tags$li("Do we know about all invasions, or is there some fraction we don't yet know about? and"),
      tags$li("In theory, at least, invasions may die out or be extirpated. What fraction of invasions that we've documented in the past are no longer present?")
    ),
    p("We know the percentage of waterbodies that are inhabitable is less than 100% and varies by species. Research (Kanankege",
      em("et al."), "2019 (",
      a("see here",
        href = "https://www.researchgate.net/publication/344694872_The_use_of_spatiotemporal_analytical_tools_to_inform_decisions_and_policy_in_One_Health_scenarios",
        target = "_blank",
        rel = "noopener",
        class = "explainer-links"
      ),
      ") and Muthukrishnan",
      em("et al."),
      "2018 (",
      a("see here",
        href = "https://doi.org/10.1016/j.aquabot.2018.08.001",
        target = "_blank",
        rel = "noopener",
        class = "explainer-links"
      ),
      ")) suggests the percentages of lakes inhabitable by zebra mussel, starry stonewort, and Eurasian watermilfoil lie between 30-70%, for example."
    ),
    p(
      "We also know AIS surveillance catches less than 100% of all extant infestations, especially new ones. Because we can only count infestations we know about, estimating the number of infestations we", em("don't"), " know about is important. One older estimate from Wisconsin (Latzka",
      em("et al."),
      "2013 (",
      a("see here",
        href = "https://www.researchgate.net/publication/267290078_How_invaded_are_we_really_Aquatic_invasive_species_occurrence_datasets_under-represent_species_distributions_and_misinform_predictive_models",
        target = "_blank",
        rel = "noopener",
        class = "explainer-links"
      ),
      ")) put the percentage of infestations we don't know about as high as 75%! That'd mean there are 4x as many infestations as have been documented so far; we'd like to think that's not true in Minnesota in the present (especially with a more complete record of the infestations we know about!), but we don't know for sure."
    )
  ),
  fluidRow(
    column(width = 4, offset = 1,
           
  #### SATURATION ASSUMPTIONS ---------------------------------------------------------
  tags$fieldset(
    tags$legend(HTML("Use these toggles to set assumptions about how invadable MN waterbodies are, on average, and how many invasions have been documented. Use selectors elsewhere to control which taxa, regions, and waterbodies are included. <strong>Note: Your selections in the \"Which waterbodies and taxa are we considering?\" section also affect the calculations in this section!</strong>"),
                style = 'display: inline;'),
    numericInput("habitability_selector",
                 label = "% of waterbodies habitable", 
                 value = startingHabitability, #SEE GLOBAL.R
                 min = 0, 
                 max = 100, 
                 step = 1
                 ),
    numericInput("known_selector",
                 label = "% of true infestations documented", 
                 value = startingKnown, #SEE GLOBAL.R
                 min = 0, 
                 max = 100, 
                 step = 1
                 ),
    numericInput("extirp_selector",
                 label = "% of past infestations now gone/extirpated", 
                 value = 0, #LET'S START THIS AT 0 OR ELSE SOMETHING SMALL. 
                 min = 0, 
                 max = 100, 
                 step = 1
    ),
    checkboxInput("saturation_byarea",
                  label = div("Calculate invasion saturation by total waterbody area instead.",
                              make_tooltip(tooltipText = tagList(
                                tags$span("This calculation is a rough and almost certain overestimate. To calculate it, we assume a waterbody invaded by taxon X is fully invaded with X, i.e., all (habitable) area (littoral and otherwise) is invaded. Granted, this is our assumption either way, but it has a disproportionate impact on the result when large waterbodies \"count more\" than small ones. We include it to facilitate exploration of the implications of the fact that, in general, it is disproportionately Minnesota's large waterbodies that are already invaded.")
                              ))), 
                  value = FALSE)
   )
  ), #END COL 1
  column(width = 4, offset = 1,
         
    #### SATURATION ESTIMATE ---------------------------------------------------------
    tags$figure(
      uiOutput("saturation_caption"),
      textOutput("saturation_percentage"),
      textOutput("saturation_context")
    )
  ) #END COL 2
 ), #END FLUID ROW
 fluidRow(
   #### SATURATION OVER TIME GRAPH ---------------------------------------------------------
   tags$figure(
     uiOutput("saturation_figcaption"),
     downloadButton("satovertime_download", 
                    label = HTML("Download current graph as HTML."), 
                    icon = NULL, 
                    class = "link-style-btn", 
                    style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
     plotlyOutput("saturation_overtime")
   )
  )
 )
),

br(), 

### AIS SPREAD PREVENTION AND MANAGEMENT DIV ---------------------------------------------------------

actionButton("prevention_actions_button", 
             label = div(h2("EXPERIMENTAL: What have we done to counter Minnesota's AIS invasion?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
hidden(tags$section(
  id = "prevention_actions_div",
  
  fluidRow(
         pickerInput("effort_meas",
                     label = "Measure of effort", 
                     choices = c("Statewide inspections" = "inspects",
                                 "Statewide Management+Control Dollars" = "manag_money",
                                 "LCCMR AIS Grant Dollars" = "lccmr_money",
                                 "EDDMapS Reports" = "eddmaps_reports"), 
                     selected = "inspects", 
                     multiple = FALSE)
         ),
  
  #### EFFORT OVER TIME GRAPH ---------------------------------------------------------
  fluidRow(
         tags$figure(
           uiOutput("effort_fig_caption"),
    downloadButton("download_effort_records", 
                          label = HTML("Download the data as CSV."), 
                          icon = NULL, 
                          class = "link-style-btn", 
                          style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
           br(),
    downloadButton("effortovertime_download", 
                   label = HTML("Download current graph as HTML."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    plotlyOutput("effort_graph", width = "100%", height = "500px")
  ))
  
)),


hr(),
br(), 

), #END MAIN

## ### FOOTER ### ----------------------------------------------------------

#Insert a footer with links, contact info, funding credits, and current version number.
tags$footer(
HTML("<br>Beating The Spread was created by the Minnesota Aquatic Invasive Species Research Center at the University of Minnesota by <address><a href='mailto:bajcz003@umn.edu'>Dr. Alex Bajcz (bajcz003@umn.edu)</a></address>.<br>
App last updated Dec. 10 2026. Version 0.1.5. MAISRC is committed to FAIR data practices. All code and data are available on the app's <a href='https://github.com/MAISRC/BtS' target='_blank' rel='noopener noreferrer' aria-label='GitHub Profile'>
  <svg height='24' width='24' viewBox='0 0 16 16' fill='currentColor' aria-hidden='true'>
    <path d='M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z'></path>
  </svg>Github Repository.
</a><br>
Funding for this work was provided by the Minnesota Environment and Natural Resources Trust Fund as recommended by the Minnesota Aquatic Invasive Species Research Center and the Legislative-Citizen Commission on Minnesota Resources, and the State of Minnesota.<br><br>"), 
id = "footerText",
style = "min-width: 320px;"
),


# ARIA LIVE REPORTING REGION ----------------------------------------------

#THIS IS A SHINY LIVE REGION THAT IS NOT VISIBLE TO ANYONE BUT IS SCREEN-READER-ENABLED. WHENEVER WE GENERATE A NOTIFICATION, WE CAN TRIGGER A MESSAGE TO GO INTO THIS REGION, WHERE IT'LL THEN BE READ ALOUD TO SCREEN-READER USERS. SEE SHINYLIVEREPORTINGREGION.JS
tags$div(id = "a11y-live-region", 
         `aria-live` = "assertive", 
         `aria-atomic` = "true", 
         class = "sr-only", 
         style = "position: absolute; width: 1px; height: 1px; margin: -1px; border: 0; padding: 0; overflow: hidden; clip: rect(0 0 0 0);")

) #End UI
