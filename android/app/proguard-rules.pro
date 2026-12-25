# valhalla-mobile reads and writes its config and responses with Moshi's
# Kotlin reflection adapter, and native code calls back into it by name.
-keep class com.valhalla.** { *; }
-keep class com.osrm.** { *; }
-keep class kotlin.Metadata { *; }
-keepattributes Signature, *Annotation*, InnerClasses, EnclosingMethod
