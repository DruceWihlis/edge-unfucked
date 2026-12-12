import Toybox.Lang;

// QR code as sent by the route server: "<n>;<hex rows joined>". n modules per side, each row ceil(n/4) hex digits,
// most significant bit first (leftmost module), left-padded to a whole number of digits. Pure data, no pixels.
module QrCode {
    const MIN_N = 21;   // version 1
    const MAX_N = 57;   // version 11: far more than a short URL ever needs; bounds the work on bad input

    // Validated rows (one hex string per module row) and the size, or null if the text is not a well-formed code.
    function parse(text as String or Null) as Dictionary or Null {
        if (text == null) {
            return null;
        }
        var sep = text.find(";");
        if (sep == null || sep < 1 || sep > 2) {
            return null;
        }
        var head = text.substring(0, sep);
        var n = (head != null) ? head.toNumber() : null;
        if (n == null || n < MIN_N || n > MAX_N || (n - 17) % 4 != 0) {
            return null;
        }
        var per = (n + 3) / 4;
        var body = text.substring(sep + 1, text.length());
        if (body == null || body.length() != per * n) {
            return null;
        }
        var chars = body.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            if (digit(chars[i]) < 0) {
                return null;
            }
        }
        var rows = new [n] as Array<String>;
        for (var r = 0; r < n; r++) {
            rows[r] = body.substring(r * per, (r + 1) * per) as String;
        }
        return {"n" => n, "rows" => rows};
    }

    function digit(c as Char) as Number {
        var v = c.toNumber();
        if (v >= 48 && v <= 57) {
            return v - 48;
        }
        if (v >= 97 && v <= 102) {
            return v - 87;
        }
        if (v >= 65 && v <= 70) {
            return v - 55;
        }
        return -1;
    }

    // Is the module at row r, column c (0 = left) dark?
    function dark(rows as Array<String>, n as Number, r as Number, c as Number) as Boolean {
        var s = rows[r];
        var bit = s.length() * 4 - n + c;   // index from the left in the padded row
        var d = digit(s.toCharArray()[bit / 4]);
        return ((d >> (3 - bit % 4)) & 1) == 1;
    }
}
