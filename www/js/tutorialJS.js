//CONSTANTS
const tutorialAnnouncementTimers = new WeakMap(); //A WEAKMAP MEANS A FORM OF STATUS TRACKING THAT ALLOWS GC TO CLEAN UP ANY ELEMENTS ONCE THEY ARE REMOVED FROM THE DOM. THIS ONE TRACKS ANNOUNCEMENT TIMERS.

const tutorialInertedElements = new Set();

let tutorialEscapeHandler = null;


//FUNCTION FOR HANDLING FINDING THE TUTORIAL TARGETS AND VALIDATING THEM

function waitForTutorialTarget(
targetSelector,
liveRegionId,
returnFocusId,
timeout = 2000
) {
    return new Promise(resolve => {
      const startTime = Date.now()

    function check() {

    let targets; //ACKNOWLEDGES THE POSSIBILITY THAT MULTIPLE TARGETS W/ THIS ID EXIST.

    try {
      targets = document.querySelectorAll(targetSelector);                                    } catch (error) {
        abortTutorial(`Invalid tutorial selector: ${targetSelector}`,
        liveRegionId,
        returnFocusId
    );
      resolve(null);
      return;
    }

    let target = null;

    if(targets.length === 1) {

      const possibleTarget = targets[0];
      const targetStyle = window.getComputedStyle(possibleTarget);

      const targetIsVisible = targetStyle.display !== "none" &&
      targetStyle.visibility !== "hidden" &&
      possibleTarget.getClientRects().length > 0;

      if(targetIsVisible) {
        target = possibleTarget;
      }
    }

    if(!target &&
       Date.now() - startTime >= timeout) {
        abortTutorial(`A unique tutorial target did not become visible in time: ${targetSelector}`,
        liveRegionId,
        returnFocusId
        );
        resolve(null);
        return;
       }

    if(!target) {
      setTimeout(check, 50);
      return;
    }

    //HAPPY PATH
    resolve(target);
    }

    check();
    });

}

//FUNCTION HANDLING EACH NEW TUTORIAL STEP (INCLUDING THE FIRST).

async function showTutorialStep(
  targetSelector,   //WHAT ELEMENT(S) TO TARGET?
  direction = "left",   //SIDE OF THE ELEMENT THE ARROW SHOULD GO ON (NOT WHICH WAY IT POINTS!)
  continueLabel = "Continue",   //WHAT SHOULD THE "CONTINUE BUTTON" TEXT READ?
  haltLabel = "Exit", //WHAT SHOULD THE "HALT TUTORIAL" BUTTON SAY?
  infoConts, //WHAT SHOULD THE EXPLAINER TEXT ON THIS STEP SAY?
  infoDists, //HOW FAR APART WOULD THE INFODIV AND THE TARGET BE, IDEALLY?
  nextInputId, //WHAT'S THE NAME OF THE CONTINUE BUTTON IN THE CURRENT NAMESPACE?
  haltInputId, //WHAT'S THE NAME OF THE HALT BUTTON IN THE CURRENT NAMESPACE?
  liveRegionId, //WHAT IS THE NAME OF THE ARIA LIVE REPORTING REGION IN THE UI FOR THIS TUTORIAL?
  returnFocusId, //WHAT ELEMENT SHOULD WE RETURN FOCUS TO, IF THE TUTORIAL CODE FAILS?
  responsiveDirection = true //SHOULD WE MOVE ARROWS TO OTHER DIRECTIONS WHEN THERE ISN'T ENOUGH ROOM?
  ) {

const targetNeeded = direction !== "none";
let target;

if(targetNeeded) {
  target = await waitForTutorialTarget(
    targetSelector,
    liveRegionId,
    returnFocusId
  )

  if(!target) {
    return; //SOME VALIDATION IN GETTUTORIALTARGET() FAILED.
  }
}

  //ADD THE CLASSES THAT DRIVE THE TUTORIAL FOCUSING/DIMMING NOW THAT WE'VE CONFIRMED THERE IS A VALID TARGET TO PREVENT A "FALSE START" THAT WOULD NEED TO BE REVERSED.
  document.body.classList.add("tutorial-active");
  if(targetNeeded) {
  target.classList.add("tutorial-focus");
  }

  //ALLOW THE APP TO SCROLL THE PAGE IF NEEDED BUT DISABLE USERS FROM BEING ABLE TO DO SO.
  lockTutorialScroll();

  //BRING THE TARGET INTO VIEW VIA SCROLL AS NEEDED, SO LONG AS THE USER WANTS THAT.
  const reduceMotionYN = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  if(targetNeeded) {
  target.scrollIntoView({
    behavior: reduceMotionYN ? "auto" : "smooth", //IF ELSE HERE TO SET A DIFFERENT SCROLL ANIMATION IF REQUESTED
    block: "center",
    inline: "center"
  });

  await waitForTutorialScroll();
  }

  //THEN RELOCK SCROLL AND BUILD THE CURRENT STEP'S UI AFTER A BRIEF PAUSE TO LET THE ABOVE SCROLL COMPLETE.
  await addTutorialUI(
      targetSelector,
      direction,
      continueLabel,
      haltLabel,
      infoConts,
      infoDists,
      nextInputId,
      haltInputId,
      liveRegionId,
      returnFocusId,
      responsiveDirection
    );
}

