package io.github.drucewihlis.edgephone;

import java.io.CharConversionException;
import java.io.IOException;
import java.io.InputStream;
import java.io.StringReader;
import java.io.UnsupportedEncodingException;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import javax.xml.parsers.ParserConfigurationException;
import javax.xml.parsers.SAXParser;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.Attributes;
import org.xml.sax.InputSource;
import org.xml.sax.SAXException;
import org.xml.sax.ext.DefaultHandler2;

/** GPX -> points, the same as parse_gpx in server/gpxprofile.py: trkpt preferred, rtept as fallback. */
final class Gpx {
    static final class Track {
        List<double[]> pts;   // {lat, lon, ele}, ele = NaN when missing
        String name;          // may be null
    }

    static final class BadGpx extends Exception {
        final boolean noElevation;

        BadGpx(String message) {
            this(message, false);
        }

        BadGpx(String message, boolean noElevation) {
            super(message);
            this.noElevation = noElevation;
        }
    }

    static Track parse(InputStream in) throws IOException, BadGpx {
        Handler h = new Handler();
        try {
            SAXParserFactory f = SAXParserFactory.newInstance();
            f.setNamespaceAware(true);
            feature(f, "http://xml.org/sax/features/external-general-entities");
            feature(f, "http://xml.org/sax/features/external-parameter-entities");
            SAXParser p = f.newSAXParser();
            // without this a DOCTYPE could not be seen: no parsing then
            p.setProperty("http://xml.org/sax/properties/lexical-handler", h);
            p.parse(in, h);
        } catch (SAXException e) {
            throw new BadGpx("not a GPX file");
        } catch (ParserConfigurationException e) {
            throw new BadGpx("no XML parser");
        } catch (CharConversionException e) {
            throw new BadGpx("bad encoding");
        } catch (UnsupportedEncodingException e) {
            throw new BadGpx("unknown encoding");
        } catch (RuntimeException e) {
            throw new BadGpx("not a GPX file");
        }
        List<double[]> pts = null;
        for (int w = 0; w < 2 && pts == null; w++) {
            if (h.bad[w]) {
                throw new BadGpx("bad coordinate or elevation");
            }
            if (h.points.get(w).size() >= 2) {
                pts = h.points.get(w);
            }
        }
        if (pts == null) {
            throw new BadGpx("no usable trkpt/rtept (need at least 2) in GPX");
        }
        Track t = new Track();
        t.pts = pts;
        t.name = h.names[0] != null ? h.names[0] : h.names[1] != null ? h.names[1] : h.names[2];
        return t;
    }

    private static void feature(SAXParserFactory f, String name) {
        try {
            f.setFeature(name, false);
        } catch (Exception e) {
            // not supported here: resolveEntity and startDTD still protect
        }
    }

    // what Python's float() takes, without "inf" and "nan": the range check refuses those anyway
    private static final Pattern NUMBER = Pattern.compile(
            "[+-]?(\\d(_?\\d)*(\\.(\\d(_?\\d)*)?)?|\\.\\d(_?\\d)*)([eE][+-]?\\d(_?\\d)*)?");

    private static boolean space(char c) {
        return Character.isWhitespace(c) || Character.isSpaceChar(c) || c == 0x85;
    }

    private static String strip(CharSequence s) {
        int a = 0;
        int b = s.length();
        while (a < b && space(s.charAt(a))) {
            a++;
        }
        while (b > a && space(s.charAt(b - 1))) {
            b--;
        }
        return s.subSequence(a, b).toString();
    }

    /** NaN = not a number. */
    private static double number(String s) {
        if (s == null) {
            return Double.NaN;
        }
        String t = strip(s);
        return NUMBER.matcher(t).matches() ? Double.parseDouble(t.replace("_", "")) : Double.NaN;
    }

    private static final class Node {
        String tag;
        StringBuilder text;    // collected only for <ele> and <name>, up to the first child
        boolean closedText;
        double[] point;        // of a trkpt / rtept
        int want = -1;         // 0 trkpt, 1 rtept
    }

    private static final class Handler extends DefaultHandler2 {
        final List<List<double[]>> points = new ArrayList<List<double[]>>();
        final boolean[] bad = new boolean[2];
        final String[] names = new String[3];   // trk, rte, metadata
        private final ArrayList<Node> stack = new ArrayList<Node>();

        Handler() {
            points.add(new ArrayList<double[]>());
            points.add(new ArrayList<double[]>());
        }

        @Override
        public void startDTD(String name, String publicId, String systemId) throws SAXException {
            throw new SAXException("DOCTYPE is not allowed");
        }

        @Override
        public InputSource resolveEntity(String name, String publicId, String baseURI, String systemId) {
            return new InputSource(new StringReader(""));
        }

        @Override
        public void startElement(String uri, String localName, String qName, Attributes a) {
            Node n = new Node();
            n.tag = localName != null && localName.length() > 0 ? localName : qName.substring(qName.lastIndexOf(':') + 1);
            Node parent = stack.isEmpty() ? null : stack.get(stack.size() - 1);
            if (parent != null) {
                parent.closedText = true;
            }
            if (n.tag.equals("trkpt") || n.tag.equals("rtept")) {
                n.want = n.tag.equals("trkpt") ? 0 : 1;
                double lat = number(a.getValue("lat"));
                double lon = number(a.getValue("lon"));
                if (!(-90 <= lat && lat <= 90 && -180 <= lon && lon <= 180)) {
                    bad[n.want] = true;
                }
                n.point = new double[] {lat, lon, Double.NaN};
                points.get(n.want).add(n.point);
            }
            if (n.tag.equals("ele") && parent != null && parent.point != null || n.tag.equals("name") && parent != null) {
                n.text = new StringBuilder();
            }
            stack.add(n);
        }

        @Override
        public void characters(char[] ch, int start, int length) {
            if (!stack.isEmpty()) {
                Node n = stack.get(stack.size() - 1);
                if (n.text != null && !n.closedText) {
                    n.text.append(ch, start, length);
                }
            }
        }

        @Override
        public void endElement(String uri, String localName, String qName) {
            Node n = stack.remove(stack.size() - 1);
            if (n.text == null) {
                return;
            }
            Node parent = stack.get(stack.size() - 1);
            String text = strip(n.text);
            if (text.length() == 0) {
                return;
            }
            if (n.tag.equals("ele")) {
                double e = number(text);
                if (!(-1000 <= e && e <= 9000)) {
                    bad[parent.want] = true;
                }
                parent.point[2] = e;
            } else {
                int k = parent.tag.equals("trk") ? 0 : parent.tag.equals("rte") ? 1 : parent.tag.equals("metadata") ? 2 : -1;
                if (k >= 0 && names[k] == null) {
                    names[k] = text;
                }
            }
        }
    }
}
