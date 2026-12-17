import Toybox.Lang;

// The Route field's way to say what the Edge knows and what is missing while no route profile is matched: which view
// the profile area shows and a short checklist (PHONE, PAIR, ROUTES, MATCH). Pure functions on plain values (no pixels,
// no state, unit tested). Foreground only: the background service (32 KB) never loads this. Drawing: StepsScreen.
module Steps {
    // What the profile area shows when no route is matched (and the setup screen is not up).
    const VIEW_SETUP = 0;     // the full-screen setup screen (drawn elsewhere)
    const VIEW_NOROUTE = 1;   // "No route"
    const VIEW_MATCHLINE = 2; // no server configured, course active: the MATCH text as one centred line
    const VIEW_NOPROFILE = 3; // "No elevation for this route" + progress bar (+ upload hint when paired)
    const VIEW_ADD_BAR = 4;   // course active: progress bar + "Tap to add elevation & surface"
    const VIEW_ADD = 5;       // no course: "No route" + "Tap to add elevation & surface"
    const VIEW_STEPS = 6;     // the checklist

    const STEP_PHONE = 0;
    const STEP_PAIR = 1;
    const STEP_ROUTES = 2;
    const STEP_MATCH = 3;

    const ROW_DONE = 0;       // filled cyan dot, grey text
    const ROW_CUR = 1;        // blinking dot, white text
    const ROW_PENDING = 2;    // dark dot, dim text with a neutral name
    const ROW_OFF = 3;        // dark dot, grey text (phone gone, but everything stored is enough)

    // Which view when no route is matched. courseSkip = a paired rider skipped adding a route for this course. winOpen = the 1 h window after Skip / Done / seen is open; onLong = on the
    // course for 30 s without a match; anyTrack = some stored route has a track. A matched profile never gets here
    // (it always wins); paired always wins over an earlier Skip.
    function view(showing as Boolean, urlSet as Boolean, paired as Boolean, ack as Number, winOpen as Boolean,
                  active as Boolean, onLong as Boolean, anyTrack as Boolean, courseSkip as Boolean) as Number {
        if (showing) {
            return VIEW_SETUP;
        }
        if (!urlSet) {
            return !active ? VIEW_NOROUTE : (onLong ? VIEW_NOPROFILE : VIEW_MATCHLINE);
        }
        if (courseSkip) {   // a paired rider's Skip for this course (in memory): leave me alone until it matches or ends
            return active ? VIEW_ADD_BAR : VIEW_NOROUTE;
        }
        if (active && onLong && anyTrack) {
            return VIEW_NOPROFILE;
        }
        if (!paired && (ack == SetupLogic.ACK_SKIP || (ack != SetupLogic.ACK_NONE && !winOpen))) {
            return active ? VIEW_ADD_BAR : VIEW_ADD;
        }
        if (active || !paired) {
            return VIEW_STEPS;
        }
        return VIEW_NOROUTE;
    }

    // A tap in the profile area opens the setup screen: waiting for the pairing, invited to add a profile, or (paired) to
    // see the QR again for the next upload: the whole checklist, and "no elevation for this route". Never a matched profile.
    function tappable(v as Number, paired as Boolean) as Boolean {
        return v == VIEW_ADD_BAR || v == VIEW_ADD || v == VIEW_STEPS || (v == VIEW_NOPROFILE && paired);
    }

    // Views of a course without server data: no bar, no "% done", the profile area collapses to one hint line
    // ("Tap to add elevation & surface" / "No elevation for this route") and the blocks are spread (RouteLayout.topsBare).
    function bare(v as Number) as Boolean {
        return v == VIEW_NOPROFILE || v == VIEW_ADD_BAR;
    }

    // The current step = the first one not done. Stored data is enough: paired with routes needs no phone.
    function current(phone as Boolean, paired as Boolean, nRoutes as Number) as Number {
        if (paired && nRoutes > 0) {
            return STEP_MATCH;
        }
        if (!phone) {
            return STEP_PHONE;
        }
        return paired ? STEP_ROUTES : STEP_PAIR;
    }

    function rowState(row as Number, cur as Number, phone as Boolean) as Number {
        if (row == cur) {
            return ROW_CUR;
        }
        if (row > cur) {
            return ROW_PENDING;
        }
        return (row == STEP_PHONE && !phone) ? ROW_OFF : ROW_DONE;
    }

    function stepName(step as Number) as String {
        return (step == STEP_PHONE) ? "phone" : ((step == STEP_PAIR) ? "pair" : ((step == STEP_ROUTES) ? "routes" : "match"));
    }