//FUNCTION TO ASSEMBLE THE CURRENT TUTORIAL UI ELEMENTS.

  async function addTutorialUI( //SEE PARAMS OF showTutorialStep()
  targetSelector,
  direction,
  continueLabel,
  haltLabel,
  infoConts,
  infoDists,
  nextInputId,
  haltInputId,
  liveRegionId,
  returnFocusId,
  responsiveDirection
  ) {

  //REMOVE ANY EXISTING ARROW OR OTHER TUTORIAL STEP STUFF OPEN.

  document.querySelectorAll(".tutorial-arrow, .tutorial-next").forEach(
  element => element.remove()
);

//1: ESTABLISH SOME BASE TRACKERS/CONSTANTS
const requestedDirection = direction;
const safetyMargin = 12;
const minimumArrowSpace = 50;
const panelArrowInset = 4;
const viewportWidth = window.innerWidth;
const viewportHeight = window.innerHeight;
const directions = ["left", "right", "top", "bottom"];
let arrowScale = Math.max(
  0.55,
  Math.min(1, Math.min(viewportWidth, viewportHeight) / 700)
);
const arrowheadLength = 30 * arrowScale;

//2: BUILD INFO DIV + BUTTONS
const infoDiv = document.createElement("div");
infoDiv.id = "tutorialInfoDiv";

///INTERIOR P
const infoContents = document.createElement("p");
infoContents.innerHTML = infoConts; //MAKE SURE TO SANITIZE THIS INPUT BEFORE INJECTING!
infoDiv.classList.add("tutorial-next");

infoDiv.appendChild(infoContents);

///CONTINUE BUTTON
const tutorialButtonsDiv = document.createElement("div");
tutorialButtonsDiv.id = "tutorial-buttons-div";
infoDiv.appendChild(tutorialButtonsDiv);

const continueButton = document.createElement("button");
continueButton.classList.add("tutorial-continue");
continueButton.textContent = continueLabel;

continueButton.addEventListener("click", function() {

  Shiny.setInputValue(
    nextInputId, //PASS ITS NAME-SPACED NAME BACK TO SHINY FOR CLARITY OF WHAT TO WATCH FOR.
    Date.now(),
    {priority: "event"}
  );

});

tutorialButtonsDiv.append(continueButton)

///OPTIONAL CLOSE BUTTON
let closeButton;
if(haltLabel) { //IF LAST STEP, WILL COME IN FROM SHINY AS NULL, HANDLED EXPLICITLY HERE.
closeButton = document.createElement("button");
closeButton.classList.add("tutorial-halt");
closeButton.textContent = haltLabel;

closeButton.addEventListener("click", function() {

  Shiny.setInputValue(
    haltInputId,
    Date.now(),
    {priority: "event"}
  );

});

tutorialButtonsDiv.append(closeButton)
}


//3: SILENTLY APPEND INFODIV AND MEASURE IT SO WE CAN DO SPACING INFORMEDLY
infoDiv.style.visibility = "hidden";
infoDiv.style.left = "0px";
infoDiv.style.top = "0px";
document.body.appendChild(infoDiv);

const infoDivBBox = infoDiv.getBoundingClientRect();
const infoDivWidth = infoDivBBox.width;
const infoDivHeight = infoDivBBox.height;


//4: DETERMINE IF THERE'S A TARGET ELEMENT AND WHETHER AN ARROW COULD THUS BE ADDED, GIVEN REQUESTED AND AVAILABLE SPACE.
let target;
let targetBBox;
const directionIsNone = requestedDirection === "none" ? true : false;
let selectedLayout; //ULTIMATE STORAGE OBJ.

//**NOT SURE IF ALL THIS NEEDS TO BE PASSED INTO THIS NOW OR NOT...
const layoutSettings = {
  minimumArrowSpace, panelArrowInset, infoDivWidth, infoDivHeight,
  safetyMargin, viewportWidth, viewportHeight, requestedDirection, arrowheadLength
};

if(!directionIsNone) {
  target = await waitForTutorialTarget(
    targetSelector,
    liveRegionId,
    returnFocusId
  );

  if(!target) {
    return;
  }

  targetBBox = target.getBoundingClientRect();

//4B: PICK AN ACTUAL DIRECTION FOR THE INFODIV BASED ON CANDIDATE CRITERIA:
const candidates = directions.map(
  candidateDirection => buildLayoutCandidate(candidateDirection, targetBBox, infoDists, layoutSettings)
);

const requestedCandidate = candidates.find(candidate => candidate.direction === requestedDirection);
if(!responsiveDirection) {
  selectedLayout = requestedCandidate; //ENSURES THE USER CAN OVERRIDE THESE CONTROLS.
} else if(responsiveDirection && !directionIsNone){

  //PRIORITIZE NOT OVERLAPPING THE TARGET, DRAWING AN ARROW, STAYING IN THE SAME DIRECTION, AND STAYING AS FAR AWAY FROM THE TARGET AS REQUESTED
  selectedLayout = candidates.sort((a,b) => a.targetOverlapArea - b.targetOverlapArea ||
                                            Number(b.drawArrow) - Number(a.drawArrow)  ||
                                            Number(a.direction !== requestedDirection) -
                                              Number(b.direction !== requestedDirection) ||
                                            a.distReduction - b.distReduction)[0];

}

//4C: IF AN ARROW IS NEEDED, BUILD IT.
if(selectedLayout.drawArrow) {

  //MAKE AN SVG ELEMENT TO DRAW THE ARROW
  const svgNS = "http://www.w3.org/2000/svg";
  const svg = document.createElementNS(svgNS, "svg");
  svg.classList.add("tutorial-arrow");

//SET CHARACTERISTICS OF THE SVG CANVAS.
svg.setAttribute(
  "viewBox",
  `0 0 ${window.innerWidth} ${window.innerHeight}` //USE THE ENTIRE BROWSER WINDOW AS THE DRAWING AREA
);
svg.setAttribute("preserveAspectRatio", "none");   //STRETCH TO FILL THE VIEWPORT IF NEEDED.

//CREATE AN SVG "MARKER", WHICH IS A REUSABLE OBJECT THAT CAN BE ATTACHED TO A LINE'S START OR END.
const marker = document.createElementNS(svgNS, "marker");
const markerWidth = arrowheadLength;
const markerHeight = arrowheadLength * 0.7;

marker.setAttribute("id", "tutorial-arrowhead");   //NAME USED LATER BY marker-end="url(#tutorial-arrowhead)".
marker.setAttribute("markerWidth", markerWidth);          //SIZE OF THE MARKER'S DRAWING AREA.
marker.setAttribute("markerHeight", markerHeight);
marker.setAttribute("viewBox", "0 0 10 7");
marker.setAttribute("refX", "0");       //ANCHOR THE ARROWHEAD'S BASE TO THE END OF THE LINE.
marker.setAttribute("refY", "3.5");
marker.setAttribute("orient", "auto");             //ROTATE THE ARROWHEAD TO MATCH THE LINE DIRECTION.
marker.setAttribute("markerUnits", "userSpaceOnUse");
marker.setAttribute("overflow", "visible");

//DRAW THE ACTUAL ARROWHEAD SHAPE.
const arrowhead = document.createElementNS(svgNS, "path");

//SVG PATH COMMANDS: (KIND OF A CONNECT-THE-DOT)
// M = MOVE TO
// L = DRAW A LINE TO
// z = CLOSE THE SHAPE
arrowhead.setAttribute("d", "M0,0 L0,7 L10,3.5 z");

//PLACE THE PATH INSIDE THE MARKER.
marker.appendChild(arrowhead);

//<defs> HOLDS SVG OBJECT DEFINITIONS THAT CAN BE REFERENCED LATER.
const defs = document.createElementNS(svgNS, "defs");
defs.appendChild(marker);
svg.appendChild(defs);

//CREATE THE LINE THAT WILL BECOME THE ARROW SHAFT--THIS REQUIRES THE START AND END VALS IN THE SELECTED LAYOUT.
const line = document.createElementNS(svgNS, "line");

line.setAttribute("x1", selectedLayout.startX);
line.setAttribute("y1", selectedLayout.startY);
line.setAttribute("x2", selectedLayout.endX);
line.setAttribute("y2", selectedLayout.endY);

line.setAttribute(
  "stroke-width",
  5 * arrowScale
);
line.setAttribute("stroke-linecap", "round");

//ADD THE LINE TO THE SVG.
svg.appendChild(line);

//INSERT THE ENTIRE SVG INTO THE PAGE.
document.body.appendChild(svg);

  //FIGURE OUT HOW LONG THE LINE IS.
  const lineLength = line.getTotalLength();

  line.style.strokeDasharray = lineLength;
  line.style.strokeDashoffset = lineLength;

//ANIMATE SUCH THAT WE WILL EASE OUT (FORWARDS) THE LINE FROM A LENGTH OF 0 TO FINAL LENGTH OVER 1/2 SECOND
const reduceMotionYN = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const animationDuration = reduceMotionYN ? 0 : 500;
const animation = line.animate(
  [
    {strokeDashoffset: lineLength},
    {strokeDashoffset: 0}
  ],
  {
    duration: animationDuration,
    easing: "ease-out",
    fill: "forwards"
  }
);

//ONLY ONCE THAT'S DONE SHOULD THE ARROWHEAD BE PUT IN.
animation.onfinish = function() {
  line.setAttribute(
    "marker-end",
    "url(#tutorial-arrowhead)"
  );
};

} //END DRAW ARROW GATE

} else { //END YES DIRECTION GATE.

  selectedLayout = {
    direction: "none",
    panelX: viewportWidth / 2,
    panelY: viewportHeight / 2,
    drawArrow: false
 }

}

//5: APPLY INTENTIONAL FOCUS TRAP TO LOCK TO JUST TUTORIAL BUTTONS.
infoDiv.addEventListener("keydown", function(event) {
  if(event.key !== "Tab") {
    return;
  }

  const focusableElements = [continueButton, closeButton].filter(Boolean);

  const firstElement = focusableElements[0];
  const lastElement = focusableElements[focusableElements.length - 1];

  if(event.shiftKey && document.activeElement === firstElement) {
  event.preventDefault();
  lastElement.focus();
  } else if(
    !event.shiftKey &&
    document.activeElement === lastElement
  ) {
    event.preventDefault();
    firstElement.focus();
  }
})


//6: SET INFODIV'S ARIA ATTRIBUTES TO BE MODAL-LIKE.
infoDiv.setAttribute("role", "dialog");
infoDiv.setAttribute("aria-modal", "true");
infoDiv.setAttribute("aria-label", "Application tutorial");


//7: PLACING THE TUTORIAL DIV RELATIVE TO THE TARGET ELEMENT.
let infoDivX = selectedLayout.panelX;
let infoDivY = selectedLayout.panelY;


//8: MANUAL CLAMPING TO INSURE WE'RE STAYING FULLY IN THE VIEWPORT.
  const minimumX = safetyMargin + (infoDivWidth/2);
  const maximumX = viewportWidth - safetyMargin - (infoDivWidth/2);

  const minimumY = safetyMargin + infoDivHeight / 2;
  const maximumY = viewportHeight - safetyMargin - infoDivHeight / 2;

  infoDivX = minimumX > maximumX
    ? viewportWidth / 2
    : Math.max(minimumX, Math.min(infoDivX, maximumX));

  infoDivY = minimumY > maximumY
    ? viewportHeight / 2
    : Math.max(minimumY, Math.min(infoDivY, maximumY));

infoDiv.style.left = `${infoDivX}px`;
infoDiv.style.top = `${infoDivY}px`;


//9: MAKE REST OF PAGE INERT, MOVING THE LIVE REPORT DIV TO AVOID IT.
const skippedClasses = ["tutorial-arrow", "tutorial-next"];
const liveRegion = document.getElementById(liveRegionId);

if(liveRegion &&
    liveRegion.parentElement !== document.body) {
      document.body.appendChild(liveRegion);
  }

Array.from(document.body.children).forEach(child => {
  const isTutorialElement = skippedClasses.some(className => child.classList.contains(className));
  const isLiveRegion = child.id === liveRegionId;

  if(!isTutorialElement && !isLiveRegion && !child.inert) {
    child.inert = true;
    tutorialInertedElements.add(child);
  }
})


//10: MAKE ESCAPE HATCH FOR AUTO-EXITING TUTORIAL W/ ESCAPE
if(tutorialEscapeHandler) {
  window.removeEventListener(
    "keydown",
    tutorialEscapeHandler
  )}

tutorialEscapeHandler = function(event) {
  if(event.key === 'Escape') {
    event.preventDefault();
    document.body.classList.remove("tutorial-active"); //BASED ON TESTING, I ONLY SEEM TO NEED TO DO THIS HERE AND NOT GENERALLY.
    endTutorialStep(returnFocusId);
  }
}

window.addEventListener(
  "keydown",
  tutorialEscapeHandler
)


//11: ANNOUNCE NEW STEP, MAKE VISIBLE, & ASSIGN CONTINUE BUTTON FOCUS, RETURN.
infoDiv.style.visibility = "visible";
continueButton.focus(); //ASSIGN THE CONTINUE BUTTON FOCUS
announceTutorialMessage(liveRegionId, infoContents.innerText);

}



