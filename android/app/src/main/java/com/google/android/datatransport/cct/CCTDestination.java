// Part of Blarf's do-nothing stand-in for Google's upload library; see app/build.gradle.kts.
package com.google.android.datatransport.cct;

import com.google.android.datatransport.runtime.Destination;

public final class CCTDestination implements Destination {
    public static final CCTDestination INSTANCE = new CCTDestination();
}
