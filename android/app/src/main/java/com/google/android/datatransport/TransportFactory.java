// Part of Blarf's do-nothing stand-in for Google's upload library; see app/build.gradle.kts.
package com.google.android.datatransport;

public interface TransportFactory {
    <T> Transport<T> getTransport(String name, Class<T> payloadType, Encoding encoding, Transformer<T, byte[]> transformer);
}
