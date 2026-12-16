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
  src = paste0(
    "https://www.googletagmanager.com/gtm.js?id=",
    Sys.getenv("gTag")
  ),
  async = ""
),
    shiny::tags$script(
      'window.dataLayer = window.dataLayer || [];
      function gtag(){dataLayer.push(arguments);}
      gtag("js", new Date());'),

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
          style = "min-width: 320px; max-height: 90px;"),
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

  ### TUTORIAL ---------------------------------------------------------
tutorialUI("tutorial_button", "Take a guided tour!"),
br(),
  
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
  tags$p(HTML("<i>\"Beating the Spread\" (BtS for short) aims to meet five needs not fully met by other resources:</i>")),
  
  actionButton("purpose_one", 
               label = div(tags$h3("Need #1: A (mostly) complete record of which waterbodies are invaded")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  shinyjs::hidden(
    div(id = "purpose-sub1",
  tags$h4("Why? For many reasons, including: "),
  tags$ul(
    tags$li("To know which need protection, study, and/or management"),
    tags$li("To accurately describe Minnesota's current aquatic invasion status, and"),
    tags$li("To better align behaviors with that status (e.g., prioritizing monitoring at uninfested waterbodies near infested ones).")
  ),
  tags$h4(HTML("Isn't that what the <a href = 'https://www.dnr.state.mn.us/invasives/ais/infested.html' target = '_blank'>Infested Waters List</a> is?")),
  tags$p("The Infested Waters List (IWL) is primarily a legal document. BtS supplements it by pulling from additional data sources and by tracking species the IWL isn't legally required to document."),
  )),
  
  actionButton("purpose_two", 
               label = div(tags$h3(HTML("Need #2: A sense of how *incomplete* even our best-available record is"))),
               icon = icon("plus"),
               class = "subsection-buttons"),

  shinyjs::hidden(
    div(id = "purpose-sub2",
  tags$h4("Why?"),
  tags$p(HTML("Sadly, there's no chance every invasion has been documented! New invasions can arise at any time and then stay small and hidden for a long time, and monitoring will always be imperfect. We just can't monitor everywhere in every waterbody for every invader at every moment. However, once we've compiled every invasion we <i>do</i> know about, we can...")),
  tags$ul(
          tags$li("More easily identify reporting gaps and"),
          tags$li("Better direct surveillance towards riskier areas.")),
  tags$p(HTML("In fact, one goal of BtS is to <i>facilitate more targeted surveillance and to encourage greater reporting of aquatic invasions</i>.")),
    )),
  
  actionButton("purpose_three", 
               label = div(tags$h3("Need #3: A sense of how rates of new invasions are changing")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub3",
  tags$p("Only with a complete(-ish) record of Minnesota's invasion status can we ask how that status has evolved through time. Critically, we may wonder: Is the rate increasing or decreasing? How quickly? If it's decreasing, what's working? If it's increasing, what do we maybe need to do differently?"),
    )),
  
  actionButton("purpose_four", 
              label = div(tags$h3("Need #4: A sense of whether the state is becoming \"invasion-saturated\"")),
              icon = icon("plus"),
              class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub4",
  tags$p("Prevention can only work if there's anything to prevent! If all possible invaders had already invaded every habitable waterbody, we'd be \"fully invaded\"--prevention wouldn't have anything left to prevent. With a complete invasion record, we can more confidently estimate how close to saturated we are."),
    )),
  
  actionButton("purpose_five", 
               label = div(tags$h3("Need #5: To estimate the benefit of AIS prevention and management")),
               icon = icon("plus"),
               class = "subsection-buttons"),
  
  shinyjs::hidden(
    div(id = "purpose-sub5",
        tags$p("To evaluate how effective anti-AIS efforts to date have been, we need to combine two data streams: "),
  tags$ul(
          tags$li(HTML("Measures of <i>outcomes</i> (e.g., how has the rate of new invasions changed?) and")), 
          tags$li(HTML("Measures of our <i>efforts</i> to influence those outcomes (e.g., how many watercraft inspections did we do?)")),
  ),
  tags$p("By compiling a complete record of outcomes (invasions), BtS can hopefully facilitate analyses of the impacts of AIS prevention and management efforts.")
    )),
  tags$p("Across BtS's sections, you can..."),
         tags$ol(
           tags$li("See our compiled best-available record of known invasions"),
           tags$li("Report new/previously unreported invasions to alleviate any gaps in AIS reporting"),
           tags$li("Examine changes in the rate of invasions"),
           tags$li("Predict the state's current level of invasion saturation and"),
           tags$li("Analyze whether AIS prevention and management have slowed the spread of new invasions.")
         ),
  tags$p(HTML("You'll also be able to consider the (many!) assumptions needed to even ask these questions! In fact, another goal of BtS is <i>to ensure we're having the same conversation about prevention effectiveness, one using the same assumptions and terminology</i>. Or, at least, to appreciate that the answers we get may depend on the assumptions we make!")),
  tags$h3("...what's \"beating the spread\" mean?"),
  tags$p("In sports betting, it's when a favorite wins by more (or an underdog loses by less) than an oddsmaker expects--you can bet on whether or not you think that'll happen. If you didn't know this term before, now you do! Here at MAISRC, we'd like to bet that Minnesota is beating the spread of AIS! (Note: Dr. Bajcz doesn't condone gambling and personally thinks sports betting is a menace to society. He still really likes the pun, though.)")
  )
)),
br(),
  
