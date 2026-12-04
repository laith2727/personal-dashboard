# Der Release-Bau (R8) entfernt sonst Teile des Dokumentenscanners; er stürzt dann beim Öffnen ab.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
