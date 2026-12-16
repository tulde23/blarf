// Part of Blarf's do-nothing stand-in for Google's upload library; see app/build.gradle.kts.
package com.google.android.datatransport;

public final class Encoding {
    private Encoding() {}

    public static Encoding of(String name) {
        return new Encoding();
    }
}
