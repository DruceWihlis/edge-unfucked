package io.github.drucewihlis.edgephone;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Just enough JSON: objects are LinkedHashMap, arrays ArrayList, numbers Double. Plain Java, tested on the JVM. */
final class Json {
    private static final int MAX_DEPTH = 64;

    private final String s;
    private int i;

    private Json(String s) {
        this.s = s;
    }

    static Object parse(String text) {
        Json j = new Json(text);
        Object v = j.value(0);
        j.space();
        if (j.i != j.s.length()) {
            throw j.bad("trailing data");
        }
        return v;
    }

    static String write(Object v) {
        StringBuilder b = new StringBuilder();
        write(b, v, 0);
        return b.toString();
    }

    private IllegalArgumentException bad(String what) {
        return new IllegalArgumentException("bad JSON: " + what + " at " + i);
    }

    private void space() {
        while (i < s.length()) {
            char c = s.charAt(i);
            if (c != ' ' && c != '\t' && c != '\n' && c != '\r') {
                return;
            }
            i++;
        }
    }

    private char next() {
        space();
        if (i >= s.length()) {
            throw bad("unexpected end");
        }
        return s.charAt(i);
    }

    private Object value(int depth) {
        char c = next();
        if (c == '{' || c == '[') {
            if (depth >= MAX_DEPTH) {
                throw bad("too deep");
            }
            i++;
            return c == '{' ? object(depth + 1) : array(depth + 1);
        }
        if (c == '"') {
            return string();
        }
        if (s.startsWith("true", i)) {
            i += 4;
            return Boolean.TRUE;
        }
        if (s.startsWith("false", i)) {
            i += 5;
            return Boolean.FALSE;
        }
        if (s.startsWith("null", i)) {
            i += 4;
            return null;
        }
        return number();
    }

    private Object object(int depth) {
        LinkedHashMap<String, Object> m = new LinkedHashMap<String, Object>();
        if (next() == '}') {
            i++;
            return m;
        }
        while (true) {
            if (next() != '"') {
                throw bad("key expected");
            }
            String k = string();
            if (next() != ':') {
                throw bad("':' expected");
            }
            i++;
            m.put(k, value(depth));
            char c = next();
            i++;
            if (c == '}') {
                return m;
            }
            if (c != ',') {
                throw bad("',' expected");
            }
        }
    }

    private Object array(int depth) {
        ArrayList<Object> a = new ArrayList<Object>();
        if (next() == ']') {
            i++;
            return a;
        }
        while (true) {
            a.add(value(depth));
            char c = next();
            i++;
            if (c == ']') {
                return a;
            }
            if (c != ',') {
                throw bad("',' expected");
            }
        }
    }

    private String string() {
        StringBuilder b = new StringBuilder();
        i++;   // the opening quote
        while (i < s.length()) {
            char c = s.charAt(i++);
            if (c == '"') {
                return b.toString();
            }
            if (c < 0x20) {
                throw bad("control character in a string");
            }
            if (c != '\\') {
                b.append(c);
                continue;
            }
            if (i >= s.length()) {
                break;
            }
            char e = s.charAt(i++);
            if (e == '"' || e == '\\' || e == '/') {
                b.append(e);
            } else if (e == 'n') {
                b.append('\n');
            } else if (e == 't') {
                b.append('\t');
            } else if (e == 'r') {
                b.append('\r');
            } else if (e == 'b') {
                b.append('\b');
            } else if (e == 'f') {
                b.append('\f');
            } else if (e == 'u' && i + 4 <= s.length()) {
                int code = 0;
                for (int k = 0; k < 4; k++) {
                    int d = "0123456789abcdef".indexOf(Character.toLowerCase(s.charAt(i++)));
                    if (d < 0) {
                        throw bad("bad \\u escape");
                    }
                    code = code * 16 + d;
                }
                b.append((char) code);
            } else {
                throw bad("bad escape");
            }
        }
        throw bad("unterminated string");
    }

    private int digits() {
        int from = i;
        while (i < s.length() && s.charAt(i) >= '0' && s.charAt(i) <= '9') {
            i++;
        }
        return i - from;
    }

    private Double number() {
        int from = i;
        if (i < s.length() && s.charAt(i) == '-') {
            i++;
        }
        int first = i;
        int n = digits();
        if (n == 0 || (n > 1 && s.charAt(first) == '0')) {
            throw bad("bad value");
        }
        if (i < s.length() && s.charAt(i) == '.') {
            i++;
            if (digits() == 0) {
                throw bad("bad number");
            }
        }
        if (i < s.length() && (s.charAt(i) == 'e' || s.charAt(i) == 'E')) {
            i++;
            if (i < s.length() && (s.charAt(i) == '+' || s.charAt(i) == '-')) {
                i++;
            }
            if (digits() == 0) {
                throw bad("bad number");
            }
        }
        return Double.valueOf(s.substring(from, i));
    }

    private static void write(StringBuilder b, Object v, int depth) {
        if (v == null || v instanceof Boolean || v instanceof Integer || v instanceof Long) {
            b.append(v);
        } else if (v instanceof String) {
            quote(b, (String) v);
        } else if (v instanceof Double) {
            double d = ((Double) v).doubleValue();
            if (Double.isNaN(d) || Double.isInfinite(d)) {
                throw new IllegalArgumentException("not a JSON number");
            }
            if (d == Math.rint(d)) {
                b.append(new BigDecimal(d).toPlainString());
            } else {
                b.append(d);
            }
        } else if (depth >= MAX_DEPTH) {
            throw new IllegalArgumentException("too deep");
        } else if (v instanceof Map) {
            b.append('{');
            String sep = "";
            for (Map.Entry<?, ?> e : ((Map<?, ?>) v).entrySet()) {
                b.append(sep);
                quote(b, (String) e.getKey());
                b.append(':');
                write(b, e.getValue(), depth + 1);
                sep = ",";
            }
            b.append('}');
        } else if (v instanceof List) {
            b.append('[');
            String sep = "";
            for (Object o : (List<?>) v) {
                b.append(sep);
                write(b, o, depth + 1);
                sep = ",";
            }
            b.append(']');
        } else {
            throw new IllegalArgumentException("cannot write " + v.getClass().getName());
        }
    }

    private static void quote(StringBuilder b, String s) {
        b.append('"');
        for (int k = 0; k < s.length(); k++) {
            char c = s.charAt(k);
            if (c == '"' || c == '\\') {
                b.append('\\').append(c);
            } else if (c == '\n') {
                b.append("\\n");
            } else if (c == '\r') {
                b.append("\\r");
            } else if (c == '\t') {
                b.append("\\t");
            } else if (c == '\b') {
                b.append("\\b");
            } else if (c == '\f') {
                b.append("\\f");
            } else if (c < 0x20) {
                b.append(c < 0x10 ? "\\u000" : "\\u001").append(Integer.toHexString(c & 15));
            } else {
                b.append(c);
            }
        }
        b.append('"');
    }
}