//REMOVE THE TRAPPINGS OF THE TUTORIAL FROM THE SCREEN, UNLOCK SCROLLING.
function endTutorialStep(returnFocusId = null) {

  unlockTutorialScroll();

  document.querySelectorAll(
  ".tutorial-arrow, .tutorial-next"
).forEach(
  element => element.remove()
);

  document.querySelectorAll(".tutorial-focus").forEach(
    element => element.classList.remove("tutorial-focus")
  );

  //REMOVE INERT STATUS
  tutorialInertedElements.forEach(child => {
    child.inert = false;
  })

  tutorialInertedElements.clear();

  //REMOVE ESCAPE HATCH HANDLER
  if(tutorialEscapeHandler) {
    window.removeEventListener(
      "keydown",
      tutorialEscapeHandler
    )
  }

  tutorialEscapeHandler = null;

  //ONLY RESTORE FOCUS TO THE TUTORIAL-STARTING BUTTON WHEN AN ID IS PROVIDED AS INPUTS. MUST HAPPEN AFTER REMOVING INERT STATUS OR INERT STATUS WILL TRUMP IT.
  if(returnFocusId) {
    const returnFocusElement = document.getElementById(returnFocusId);

    if(returnFocusElement) {
      returnFocusElement.focus();
    } else {
      console.warn("Tutorial return-focus element not found: ", returnFocusId);
    }
  }

}



