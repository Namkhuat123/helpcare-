=== HƯỚNG DẪN ĐẶT FILE MODEL YOLOv5 ===

1. Train model trên Colab (xem hướng dẫn trong /project/train_food_ai_colab.py)
2. Export ra TFLite: python export.py --weights best.pt --include tflite --img 640
3. Copy file best-fp16.tflite vào thư mục assets/ này
4. Đổi tên thành: food_ai_model.tflite
5. Build lại Flutter app
