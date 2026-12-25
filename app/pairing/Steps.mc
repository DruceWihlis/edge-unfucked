import Toybox.Lang;

// The Route field's way to say what the Edge knows and what is missing while no route profile is matched: which view
// the profile area shows and a short checklist (PHONE, MATCH, ROUTES). Pure functions on plain values (no pixels,
// no state, unit tested). Foreground only: the background service (32 KB) never loads this. Drawing: StepsScreen.
module Steps {
    // What the profile area shows when no route is matched: the setup screen, the checklist, or the one grey line
    // "Tap to add elevation & surface" (whether a course is selected or not, paired or not). Nothing without a server.
    const VIEW_SETUP = 0;     // the full-screen setup screen (drawn elsewhere)
    const VIEW_STEPS = 1;     // the checklist
    const VIEW_ADD = 2;       // the grey tap line; a tap opens the setup (QR) screen
    const VIEW_NONE = 3;      // no server configured: nothing drawn, not tappable

    const STEP_PHONE = 0;
    const STEP_MATCH = 1;     // "Route": the Edge knows the course and where we are
    const STEP_ROUTES = 2;    // "Elevation": our data for THIS course (when it is there the profile replaces the checklist)

    const ROW_DONE = 0;       // filled cyan dot, grey text
    const ROW_CUR = 1;        // blinking dot, white text
    const ROW_PENDING = 2;    // dark dot, dim text with a neutral name

    // Which view when no route is matched. courseSkip = a paired rider skipped adding a route for this course. winOpen = the 1 h window after Skip / Done / seen is open; onLong = on the
    // course for 30 s without a match; anyTrack = some stored route has a track. A matched profile never gets here
    // (it always wins); paired always wins over an earlier Skip.
    function view(showing as Boolean, urlSet as Boolean, paired as Boolean, ack as Number, winOpen as Boolean,
                  active as Boolean, onLong as Boolean, anyTrack as Boolean, courseSkip as Boolean) as Number {
        if (showing) {
            return VIEW_SETUP;
        }
        if (!urlSet) {
            return VIEW_NONE;
        }
        if (courseSkip) {   // a paired rider's Skip for this course (in memory): leave me alone until it matches or ends
            return VIEW_ADD;
        }
        if (active && onLong && anyTrack) {
            return VIEW_ADD;
        }
        if (!paired && (ack == SetupLogic.ACK_SKIP || (ack != SetupLogic.ACK_NONE && !winOpen))) {
            return VIEW_ADD;
        }
        if (active || !paired) {
            return VIEW_STEPS;
        }
        return VIEW_ADD;   // paired, no course: a tap shows the QR for the next GPX
    }

    // A tap in the profile area opens the setup screen: the tap line and the whole checklist. Never a matched profile.
    function tappable(v as Number, paired as Boolean) as Boolean {
        return v == VIEW_ADD || v == VIEW_STEPS;
    }

    // The one grey line of VIEW_ADD.
    function addLine(app as Boolean) as String {
        return app ? "Add the GPX in the phone app" : "Tap to add elevation & surface";
    }

    function rowState(row as Number, cur as Number) as Number {
        if (row == cur) {
            return ROW_CUR;
        }
        return (row > cur) ? ROW_PENDING : ROW_DONE;
    }

    function stepName(step as Number) as String {
        return (step == STEP_PHONE) ? "phone" : ((step == STEP_MATCH) ? "match" : "routes");
    }

    // What the checklist needs to know (set from the model and the ride state, once per frame).
    class StepCtx {
        var phone as Boolean = true;
        var paired as Boolean = false;
        var app as Boolean = false;       // the routes come from the Android app (PhoneApp): no QR
        var code as Boolean = false;      // a fresh pairing code is known
        var failed as Boolean = false;    // the last server fetch failed
        var active as Boolean = false;    // a course is active on the Edge
        var hasPos as Boolean = false;    // a GPS position is known
        var edge as Boolean = false;      // latched: the course is active, a position is known and the Edge reported a distance
        var asked as Boolean = false;     // the server answered since `edge` became true (and the answer was matched)
        var waiting as Boolean = false;   // the rider pressed Done on the QR within the last 10 min: a GPX may be on its way
    }

    // The current step: the first thing missing. No phone = Phone (the phone also pairs and uploads), else Route until the
    // Edge is ready, then Elevation. With the phone there it never goes back.
    function currentFor(c as StepCtx) as Number {
        if (!c.phone) {
            return STEP_PHONE;
        }
        return c.edge ? STEP_ROUTES : STEP_MATCH;
    }

    const PHONE_GRACE_MS = 5000;

    // Does the checklist count the phone as there? A phone that was there a moment ago (upAt = timer ms it was last seen
    // connected, null = never) still counts for PHONE_GRACE_MS: a short Bluetooth dropout must not move the list.
    function listPhone(real as Boolean, upAt as Number or Null, now as Number) as Boolean {
        return real || (upAt != null && now - upAt < PHONE_GRACE_MS);
    }

    // Left text of a row: one fixed word in every state (the dot says done / current / pending; the right text says why).
    function rowName(row as Number) as String {
        return (row == STEP_PHONE) ? "Phone" : ((row == STEP_MATCH) ? "Route" : "Elevation");
    }

    // Grey text at the right end of the current row; empty on done and pending rows. Seven texts in all, two more with the app.
    // Phone: "not connected". Route: "not selected" (no course), "waiting for GPS…", "loading…". Elevation (the QR pairs the Edge
    // and adds the GPX), first that applies: "no server" after a failed fetch; "waiting for GPX…" within 10 min of Done;
    // not paired: "tap for QR" with a fresh code, else "loading…"; paired: "loading…" until the server has answered, else
    // "tap for QR". A tap opens the QR screen whatever this says (Steps.tappable does not look at it).
    // With the Android app there is no QR and no tap: "open the phone app" when it does not answer, else "add it in the app".
    function rightText(row as Number, st as Number, c as StepCtx) as String {
        if (st != ROW_CUR) {
            return "";
        }
        if (row == STEP_PHONE) {
            return "not connected";
        }
        if (row == STEP_MATCH) {
            if (!c.active) {
                return "not selected";
            }
            return c.hasPos ? "loading…" : "waiting for GPS…";
        }
        if (c.app) {
            return c.failed ? "open the phone app" : (c.asked ? "add it in the app" : "loading…");
        }
        if (c.failed) {
            return "no server";
        }
        if (c.waiting) {
            return "waiting for GPX…";
        }
        if (c.paired) {
            return c.asked ? "tap for QR" : "loading…";
        }
        return c.code ? "tap for QR" : "loading…";
    }
}