//HERE, WE CREATE A TUTORIAL MESSAGE ANNOUNCING FUNCTION, TAKING BOTH THE ELEMENT OF THE RIGHT REPORTING REGION AND THE TEXT TO REPORT.
function announceTutorialMessage(elementId, message) {
  const liveEl = document.getElementById(elementId);

  if(!liveEl) {
    console.warn("Tutorial live region not found:", elementId);
    return
  }

  //CANCEL ANY PENDING ANNOUNCEMENTS ON THIS PARTICULAR LIVE REPORTING REGION
  const previousTimer = tutorialAnnouncementTimers.get(liveEl);

  if(previousTimer) {
    clearTimeout(previousTimer);
  }

  liveEl.textContent = ""; //ALWAYS CLEAR THE CONTENTS TO FORCE A CHANGE

  const timer = setTimeout(() => {
    liveEl.textContent = message; //THEN, INSERT THE NEW CONTENTS ON A SLIGHT DELAY
    tutorialAnnouncementTimers.delete(liveEl);
    }, 100);

    tutorialAnnouncementTimers.set(liveEl, timer); //ENSURE THAT THIS NEW PENDING TIMER CAN BE CANCELED BY A STILL NEWER ONE LATER BY TRACKING IT

}

//THIS FUNCTION HELPS US TO RESTORE FOCUS AND FUNCTIONALITY TO THE MAIN APP IF FOR ANY REASON THE TUTORIAL FAILS BECAUSE THE UI HAS "LOST" THE TARGET EVEN THOUGH THE TUTORIAL BUTTON HAS BEEN PRESSED (UNLIKELY)
function abortTutorial(message, liveRegionId, returnFocusId) {
  console.warn(message);

  document.body.classList.remove("tutorial-active");

  endTutorialStep(returnFocusId);

  announceTutorialMessage(
    liveRegionId,
    "The tutorial could not display this step and has been closed."
  );
}

