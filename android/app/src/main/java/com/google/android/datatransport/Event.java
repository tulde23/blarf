// Part of Blarf's do-nothing stand-in for Google's upload library; see app/build.gradle.kts.
package com.google.android.datatransport;

public abstract class Event<T> {
    public static <T> Event<T> ofData(T payload) {
        return new Event<T>() {};
    }
}
