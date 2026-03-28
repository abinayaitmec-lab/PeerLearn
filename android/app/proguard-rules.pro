-dontwarn com.facebook.imagepipeline.nativecode.WebpTranscoder
-dontwarn kotlinx.parcelize.Parcelize

-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses

-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }

# Jitsi Meet / React Native / SoLoader (release keeps)
-keep class com.facebook.react.** { *; }
-keep class com.facebook.react.devsupport.** { *; }
-keep class com.facebook.soloader.** { *; }
-keep class com.oney.WebRTCModule.** { *; }
-dontwarn com.facebook.react.**
-dontwarn com.facebook.soloader.**
-dontwarn com.oney.WebRTCModule.**

# Jitsi Meet (WebRTC) - keep classes used via reflection to avoid release crashes.
-keep class org.jitsi.** { *; }
-keep class org.webrtc.** { *; }
-dontwarn org.jitsi.**
-dontwarn org.webrtc.**