//SOME HELPER FUNCTIONS DESIGNED AROUND PREVENTING USER SCROLL EVENTS DURING AUTOMATIC SCROLLING.
function preventTutorialScroll(event) {
  event.preventDefault();
}

function preventTutorialScrollKeys(event) {
  //KEYS INVOLVED IN HANDLING SCROLL.
const tutorialScrollKeys = new Set([
  "ArrowUp",
  "ArrowDown",
  "PageUp",
  "PageDown",
  "Home",
  "End",
  " "
]);

if(!tutorialScrollKeys.has(event.key)) {
  return;
}

const targetIsButton = event.target instanceof Element &&
  event.target.closest("button");

if(event.key === " " && targetIsButton) {
  return;
}

event.preventDefault();

}

function lockTutorialScroll() {
  window.addEventListener("wheel", preventTutorialScroll,  {
    passive: false
  });
  window.addEventListener("touchmove", preventTutorialScroll,  {
    passive: false
  });
  window.addEventListener("keydown", preventTutorialScrollKeys, true);
}

function unlockTutorialScroll() {
  window.removeEventListener("wheel", preventTutorialScroll);
  window.removeEventListener("touchmove", preventTutorialScroll);
  window.removeEventListener("keydown", preventTutorialScrollKeys, true);
}


