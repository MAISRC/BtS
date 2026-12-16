##This function helps R Shiny know that the tutorial module has formal dependencies it must load, shows them where those are, and prevents duplicates from being put on in the case of multiple tutorial modules being used in the same app.

tutorialDependency = function() {
  htmltools::htmlDependency(
    name = "shiny-tutorial",
    version = "1.1.0", #INCREMENT THIS NUMBER WHEN CHANGING THE JS/CSS MEANINGFULLY TO PREVENT BROWSER CACHING VERSION ISSUES.
    src = c(
      file = normalizePath(
        "www",
        winslash = "/",
        mustWork = TRUE
      )
    ),
    script = "js/tutorialJS.js",
    stylesheet = "shinyTutorialCSS.css",
    all_files = FALSE
  )
}


tutorialServer = function(id, tutorialsDF, beforeSteps = NULL, state = list()) {
  
# Insert defaults for optional tutorialsDF fields -------------------------
  
  if(!is.data.frame(tutorialsDF)) {
    stop("TutorialsDF must be a data frame.")
  }
  
  if(nrow(tutorialsDF) == 0) {
    stop("tutorialsDF is empty!")
  }
  
  parentSession = shiny::getDefaultReactiveDomain() #WHO IS THE PARENT OF THIS MODULE?
  if(is.null(beforeSteps)) {
    beforeSteps = rep(
      list(NULL),
      nrow(tutorialsDF)
    )
  }
  
  if(length(beforeSteps) != nrow(tutorialsDF)) {
    stop("beforeSteps must contain one entry or NULL per tutorial step.")
  }
  
  invalidSteps = !vapply(beforeSteps, function(x) {
    is.null(x) || is.function(x)
    },
    logical(1)
  )
  
  if(any(invalidSteps)) {
    stop("Every beforeSteps entry must be NULL or a function.")
  }
  
  if(!all(c("Els", "infoDirs", "infoText") %in% names(tutorialsDF))) {
    stop("One or more missing required fields in tutorialsDF!")
  }
  
  ##DEFAULT VALS
  tutorialDefaults = data.frame(
    continueLabs = "Next",
    haltLabs = "Exit tutorial", #VERY EXPLICIT AS AN A11Y AFFORDANCE.
    infoDists = 75
  )

  #COLLIDE W/ USER INPUTS TO ENSURE FULL SUITE (ONLY INSERT DEFAULTS FOR FULLY EMPTY FIELDS)
  for(field in names(tutorialDefaults)) {
    if(!field %in% names(tutorialsDF)) {
      tutorialsDF[[field]] = rep(tutorialDefaults[[field]], nrow(tutorialsDF))
    }
  }

# Validate tutorialsDF on launch ----------------------------------------------------
  
  if(any(is.na(tutorialsDF))) {
    stop("Some missing values in tutorialsDF!")
  }
  
  if(any(!tutorialsDF$infoDirs %in% c("left", "right", "top", "bottom", "none"))) {
    stop("One or more of the information-panel directions specified for the tutorial is invalid!")
  }
  
  if(any(!grepl("^#.", tutorialsDF$Els) & tutorialsDF$infoDirs != "none")) {
    stop("One or more target elements in tutorialsDF fails to start with an id selector symbol # plus at least one character!")
  }
  
  if(
    any(nchar(trimws(tutorialsDF$infoText)) == 0) ||
     any(nchar(trimws(tutorialsDF$continueLabs)) == 0) ||
     any(nchar(trimws(tutorialsDF$haltLabs)) == 0)
    ) {
    stop("One or more of the tutorial explainer or continue/halt button text fields is 0 characters!")
  }
  
  numericFields = c(tutorialsDF$infoDists)
  
  if(any(!is.numeric(numericFields)) ||
     any(numericFields < 0) ||
     any(is.infinite(numericFields))) {
    stop("One or more infoDists values is not finite, numeric, and >= 0!")
  }

moduleServer(id, function(input, output, session) { 
#CONVERT R INPUTS INTO JSON INPUTS FOR FEEDING TO THE JS FUNCTIONS
jsArg = function(x) {
  jsonlite::toJSON(x, auto_unbox = TRUE)
}

#A FUNCTION TO TURN FUNCTION-BASED STEP-PREPARATIONS INTO ONES THAT CAN SEE ELEMENTS IN THE PARENT SESSION TO THIS MODULE.
runBeforeStep = function(step, parent, state) {
  beforeStep = beforeSteps[[step]]
  
  if(!is.function(beforeStep)) {
    return(invisible(NULL))
  }
  
  #FIGURE OUT WHAT ARGS THIS FUNCTION WANTS AND ONLY PASS THOSE.
  args = list()
  acceptedArgs = names(formals(beforeStep))
  
  if("session" %in% acceptedArgs || "..." %in% acceptedArgs) {
    args$session = parent
  }
  
  if("state" %in% acceptedArgs || "..." %in% acceptedArgs) {
    args$state = state
  }
  
  do.call(beforeStep, args)
  
}

currTutorialEl = reactiveVal(0) #WHAT STEP OF THE TUTORIAL IS THE APP ON? RESETS TO 1 UPON EACH NEW START OF THE TUTORIAL

##OBSERVER WATCHING FOR A REQUEST TO START THE TUTORIAL (WATCHES AN ACTIONBUTTON CALLED TUTORIAL_START)
observeEvent(input$tutorial_start, {

  currTutorialEl(1) #SET TO STEP 1
  
  #IF THIS IS BOTH THE FIRST AND LAST STEP (WEIRD!), NO NEED TO CREATE THE "HALT BUTTON."
  if(nrow(tutorialsDF) == 1) {
    haltLab2use = "null"
  } else {
    haltLab2use = jsArg(tutorialsDF$haltLabs[1])
  }

  #ASSEMBLE AND SHIP THE INPUTS TO THE JS CODE.
  runThis = paste0(
    "showTutorialStep(",
    jsArg(tutorialsDF$Els[1]), ", ",
    jsArg(tutorialsDF$infoDirs[1]), ", ",
    jsArg(tutorialsDF$continueLabs[1]), ", ",
    haltLab2use, ", ",
    jsArg(tutorialsDF$infoText[1]), ", ",
    jsArg(tutorialsDF$infoDists[1]), ", ",
    jsArg(session$ns("tutorial_next")), ", ",
    jsArg(session$ns("tutorial_halt")), ", ",
    jsArg(session$ns("a11y-tutorial-region")), ", ",
    jsArg(session$ns("tutorial_start")),
    ");"
  )
  
  runBeforeStep(1, parentSession, state) #RUN WHATEVER PREP STEPS ARE NEEDED.
  onFlushed( #THIS GIVES THE ABOVE INVALIDATIONS A BIT OF TIME TO EXECUTE SO THEY DON'T GET INTO A RACE WITH THE JS ITSELF.
    function() {
      shinyjs::runjs(runThis)
    }, once = TRUE, parentSession
  )
  
})


##OBSERVER WATCHING FOR A REQUEST TO CONTINUE THE TUTORIAL PAST STEP 1 OR ELSE TO END IT. WATCHES THE CONTINUATION BUTTON WITHIN THE TUTORIAL (TUTORIAL_NEXT)
observeEvent(input$tutorial_next, {
  
  prev = currTutorialEl() #GET PREVIOUS STEP NUMBER.

  #SO LONG AS THE PREVIOUS STEP WASN'T THE LAST ONE, PROCEED TO NEXT STEP. ELSE, END THE TUTORIAL AND EXIT.
  if(prev < nrow(tutorialsDF)) {
    next1 = prev + 1
    currTutorialEl(next1)
  } else {
    runThis = paste0("endTutorialStep(", 
                     jsArg(session$ns("tutorial_start")), ");") ##RESTORE FOCUS TO THE TUTORIAL-LAUNCHING BUTTON.
    
    shinyjs::runjs(runThis)
    shinyjs::removeCssClass(selector = "body", class = "tutorial-active")
    return(invisible(NULL))
  }
  
  #OTHERWISE, REMOVE TUTORIAL TRAPPINGS FROM LAST TUTORIAL STEP AND RUN NEXT ONE.
  shinyjs::removeCssClass(selector = tutorialsDF$Els[prev], class = "tutorial-focus")
  shinyjs::runjs("endTutorialStep()")
  
  #IF THIS IS THE LAST STEP, NO NEED TO CREATE THE "HALT BUTTON."
  if(next1 == nrow(tutorialsDF)) {
    haltLab2use = "null"
  } else {
    haltLab2use = jsArg(tutorialsDF$haltLabs[next1])
  }
  
  #THIS CONSTRUCTION ALLOWS US TO PASS CHARACTER STRINGS CONTAINING NAUGHTY SYMBOLS LIKE ' IN AS WELL AS SUCCESSFULLY PARSES THE DIFF BETWEEN CHARACTERS AND NUMBERS.
  runThis = paste0(
    "showTutorialStep(",
    jsArg(tutorialsDF$Els[next1]), ", ",
    jsArg(tutorialsDF$infoDirs[next1]), ", ",
    jsArg(tutorialsDF$continueLabs[next1]), ", ",
    haltLab2use, ", ",
    jsArg(tutorialsDF$infoText[next1]), ", ",
    jsArg(tutorialsDF$infoDists[next1]), ", ",
    jsArg(session$ns("tutorial_next")), ", ",
    jsArg(session$ns("tutorial_halt")), ", ",
    jsArg(session$ns("a11y-tutorial-region")), ", ",
    jsArg(session$ns("tutorial_start")),
    ");"
  )
  
  runBeforeStep(next1, parentSession, state) 
  onFlushed( #THIS GIVES THE ABOVE INVALIDATIONS A BIT OF TIME TO EXECUTE SO THEY DON'T GET INTO A RACE WITH THE JS ITSELF.
    function() {
      shinyjs::runjs(runThis)
    }, once = TRUE, parentSession
  )
  
})

##IF SOMEONE HITS THE HALT TUTORIAL BUTTON, RUN THE SAME CODE AS WHEN THE TUTORIAL ENDS.
observeEvent(input$tutorial_halt, {
  runThis = paste0("endTutorialStep(", 
                   jsArg(session$ns("tutorial_start")), ");")
  shinyjs::runjs(runThis)
  shinyjs::removeCssClass(selector = "body", class = "tutorial-active")
})

})

}

