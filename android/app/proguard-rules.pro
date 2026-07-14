# ProGuard rules for food_calo_app

# TensorFlow Lite
-dontwarn org.tensorflow.lite.gpu.GpuDelegateFactory$Options
-dontwarn org.tensorflow.lite.**
-keep class org.tensorflow.lite.** { *; }
