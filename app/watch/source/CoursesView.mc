import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// One screen: what is going on, or the courses that are on the watch now.
class CoursesView extends WatchUi.View {
    private const GREY = 0xAAAAAA;
    private const GREEN = 0x55FF55;
    private const ORANGE = 0xFFAA00;
    private var _sync as CourseSync;
    private var _started as Boolean = false;

    function initialize(sync as CourseSync) {
        View.initialize();
        _sync = sync;
    }

    function onShow() as Void {
        if (!_started) {
            _started = true;
            _sync.start();
        }
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var n = _sync.names.size();
        switch (_sync.state) {
            case CourseSync.ASKING:
                lines(dc, "Asking the phone…", GREY, [] as Array<String>);
                break;
            case CourseSync.LOADING:
                lines(dc, n + " of " + _sync.total + " on your watch…", GREY, _sync.names);
                break;
            case CourseSync.DONE:
                lines(dc, n == 0 ? "No courses" : n + (n == 1 ? " course" : " courses"), GREEN, _sync.names);
                break;
            case CourseSync.NOT_USED:
                lines(dc, "No routes yet", ORANGE, ["Add a GPX", "in Unf*cked", "on your phone"] as Array<String>);
                break;
            default:
                lines(dc, "That didn't work", ORANGE, ["Open Unf*cked", "on your phone,", "then press START", _sync.code + " error"] as Array<String>);
                break;
        }
    }

    // A title and up to five lines, as one block in the middle of the round screen.
    private function lines(dc as Dc, title as String, color as Number, text as Array<String>) as Void {
        var font = Graphics.FONT_TINY;
        var h = dc.getFontHeight(font);
        var x = dc.getWidth() / 2;
        var y = (dc.getHeight() - h * (text.size() + 1)) / 2;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, title, Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < text.size(); i++) {
            y += h;
            dc.drawText(x, y, font, cut(dc, text[i], font, room(dc, y, h)), Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // The width of the round screen at the edge of this line that is further from the middle.
    private function room(dc as Dc, y as Number, h as Number) as Number {
        var r = dc.getWidth() / 2;
        var up = (r - y).abs();
        var down = (y + h - r).abs();
        var d = up > down ? up : down;
        return d >= r ? 0 : (2 * Math.sqrt(r * r - d * d)).toNumber() - 16;
    }

    private function cut(dc as Dc, s as String, font as FontDefinition, width as Number) as String {
        if (dc.getTextWidthInPixels(s, font) <= width) {
            return s;
        }
        var n = s.length();
        while (n > 1 && dc.getTextWidthInPixels(s.substring(0, n) + "…", font) > width) {
            n--;
        }
        return s.substring(0, n) + "…";
    }
}

class CoursesDelegate extends WatchUi.BehaviorDelegate {
    private var _sync as CourseSync;

    function initialize(sync as CourseSync) {
        BehaviorDelegate.initialize();
        _sync = sync;
    }

    // START or a tap: once more.
    function onSelect() as Boolean {
        _sync.start();
        return true;
    }
}