    // What the checklist needs to know (set from the model and the ride state, once per frame).
    class StepCtx {
        var phone as Boolean = true;
        var paired as Boolean = false;
        var code as Boolean = false;      // a pairing code is known
        var ack as Number = 0;            // SetupLogic.ACK_*
        var nRoutes as Number = 0;        // routes stored
        var failed as Boolean = false;    // the last server fetch failed
        var active as Boolean = false;    // a course is active on the Edge
        var hasPos as Boolean = false;    // a GPS position is known
        var ready as Boolean = false;     // the Edge reports a distance (to go or to the course)
        var away as Boolean = false;      // away from the course (off > OFF_MIN), nothing matched
        var url as Boolean = false;       // a route server is configured
        var poll as Number = 0;           // FgPoll.POLL_*: the field asks the server every few seconds itself
        var waiting as Boolean = false;   // the rider closed the QR (Done) a short while ago: a GPX may be on its way
    }

    // The course is known and the Edge is ready, the rider is away from it, nothing matched and a server exists: what is
    // missing is this course's GPX on the site, whatever other routes are stored.
    function missing(c as StepCtx) as Boolean {
        return c.url && c.paired && c.active && c.hasPos && c.ready && c.away;
    }

    // The current step of the checklist. When the route of this course is missing, stored routes do not count: an upload
    // needs the phone, then it is ROUTES; MATCH waits.
    function currentFor(c as StepCtx) as Number {
        if (missing(c)) {
            return c.phone ? STEP_ROUTES : STEP_PHONE;
        }
        if (!c.paired && c.ack == SetupLogic.ACK_DONE && c.phone && c.nRoutes == 0) {
            return STEP_ROUTES;   // Done = the rider scanned it: what is awaited now is the route (the Edge only learns that
                                  // the phone paired from the next server check), not the pairing
        }
        return current(c.phone, c.paired, c.nRoutes);
    }

    // The MATCH text, first that applies.
    function matchText(c as StepCtx) as String {
        if (!c.active) {
            return "Start the route on your Edge";
        }
        if (!c.hasPos) {
            return "Waiting for GPS";
        }
        if (!c.ready) {
            return "Edge is loading the course";
        }
        if (!c.away) {
            return "Matching your route";
        }
        return "No match yet, ride to the route";   // only without a server (with one, "away" is ROUTES' business)
    }

    // Left text of a row: one fixed word in every state (the dot says done / current / pending; the right text says why).
    function rowName(row as Number) as String {
        return (row == STEP_PHONE) ? "Phone" : ((row == STEP_PAIR) ? "Pairing" : ((row == STEP_ROUTES) ? "Elevation" : "Route"));
    }

    // The countdown to the next server check: "4:32 to check"; at 0 "checking". Empty when nothing is scheduled.
    function eta(sched as Boolean, secs as Number) as String {
        if (!sched) {
            return "";
        }
        return (secs <= 0) ? "checking" : FetchSchedule.countdown(secs) + " to check";
    }

    // The status word of the checklist: with the foreground poll running no 5 min countdown (it would be wrong): "waiting"
    // between tries, "checking" while a request is out; else eta().
    function etaFor(c as StepCtx, sched as Boolean, secs as Number) as String {
        if (c.poll != FgPoll.POLL_NONE) {
            return (c.poll == FgPoll.POLL_BUSY) ? "checking" : "waiting";
        }
        return eta(sched, secs);
    }

    // Grey text at the right end of a row: only the current row and the phone row when the phone is gone (ROW_OFF); empty on
    // done and pending rows. Phone: "not connected". Pairing: "no server" after a failed fetch, "tap for QR" while a code is
    // known (not after Done), else the countdown after Done, else "getting code". Elevation: "no server", the countdown
    // after Done (a GPX may be on its way), else "tap for QR". Route: why nothing is matched yet.
    // A tap opens the QR screen whatever this says (Steps.tappable does not look at it).
    function rightText(row as Number, st as Number, c as StepCtx, sched as Boolean, secs as Number) as String {
        if (row == STEP_PHONE) {
            return (st == ROW_CUR || st == ROW_OFF) ? "not connected" : "";
        }
        if (st != ROW_CUR) {
            return "";
        }
        if (row == STEP_ROUTES) {
            if (c.failed) {
                return "no server";
            }
            var w = c.waiting ? etaFor(c, sched, secs) : "";
            return (w.length() > 0) ? w : "tap for QR";
        }
        if (row == STEP_PAIR) {
            if (c.failed) {
                return "no server";
            }
            if (c.code && c.ack != SetupLogic.ACK_DONE) {
                return "tap for QR";
            }
            var e = (c.ack == SetupLogic.ACK_DONE) ? etaFor(c, sched, secs) : "";
            return (e.length() > 0) ? e : (c.code ? "tap for QR" : "getting code");
        }
        if (!c.active) {
            return "not started";
        }
        if (!c.hasPos) {
            return "waiting for GPS";
        }
        return c.ready ? "checking" : "loading";
    }
}
