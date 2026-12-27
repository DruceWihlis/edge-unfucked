package io.github.drucewihlis.edgephone;

/** The name of a mobile network from TelephonyManager's numbers. No Android classes, so it is tested on a plain JVM. */
final class Network {
    /** type = NETWORK_TYPE_*, override = TelephonyDisplayInfo.OVERRIDE_NETWORK_TYPE_*; "" = unknown (or Wi-Fi calling). */
    static String name(int type, int override) {
        switch (type) {
            case 20:                                   // NR
                return "5G";
            case 13:                                   // LTE; 3, 4, 5 = 5G on top of it
                return override >= 3 && override <= 5 ? "5G" : "4G";
            case 3: case 5: case 6: case 8: case 9: case 10: case 12: case 14: case 15: case 17:
                return "3G";
            case 1: case 2: case 4: case 7: case 11: case 16:
                return "2G";
            default:
                return "";
        }
    }

    private Network() {
    }
}
