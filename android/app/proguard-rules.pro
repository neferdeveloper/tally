# Flutter & ML Kit Proguard Rules
-dontwarn com.google.mlkit.**
-dontwarn com.google_mlkit_text_recognition.**
-dontwarn com.google_mlkit_document_scanner.**
-dontwarn com.google.android.gms.**

-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep interface com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_document_scanner.** { *; }
-keep interface com.google_mlkit_document_scanner.** { *; }
-keep class com.google.android.gms.** { *; }
-keep interface com.google.android.gms.** { *; }
