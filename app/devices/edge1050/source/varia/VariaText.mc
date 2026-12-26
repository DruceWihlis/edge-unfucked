import Toybox.Lang;

// The names of the SDK for the numbers a light and a radar report.
module VariaText {
    function pick(names as Array<String>, i as Number, none as String) as String {
        return (i >= 0 && i < names.size()) ? names[i] : none;
    }

    function mode(m as Number) as String {
        if (m >= 59 && m <= 63) {
            return "custom " + (64 - m);
        }
        return pick(["off", "steady 81-100", "steady 61-80", "steady 41-60", "steady 21-40", "steady 0-20", "slow flash", "fast flash",
                     "random flash", "auto", "left + steady", "left", "right + steady", "right", "hazard"] as Array<String>, m, "mode " + m);
    }

    function network(n as Number) as String {
        return pick(["not formed", "forming…", "formed"] as Array<String>, n, "no access");
    }

    function light(t as Number) as String {
        return pick(["headlight", "type 1", "tail light", "signals", "left signal", "right signal", "type 6", "other light"] as Array<String>, t, "no light");
    }

    function battery(b as Number) as String {
        return pick(["status 0", "new", "good", "ok", "low", "critical", "status 6", "invalid"] as Array<String>, b, "nothing received");
    }

    function device(d as Number) as String {
        return pick(["dead", "closed", "searching…", "connected"] as Array<String>, d, "no access");
    }

    function car(range as Float, speed as Float, threat as Number, side as Number) as String {
        return range.format("%d") + " m · " + (speed * 3.6).format("%d") + " km/h · " + ((threat == 2) ? "fast" : "approaching")
               + ((side == 1) ? " · right" : ((side == 2) ? " · left" : ""));
    }
}