function waitForTutorialScroll({
  quietTime = 120,
  maximumWait = 2000
} = {}) {
  return new Promise(resolve => {
    let quietTimer;
    let maximumTimer;
    let finished = false;

    function finish() {
      if(finished) {
        return;
      }

    finished = true;

    clearTimeout(quietTimer);
    clearTimeout(maximumTimer);

    document.removeEventListener(
      "scroll", handleScroll, true
    );

    resolve();

  }

  function handleScroll() {
    clearTimeout(quietTimer);
    quietTimer = setTimeout(finish, quietTime);
  }

  document.addEventListener(
    "scroll", handleScroll, { capture: true, passive: true}
  );

  maximumTimer = setTimeout(finish, maximumWait);

  requestAnimationFrame(() => {
    requestAnimationFrame(handleScroll);
  })

  })
}

//FUNCTION FOR DETERMINING IF A SPECIFIED ARROW LAYOUT WILL ACTUALLY FIT OR NOT.
function buildLayoutCandidate(direction, targetBBox, idealDist, layoutSettings) {
  const {
    minimumArrowSpace, panelArrowInset, infoDivWidth, infoDivHeight, safetyMargin, viewportWidth, viewportHeight, arrowheadLength
  } = layoutSettings;
  let startX;
  let startY;
  let endX;
  let endY;
  let panelX;
  let panelY;

  if(direction === "left") {
    //WE JUMP STRAIGHT TO CALCULATING AN INFO PANEL POSITION ASSUMING IT WOULD FIT WITH THE IDEAL DIST. WE CLAMP LATER.
    panelX = targetBBox.left - idealDist - (infoDivWidth / 2);
    panelY = targetBBox.top + (targetBBox.height / 2);

  }
  if(direction === "right") {
    panelX = targetBBox.right + (idealDist + infoDivWidth / 2);
    panelY = targetBBox.top + (targetBBox.height / 2);
  }
  if(direction === "top") {
    panelX = targetBBox.left + (targetBBox.width / 2);
    panelY = targetBBox.top - idealDist - (infoDivHeight / 2);
  }
  if(direction === "bottom") {
    panelX = targetBBox.left + (targetBBox.width / 2);
    panelY = targetBBox.bottom + idealDist + (infoDivHeight / 2);
  }

  //NOW, CLAMP TO THE SPACE ACTUALLY AVAILABLE
  panelX = clampCenter(panelX, infoDivWidth, viewportWidth, safetyMargin);
  panelY = clampCenter(panelY, infoDivHeight, viewportHeight, safetyMargin);

  const panelBounds = {
    left: panelX - (infoDivWidth / 2),
    right: panelX + (infoDivWidth / 2),
    top: panelY - (infoDivHeight / 2),
    bottom: panelY + (infoDivHeight /2)
  };

  let actualDist;
  //CALC ACTUAL AMT OF SEPARATION DIST THERE REALLY IS.
  if(direction === "left") {
    actualDist = targetBBox.left - panelBounds.right;
  }
  if(direction === "right") {
    actualDist = panelBounds.left - targetBBox.right;
  }
  if(direction === "top") {
    actualDist = targetBBox.top - panelBounds.bottom;
  }
  if(direction === "bottom") {
    actualDist = panelBounds.top - targetBBox.bottom;
  }

  actualDist = Math.max(0, actualDist); //OVERLAPPING TARGET + INFO PANEL MEANS 0 HERE.
  const distReduction = Math.max(0, idealDist - actualDist); //SO HOW MUCH DID WE REDUCE DIST BY THEN?
  const drawArrow = actualDist >= minimumArrowSpace; //ENOUGH ROOM TO DRAW ARROW?

  const overlapWidth = Math.max(0, Math.min(panelBounds.right, targetBBox.right) -
                          Math.max(panelBounds.left, targetBBox.left)); //FIND FURTHEST RIGHT AND LEFT EDGES AND THEN CALC DIFF TO FIGURE OUT AMT OF OVERLAP.
  const overlapHeight = Math.max(0, Math.min(panelBounds.bottom, targetBBox.bottom) -
                          Math.max(panelBounds.top, targetBBox.top));

  const targetOverlapArea = overlapWidth * overlapHeight; //HELPS US DETERMINE WHICH OF OUR CANDIDATES IS MOST IDEAL BY FAVORING LESS OVERLAP W/ TARGET.

  //IF WE'D DRAW AN ARROW IN THIS DIRECTION, WE CAN CALC THOSE ARROW STARTS/ENDS NOW.
  if(drawArrow) {


    if(direction == "left"){
      startX = panelBounds.right + panelArrowInset;
      startY = targetBBox.top + (targetBBox.height/2);
      endX = targetBBox.left - arrowheadLength;
      endY = startY;
    }
    if(direction == "right"){
      startX = panelBounds.left - panelArrowInset;
      startY = targetBBox.top + (targetBBox.height/2);
      endX = targetBBox.right + arrowheadLength;
      endY = startY;
    }
    if(direction == "top"){
      startX = targetBBox.left + (targetBBox.width/2);
      startY = panelBounds.bottom + panelArrowInset;
      endX = startX;
      endY = targetBBox.top - arrowheadLength;
    }
    if(direction == "bottom"){
      startX = targetBBox.left + (targetBBox.width/2);
      startY = panelBounds.top - panelArrowInset;
      endX = startX;
      endY = targetBBox.bottom + arrowheadLength;
    }
  }

  return {
    direction, panelX, panelY, panelBounds, actualDist, distReduction, targetOverlapArea, drawArrow, startX, startY, endX, endY
  };

}