### INFESTATION MAP DIV ---------------------------------------------------------

actionButton("infest_map_button", 
             label = div(h2("Which invaders have been seen at which waterbodies?")),
             icon = icon("minus"),
             class = "section-buttons",
             `aria-expanded` = "true"),
tags$section(
  id = "infest_map_div",
  
  #### INFESTATION MAP ---------------------------------------------------------
  tags$figure(
    id = "map_figure",
    tags$figcaption(HTML("Waterbodies (points) with documented invader observations, <strong>given current settings (see next section)</strong>. Hover points for more information. <strong>Note: Shows invasions <em>ever</em> recorded, regardless of when; may not reflect <em>current</em> infestation statuses due to under-reporting, extirpations, filtering choices, etc.</strong>")),
    div(
      style = "width: fit-content;",
      id = "map_download_div",
    downloadButton("download_map_records", 
                   label = HTML("Download data (CSV)."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    br(),
    downloadButton("map_HTML_download", 
                   label = HTML("Download map (HTML)."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;")
    ),
    leafletOutput("infest_map", width = "100%", height = "450px"),
  ),
  div(
    id = "reporting_div",
  tags$h3(HTML("Know of invasions <em>not</em> shown?")),
  tags$p(HTML("Report using <a href= 'https://www.eddmaps.org/report/index.cfm#' target = '_blank'>EDDMapS!</a> Doing so helps everyone better understand Minnesota's invasion status. Once confirmed by the MN DNR, your report would appear here within a week.")),
  tags$h3(HTML("Know of a past invasion that died out or was exterminated but is still shown?")),
  tags$p(HTML("Contact <a href = 'mailto:maisrc@umn.edu' target = '_blank'>MAISRC</a> (put \"Beating the Spread\" in the subject line)! We'd like to know more about instances of past-but-not-still-existing invasions."))
  )
),
br(),

### SCOPE FILTERING FIELDSET ---------------------------------------------------------

actionButton("scope_filtering_button", 
             label = div(h2("Which waterbodies/taxa are we considering?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(
  tags$section(
  id = "scope_filtering_div",

  uiOutput("overfiltering_warning"), 
  
tags$fieldset(
  id = "filtering_fieldset",
  tags$legend("Think of this as the dashboard's \"What if?\" area. Here, you can set or change certain assumptions about which reported observations are considered and how. What would happen if..."),
  
  fluidRow(
    style = "width: 100%;",
    
    column(width = 4, offset = 1, 
           
           pickerInput("infest_spp", 
                       label = div(HTML("...we only consider specific <em>invaders</em>?"),
                                   make_tooltip(
                                     tooltipText = tagList(
                                       tags$span("This selector allows you to pick the list of invaders the dashboard will report on. It's hard for even experts to agree on a single list of all AIS relevant to Minnesota. This selector allows you to pick and choose those you care about from all those with 1+ observations in our database. However, it's not a list of all species we'd consider invasive--you can download "),
                                       
                                       
                                       downloadLink("invasives_list",
                                                    label = "that list (CSV) here."),
                                       tags$span("Our inclusion criteria for that list were:"),
                                       tags$ul(
                                         tags$li("An established population at a waterbody can be inferred by a single, credible observation, i.e., observations shouldn't represent visitors, transients, or released organisms unlikely to survive and reproduce."),
                                         tags$li("Once established, a population is unlikely to disappear without human management whose success should be difficult to achieve."),
                                         tags$li("The taxon plausibly survives through winter and/or successfully reproduces in MN."),
                                         tags$li("The consensus amongst MN's AIS-managing entities is that  the taxon is invasive, not merely non-native."),
                                         tags$li("The taxon, if found, would warrant an appropriate response, such as surveillance, prevention, containment, control, or quarantine."),
                                         tags$li("The taxon is an aquatic as opposed to a terrestrial invader insofar as it is managed likw one.")
                                       ),
                                       tags$span("As such, to be considered invasive, a taxon doesn't need to have been reported in the state yet. Also, for simplicity, some taxa, e.g., narrow-leaf and hybrid cattails, are treated as a single taxon even though management efforts may treat them differently."), br(), br(), 
                                       tags$span("*These taxa are considered both aquatic and terrestrial invasives. Because we limit tracking to only locations designated as waterbodies, our record won't include sites assumed to be terrestrial.")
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
                       label = HTML("...we only concern ourselves with specific <em>counties</em>?"),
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
                       label = div(HTML("...we restrict to only records reported in specific <em>sources</em>?"),
                                   make_tooltip(tooltipText = tagList(
                                  tags$span("This selector allows you to indicate which data sources you want to see records from. BtS pulls from several sources to compile as complete a picture of Minnesota's AIS status as possible, each with different data structures and each requiring different data-processing assumptions. To see how we're filtering records from EDDMapS, NAS, and GBIF, consult the "),
                                  tags$a(href = "https://github.com/MAISRC/BtS/tree/main/Rcode/Scripts", target = "_blank", class = "explainer-links", " files here"),
                                  tags$span(". The biggest assumption is that, for those three sources, a record had to fall within 50m of a waterbody's state-assigned polygon to be assigned to it (if there're several polygons within 50m, the closest wins). 50m is smaller than the reported GPS measurement error in some cases but seems to be sufficient to prevent erroneous joins.")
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
                       label = div(HTML("...we only care about certain <em>waterbody types</em>?"), make_tooltip(tooltipText = tagList(
                         tags$span("The MN DNR assigns waterbodies to several classifications. We've included all those we believe might receive AIS management. For details, consult "),
                         tags$a(href = "https://www.dnr.state.mn.us/waters/watermgmt_section/pwpermits/pw_definition.html", target = "_blank", "the statutes governing waterbody definitions. "),
                         tags$span("This selector allows you to select only waterbody classes of interest to you.")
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
  
  # sliderInput("infest_years", 
  #             label = div("Year of first documented observance, given selections",
  #                         make_tooltip(tooltipText = tagList(
  #                           tags$span("We define an invader as \"established\" once any observation is made at a waterbody across any (selected) source; the year of that first observation is what this slider filters by.")))), 
  #             min = min(IWL_allSources$year, na.rm=T), 
  #             max = max(IWL_allSources$year, na.rm=T), 
  #             step = 1, 
  #             value = c(startingYear, max(IWL_allSources$year, na.rm=T)), #SEE GLOBAL.R FOR STARTINGYEAR VALUE.
  #             sep = ""
  # ),
  
  checkboxInput("exclude_conns", 
                label = div(HTML("<strong>...we exclude records from the IWL listed as <em>\"connected waters</em>,\" i.e., connected to other invaded waterbodies</strong>"), make_tooltip(tooltipText = tagList(
                  tags$span("Statute states waterbodies connected to infested waterbodies are infested, regardless of whether that invader has been independently confirmed there (such confirmations are rare and not required). This selector allows these records to be excluded."), 
                  tags$a(href = 'https://www.revisor.mn.gov/statutes/cite/84d.03', target = '_blank', "See the statute for details."), 
                  tags$span("Only applies IWL records.")))), 
                value = excludeConnectionsStart),
  
  numericInput("exclude_small_wbs", 
                label = div(tags$span(HTML("...we exclude waterbodies < this many <em>acres in size</em>")), 
                            make_tooltip(tooltipText = tagList(
                              tags$span("This selector allows you to filter to waterbodies of a certain minimum size. Many MAISRC tools assume only waterbodies of a certain size are of interest because of how likely they are to see non-local motorized boat traffic; 10 acres is a cutoff used on"),
                              tags$a(href = "https://www.aisexplorer.umn.edu/", target = "_blank", "AIS Explorer", class = "explainer-links"),
                              tags$span(", for example. Acreage data comes from the "),
                              tags$a(target = "_blank", href = "https://gis.data.mn.gov/datasets/minnesota::dnr-hydro-features-all-1/explore?location=46.435000%2C-93.380000%2C6", "MN DNR's hydrography data set",  class = "explainer-links"),
                              tags$span(", last downloaded on Aug. 4, 2022.")
                            )
                  )
                 ),
              min = 1,
              max = ceiling(max(IWL_allSources$LAKE_SIZE, na.rm = T)), 
              value = as.numeric(startingAcreFilter), 
              step = 1),
  
  checkboxInput("exclude_noaccess", 
                label = div(HTML("<strong>...we exclude waterbodies without a <em>public launch for motorized boats</em></strong>"),
                            make_tooltip(tooltipText = tagList(
                              tags$span(HTML("Research by MAISRC has indicated the movement of motorized boats and other boating equipment between waterbodies is the <em>overwhelming</em> cause of new invasions when not considering spread through natural connections. The MN DNR has a ")),
                              tags$a(href = "https://gis.data.mn.gov/datasets/minnesota::public-water-access-sites-in-minnesota-1/explore?location=46.435000%2C-93.380000%2C6", target = "_blank", "database of public accesses"),
                              tags$span("we're using for this filter; use it to exclude lakes without such an access. In some cases, the waterbody is not actually accessible by boat from a given access located along it, e.g., due to the presence of a dam or other obstruction, but we can't take that into account here.")
                            ))), 
                value = FALSE),
  
  numericInput("exclude_rares", 
               label = div(tags$span(HTML("...we exclude taxa reported at < this many <em>unique waterbodies</em>")), 
                           make_tooltip(tooltipText = tagList(
                                                         tags$span("Many potential invaders have not yet arrived in MN. Others only recently arrived or have been documented in only a few waterbodies. Use this toggle to filter these especially rare invaders out.")
                                                       ))
               ),
               min = 1,
               max = max(rares$n, na.rm=T), 
               value = excludeRaresStart, 
               step = 1),
  
  numericInput("exclude_not_recent", 
               label = div(tags$span(HTML("...we exclude waterbodies <em>without a reported observation after...</em>")), 
                           make_tooltip(tooltipText = tagList(
                             tags$span(HTML("Traditionally, once a waterbody becomes invaded, it's treated as invaded indefinitely unless many consecutive years of monitoring (generally, 5 or so) fail to document an occurrence. In theory, though, invasions could conceivably die out or be eliminated by management. At least some invasions documented a long time ago and not re-documented since could no longer exist, which would over-state current Minnesota's invasion status. However, since such extirpations are thought to be <em>very</em> rare, and surveillance and monitoring are rare at waterbodies already deemed invaded, it is more likely the case that re-reporting an invasion more recently was simply not a priority. Still, you can use this filter to explore the implications of excluding invasions without a report more recent than a certain year."))
                           )
                           )
               ),
               min = startingRecency,
               max = endingRecency, 
               value = startingRecency, 
               step = 1),

     ) #END SECOND COL
   ) #END FLUID ROW
  ) #END FIELD SET

 ) #END SCOPE FILTERING DIV
),
br(),

### CHANGE GRAPH DIV ---------------------------------------------------------

actionButton("infest_graph_button", 
             label = div(h2("How have new invasion rates changed over time?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
shinyjs::hidden(
  tags$section(
  id = "infest_graph_div",
  
  #### CHANGE GRAPH ---------------------------------------------------------
  tags$figure(
    tags$figcaption(HTML("Numbers of new invasions (y-axis) per year (x-axis) by invader (colors). Hover lines for more info. Double-click legend keys to select single species; single-click to remove. Click and drag to zoom when zoom feature is selected; double-click to reset. <strong>Note: Year reflects the year of first documentation; due to a reporting lag, invasions may be older</strong>.")),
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
             label = div(h2("How \"invasion-saturated\" is Minnesota?")),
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
      tags$li("Do we know about all invasions that have already occurred, or are there some we don't yet know about? and"),
      tags$li("In theory, at least, invasions may die out or be extirpated. What fraction of invasions documented in the past are no longer extant?")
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
      ")) suggests the percentages of lakes inhabitable by zebra mussel, starry stonewort, and Eurasian watermilfoil probably lie between 30-70%, for example."
    ),
    p(
      "We also know AIS surveillance catches less than 100% of invasions, especially new ones. Because we can only count invasions we know about, estimating the number of invasions we", em("don't"), " know about is important. One older estimate from Wisconsin (Latzka",
      em("et al."),
      "2013 (",
      a("see here",
        href = "https://www.researchgate.net/publication/267290078_How_invaded_are_we_really_Aquatic_invasive_species_occurrence_datasets_under-represent_species_distributions_and_misinform_predictive_models",
        target = "_blank",
        rel = "noopener",
        class = "explainer-links"
      ),
      ")) put the percentage of invasions we don't know about as high as 75%! That'd mean there would be 4x as many invasions as the number documented. We'd like to think that's not true in Minnesota in the present (especially with a more complete record of the infestations!), but we don't know for sure."
    )
  ),
  fluidRow(
    column(width = 4, offset = 1,
           
  #### SATURATION ASSUMPTIONS ---------------------------------------------------------
  tags$fieldset(
    tags$legend(HTML("Use these toggles to set assumptions about how invadable MN waterbodies are and how many invasions have been documented. <strong>Note: Your selections in the \"Which waterbodies and taxa are we considering?\" section also affect the calculations in this section by controlling which regions, taxa, and waterbodies are included!</strong>"),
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
                  label = div("Calculate invasion saturation by waterbody area instead.",
                              make_tooltip(tooltipText = tagList(
                                tags$span(HTML("This calculation is a rough and almost-certain overestimate. To calculate it, we assume a waterbody invaded by taxon X is <em>totally</em> invaded with X, i.e., all (habitable) area (littoral + pelagic) is invaded. This assumption has a disproportionate impact when large waterbodies \"count more\" than small ones. We include it to facilitate exploration of the implications of the fact that, in general, it is Minnesota's larger waterbodies that get invaded and surveilled at higher rates."))
                              ))), 
                  value = FALSE)
   )
  ), #END COL 1
  column(width = 4, offset = 1,
         
    #### SATURATION ESTIMATE ---------------------------------------------------------
    tags$figure(
      id = "saturation_fig_div",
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
                    label = HTML("Download graph (HTML)."), 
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
             label = div(h2("EXPERIMENTAL: What efforts have been made to counter AIS?")),
             icon = icon("plus"),
             class = "section-buttons",
             `aria-expanded` = "false"),
hidden(tags$section(
  id = "prevention_actions_div",
  div(id = "all_prevent_content",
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
                          label = HTML("Download data (CSV)."), 
                          icon = NULL, 
                          class = "link-style-btn", 
                          style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
           br(),
    downloadButton("effortovertime_download", 
                   label = HTML("Download graph (HTML)."), 
                   icon = NULL, 
                   class = "link-style-btn", 
                   style = "padding: 0; border: none; background: none; cursor: pointer; text-align: left; margin-bottom: 10px; display: inline; margin-left: auto; margin-right: auto; text-wrap: wrap;"),
    plotlyOutput("effort_graph", width = "100%", height = "500px")
  ))
  )
  
)),


hr(),
br(), 

), #END MAIN

## ### FOOTER ### ----------------------------------------------------------

#Insert a footer with links, contact info, funding credits, and current version number.
tags$footer(
HTML("<br>Beating The Spread was created by the Minnesota Aquatic Invasive Species Research Center at the University of Minnesota by <address><a href='mailto:bajcz003@umn.edu' id = 'referral_link'>Dr. Alex Bajcz (bajcz003@umn.edu)</a></address>.<br>
App last updated Dec. 16 2026. Version 0.1.8. MAISRC is committed to FAIR data practices. All code and data are available on the app's <a href='https://github.com/MAISRC/BtS' target='_blank' rel='noopener noreferrer' aria-label='GitHub Profile'>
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