tutorialUI = function(id, button_text) {
  ns = NS(id) #CREATE NAME-SPACED ID FOR THIS MODULE.
  
  htmltools::tagList(
    tutorialDependency(),
  
    div(id = ns("tutorialUI"),  
    
    shinyjs::useShinyjs(), #<--THE TUTORIAL USES SHINYJS TOOLS, AND TO USE THEM, WE NEED TO HAVE SHINYJS ON AND ALSO ENABLED, LIKE SO.
    
actionButton( #<--WE ALSO BRING IN A BUTTON TO START THE TUTORIAL; THIS IS THE ONLY VISIBLE THING DROPPED INTO THE UI BY THE TUTORIAL CODE AT FIRST.
  inputId = ns("tutorial_start"),
  label = button_text,
  class = "btn-tutorial"
),
tags$div(id = ns("a11y-tutorial-region"), #THIS IS A ARIA LIVE REPORTING REGION. IT'S INVISIBLE TO EVERYTHING BUT SCREEN READERS AND OTHER SUPPORTIVE TECHNOLOGIES. THE IDEA IS TO REPEAT THE MESSAGES BEING DISPLAYED ON SCREEN HERE SO A SCREEN READER WOULD READ THEM OUT.
         `aria-live` = "polite", 
         `aria-atomic` = "true", 
         class = "sr-only", 
         style = "position: absolute; width: 1px; height: 1px; margin: -1px; border: 0; padding: 0; overflow: hidden; clip: rect(0 0 0 0);")
 )
)
}