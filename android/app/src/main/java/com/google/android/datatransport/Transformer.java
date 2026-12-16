// Part of Blarf's do-nothing stand-in for Google's upload library; see app/build.gradle.kts.
package com.google.android.datatransport;

public interface Transformer<T, U> {
    U apply(T value);
}
