import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img_lib;
import 'package:http/http.dart' as http;
import 'package:http/http.dart' as http;
import '../models/food_item.dart';
import 'gemini_service.dart';

class YoloService {
  static const String _modelPath = 'yolov5s.tflite';
  static const double _confidenceThreshold = 0.25;
  static const double _nmsThreshold = 0.45;
  static const int _inputSize = 640;
  static const int _numClasses = 6;

  Interpreter? _interpreter;
  bool _modelLoaded = false;

  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset(_modelPath);
      _modelLoaded = true;
      print("TFLite model loaded successfully");
    } catch (e) {
      print("Failed to load TFLite model: $e");
      _modelLoaded = false;
    }
  }

  bool get isModelLoaded => _modelLoaded;

  Future<List<DetectionResult>> detectObjects(File image) async {
    // 1. Cố gắng sử dụng TFLite cục bộ trước nếu mô hình được tải thành công
    if (!_modelLoaded || _interpreter == null) {
      print("Model TFLite chưa tải, đang tải...");
      await loadModel();
    }

    if (_modelLoaded && _interpreter != null) {
      try {
        print("Đang sử dụng mô hình TFLite cục bộ để nhận diện ngoại tuyến...");
        final imageBytes = await image.readAsBytes();
        final img = img_lib.decodeImage(imageBytes);
        if (img == null) return [];

        final resized = img_lib.copyResize(img, width: _inputSize, height: _inputSize);
        final input = _preprocessImage(resized);

        final outputShape = _interpreter!.getOutputTensor(0).shape;
        final output = Float32List(outputShape.reduce((a, b) => a * b));

        _interpreter!.run(input, output);

        return _postprocessOutput(output, img.width, img.height);
      } catch (e) {
        print("Lỗi khi suy luận TFLite: $e. Sẽ thử chuyển sang Roboflow Cloud API...");
      }
    }

    // 2. Chuyển hướng dự phòng sang Roboflow Cloud API nếu Online và không có mô hình cục bộ
    final online = await _isOnline();
    if (online) {
      print("Mô hình TFLite cục bộ không khả dụng (hoặc lỗi). Đang dự phòng sang Roboflow Cloud API...");
      try {
        final bytes = await image.readAsBytes();
        final base64Image = base64Encode(bytes);

        // Roboflow Configuration
        const String apiKey = "rf_DUgEpz13f9VS3vS4iiIPv7NafCF3";
        const String modelId = "fooddetection-jmqwp";
        const int version = 1;

        final url = Uri.parse(
          "https://detect.roboflow.com/$modelId/$version?api_key=$apiKey"
        );

        final response = await http.post(
          url,
          headers: {
            "Content-Type": "application/x-www-form-urlencoded",
          },
          body: base64Image,
        );

        if (response.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(response.body);
          final List<dynamic> predictions = data['predictions'];

          return predictions.map((p) {
            return DetectionResult(
              className: p['class'],
              confidence: p['confidence'],
              xMin: (p['x'] - p['width'] / 2) / data['image']['width'],
              yMin: (p['y'] - p['height'] / 2) / data['image']['height'],
              xMax: (p['x'] + p['width'] / 2) / data['image']['width'],
              yMax: (p['y'] + p['height'] / 2) / data['image']['height'],
            );
          }).toList();
        } else {
          print("Lỗi từ Roboflow Cloud API: ${response.body}");
        }
      } catch (e) {
        print("Lỗi khi gọi Roboflow dự phòng: $e");
      }
    } else {
      print("Đang ngoại tuyến (Offline) và không có sẵn mô hình TFLite cục bộ.");
    }

    // Trả về danh sách rỗng nếu cả hai đều thất bại (sẽ kích hoạt giao diện Offline Bottom Sheet ở UI)
    return [];
  }

  Float32List _preprocessImage(img_lib.Image image) {
    final input = Float32List(1 * _inputSize * _inputSize * 3);
    int idx = 0;
    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        final pixel = image.getPixel(x, y);
        input[idx++] = pixel.r / 255.0;
        input[idx++] = pixel.g / 255.0;
        input[idx++] = pixel.b / 255.0;
      }
    }
    return input;
  }

  List<DetectionResult> _postprocessOutput(
    List<double> output,
    int origWidth,
    int origHeight,
  ) {
    final predictions = <_Prediction>[];
    final numPredictions = output.length ~/ (5 + _numClasses);

    for (int i = 0; i < numPredictions; i++) {
      final offset = i * (5 + _numClasses);
      final cx = output[offset];
      final cy = output[offset + 1];
      final w = output[offset + 2];
      final h = output[offset + 3];
      final objConf = _sigmoid(output[offset + 4]);

      if (objConf < _confidenceThreshold) continue;

      double maxClassScore = 0;
      int classId = -1;
      for (int j = 0; j < _numClasses; j++) {
        final score = _sigmoid(output[offset + 5 + j]) * objConf;
        if (score > maxClassScore) {
          maxClassScore = score;
          classId = j;
        }
      }

      if (classId < 0 || maxClassScore < _confidenceThreshold) continue;

      predictions.add(_Prediction(
        x: (cx - w / 2) * origWidth,
        y: (cy - h / 2) * origHeight,
        w: w * origWidth,
        h: h * origHeight,
        confidence: maxClassScore,
        classId: classId,
      ));
    }

    final kept = _nms(predictions);

    return kept.map((p) {
      final classNames = ['Banh-Mi', 'Bot Chien', 'Bun', 'Com-Tam', 'Goi-Cuon', 'Pho'];
      return DetectionResult(
        className: classNames[p.classId],
        confidence: p.confidence,
        xMin: p.x,
        yMin: p.y,
        xMax: p.x + p.w,
        yMax: p.y + p.h,
      );
    }).toList();
  }

  double _sigmoid(double x) => 1 / (1 + exp(-x));

  List<_Prediction> _nms(List<_Prediction> predictions) {
    predictions.sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <_Prediction>[];

    while (predictions.isNotEmpty) {
      kept.add(predictions.first);
      predictions.removeAt(0);

      predictions.removeWhere((p) {
        final iou = _calculateIoU(kept.last, p);
        return iou > _nmsThreshold;
      });
    }

    return kept;
  }

  double _calculateIoU(_Prediction a, _Prediction b) {
    final x1 = max(a.x, b.x);
    final y1 = max(a.y, b.y);
    final x2 = min(a.x + a.w, b.x + b.w);
    final y2 = min(a.y + a.h, b.y + b.h);

    final intersection = max(0, x2 - x1) * max(0, y2 - y1);
    final union = a.w * a.h + b.w * b.h - intersection;

    return intersection / union;
  }

  Future<bool> _isOnline() async {
    try {
      final result = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 2));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  FoodItem mapDetectionsToFoodItem(List<DetectionResult> detections, File image) {
    if (detections.isEmpty) {
      return _createDefaultFood(image, "Không nhận diện được");
    }

    detections.sort((a, b) => b.confidence.compareTo(a.confidence));
    final topResult = detections.first;
    final String label = topResult.className;

    final localFood = GeminiService().findClosestFoodLocal(label.replaceAll('-', ' '));
    if (localFood != null) {
      return FoodItem(
        name: localFood.name,
        healthScore: 6,
        totalQuantityGrams: localFood.quantity,
        totalNutrition: Nutrition(
          calories: localFood.calories,
          protein: localFood.protein,
          carbs: localFood.carbs,
          fat: localFood.fat,
        ),
        imagePath: image.path,
        ingredients: [
          Ingredient(
            name: localFood.name,
            quantityInGrams: localFood.quantity,
            nutrition: Nutrition(
              calories: localFood.calories,
              protein: localFood.protein,
              carbs: localFood.carbs,
              fat: localFood.fat,
            ),
          ),
        ],
      );
    }

    return _createDefaultFood(image, label);
  }

  FoodItem _createDefaultFood(File image, String name) {
    return FoodItem(
      name: name,
      healthScore: 5,
      totalQuantityGrams: 100,
      totalNutrition: Nutrition(calories: 100, protein: 5, carbs: 10, fat: 5),
      imagePath: image.path,
      ingredients: [
        Ingredient(
          name: "Thành phần mặc định",
          quantityInGrams: 100,
          nutrition: Nutrition(calories: 100, protein: 5, carbs: 10, fat: 5),
        ),
      ],
    );
  }
}

class _Prediction {
  final double x, y, w, h, confidence;
  final int classId;

  _Prediction({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.confidence,
    required this.classId,
  });
}