//FUNCTION FOR PIVOTING TO AN ARROW-FREE LAYOUT IF AN ARROW WOULDN'T FIT ON ANY SIDE.
/*function buildArrowFreeLayout(targetBBox, layoutSettings) {
  const {
    panelGap, infoDivWidth, infoDivHeight, safetyMargin,
    viewportWidth, viewportHeight, requestedDirection
  } = layoutSettings;

  if(!targetBBox) {
    return {
      direction: "none",
      panelX: viewportWidth / 2,
      panelY: viewportHeight / 2,
      drawArrow: false
    };
  }

  const room = {
    top: targetBBox.top - safetyMargin,
    bottom: viewportHeight - targetBBox.bottom - safetyMargin,
    left: targetBBox.left - safetyMargin,
    right: viewportWidth - targetBBox.right - safetyMargin
  };

  const placements = [
    {
      direction: "bottom",
      panelX: targetBBox.left + targetBBox.width / 2,
      panelY: targetBBox.bottom + panelGap + infoDivHeight / 2,
      room: room.bottom
    },
    {
      direction: "top",
      panelX: targetBBox.left + targetBBox.width / 2,
      panelY: targetBBox.top - panelGap - infoDivHeight / 2,
      room: room.top
    },
    {
      direction: "right",
      panelX: targetBBox.right + panelGap + infoDivWidth / 2,
      panelY: targetBBox.top + targetBBox.height / 2,
      room: room.right
    },
    {
      direction: "left",
      panelX: targetBBox.left - panelGap - infoDivWidth / 2,
      panelY: targetBBox.top + targetBBox.height / 2,
      room: room.left
    }
  ];

  const clampCenter = function(value, panelSize, viewportSize, safetyMargin) {
    const minimum = safetyMargin + panelSize / 2;
    const maximum = viewportSize - safetyMargin - panelSize / 2;

    if(minimum > maximum) {
      return viewportSize / 2;
    }

    return Math.max(minimum, Math.min(value, maximum));
  };

  const scoredPlacements = placements.map(placement => {
    const idealPanelX = placement.panelX;
    const idealPanelY = placement.panelY;

    const panelX = clampCenter(idealPanelX, infoDivWidth, viewportWidth);
    const panelY = clampCenter(idealPanelY, infoDivHeight, viewportHeight);

    const panelBounds = {
      left: panelX - infoDivWidth / 2,
      right: panelX + infoDivWidth / 2,
      top: panelY - infoDivHeight / 2,
      bottom: panelY + infoDivHeight / 2
    };

    const overlapWidth = Math.max(
      0,
      Math.min(panelBounds.right, targetBBox.right) -
        Math.max(panelBounds.left, targetBBox.left)
    );

    const overlapHeight = Math.max(
      0,
      Math.min(panelBounds.bottom, targetBBox.bottom) -
        Math.max(panelBounds.top, targetBBox.top)
    );

    return {
      ...placement,
      panelX,
      panelY,
      overlapArea: overlapWidth * overlapHeight,
      verticalPenalty:
        placement.direction === "top" || placement.direction === "bottom" ? 0 : 1,
      requestedPenalty: placement.direction === requestedDirection ? 0 : 1,
      clampDistance:
        Math.abs(panelX - idealPanelX) + Math.abs(panelY - idealPanelY)
    };
  });

  const placement = scoredPlacements.sort((a,b) =>
    a.overlapArea - b.overlapArea ||
    a.verticalPenalty - b.verticalPenalty ||
    a.requestedPenalty - b.requestedPenalty ||
    a.clampDistance - b.clampDistance ||
    b.room - a.room
  )[0];

  return {
    ...placement,
    drawArrow: false
  };

}
*/

//SAFE INFODIV CLAMPING TO THE AVAIL AREA FUNCTION
const clampCenter = function(value, panelSize, viewportSize, safetyMargin) {

  const minimum = safetyMargin + (panelSize / 2); //THIS IS THE MINIMUM SPACE NEEDED TO FIT THE INFODIV IN A GIVEN DIRECTION.

  const maximum = viewportSize - safetyMargin - (panelSize / 2); //I *THINK* THIS IS SAYING THE MAX SPACE AN INFO DIV COULD HAVE TO OCCUPY IS 1/2 THE SCREEN, ROUGHLY?

  if(minimum > maximum) {
    return((viewportSize / 2)); //LET THE INFO DIV HOLD UP TO HALF THE VIEWPORT?
  }

  return(Math.max(minimum, Math.min(value, maximum))); //OTHERWISE, SET IT TO THE MINIMUM, MAXIMUM, OR REQUESTED VALUE?

}