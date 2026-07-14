import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../theme/app_colors.dart';
import '../models/food_item.dart';
import 'food_detail_screen.dart';
import '../services/yolo_service.dart';
import '../services/gemini_service.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  File? _selectedImage;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryGreen,
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                "Chụp hình\nmón ăn",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Image Display
                      _selectedImage != null 
                        ? Image.file(_selectedImage!, fit: BoxFit.cover)
                        : Container(
                            color: Colors.black87,
                            child: const Center(
                              child: Text(
                                "Chưa có ảnh\nHãy chụp hoặc tải lên",
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white54, fontSize: 16),
                              ),
                            ),
                          ),
                      
                      // Dark Overlay for scanning effect
                      Container(color: Colors.black.withOpacity(0.2)),

                      // Scanning Frame Brackets
                      Center(
                        child: SizedBox(
                          width: 250,
                          height: 250,
                          child: Stack(
                            children: [
                              _buildBracket(Alignment.topLeft),
                              _buildBracket(Alignment.topRight),
                              _buildBracket(Alignment.bottomLeft),
                              _buildBracket(Alignment.bottomRight),
                            ],
                          ),
                        ),
                      ),

                      // Action Buttons
                      if (_selectedImage != null)
                        Positioned(
                          top: 15,
                          left: 15,
                          child: _buildIconButton(Icons.close, () => setState(() => _selectedImage = null)),
                        ),
                      Positioned(
                        top: 15,
                        right: 15,
                        child: _buildIconButton(Icons.photo_library, () => _pickImage(ImageSource.gallery)),
                      ),
                      Positioned(
                        top: 15,
                        right: 65,
                        child: _buildIconButton(Icons.camera_alt, () => _pickImage(ImageSource.camera)),
                      ),
                      
                      // Simulate Scan Button
                      Positioned(
                        bottom: 30,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            onPressed: () async {
                              if (_selectedImage == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Vui lòng chụp hoặc tải ảnh lên trước!')),
                                );
                                return;
                              }

                              // Show loading indicator
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) => Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: const CircularProgressIndicator(color: AppColors.primaryGreen),
                                  ),
                                ),
                              );

                              try {
                                final yoloService = YoloService();
                                final geminiService = GeminiService();

                                // Step 1: Check connectivity (ưu tiên Gemini, timeout 5s)
                                bool online = false;
                                try {
                                  final result = await InternetAddress.lookup('generativelanguage.googleapis.com')
                                      .timeout(const Duration(seconds: 5));
                                  online = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
                                } catch (_) {
                                  // Thử lại với google.com nếu domain trên không resolve được
                                  try {
                                    final result = await InternetAddress.lookup('google.com')
                                        .timeout(const Duration(seconds: 5));
                                    online = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
                                  } catch (_) {}
                                }

                                FoodItem? foodResult;

                                if (online) {
                                  // 1. Ưu tiên số 1: Phân tích trực tiếp bằng Gemini AI khi Online
                                  print("Online - Đang ưu tiên phân tích trực tiếp bằng Gemini AI...");
                                  foodResult = await geminiService.analyzeFoodWithGemini(_selectedImage!);

                                  if (foodResult == null) {
                                    // 2. Dự phòng: Chạy YOLO nếu Gemini lỗi/trả về null
                                    print("Gemini AI lỗi hoặc không nhận diện được. Đang chuyển sang nhận diện YOLO...");
                                    await yoloService.loadModel();
                                    final detections = await yoloService.detectObjects(_selectedImage!);
                                    if (detections.isNotEmpty) {
                                      foodResult = yoloService.mapDetectionsToFoodItem(detections, _selectedImage!);
                                    }
                                  }
                                } else {
                                  // 3. Offline: Thử nhận diện bằng YOLO cục bộ
                                  print("Offline - Đang chạy nhận diện bằng mô hình YOLO cục bộ...");
                                  await yoloService.loadModel();
                                  final detections = await yoloService.detectObjects(_selectedImage!);
                                  if (detections.isNotEmpty) {
                                    foodResult = yoloService.mapDetectionsToFoodItem(detections, _selectedImage!);
                                  }
                                }

                                if (mounted) Navigator.pop(context); // Đóng vòng loading indicator

                                if (foodResult != null) {
                                  if (mounted) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => FoodDetailScreen(
                                          foodItem: foodResult!,
                                          imageFile: _selectedImage,
                                        ),
                                      ),
                                    );
                                  }
                                } else {
                                  // Nếu cả 2 đều thất bại (hoặc offline và YOLO không nhận diện được/chưa có model)
                                  if (mounted) {
                                    _showOfflineOptions(context);
                                  }
                                }
                              } catch (e) {
                                if (mounted) {
                                  Navigator.pop(context); // Đóng vòng loading indicator
                                  _showOfflineOptions(context);
                                }
                              }
                            },
                            child: const Text("Quét", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showOfflineOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.wifi_off_rounded, color: Colors.orange, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Chế độ ngoại tuyến (Offline)",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                "Không có internet hoặc máy chủ bận. Bạn có muốn chọn nhanh món ăn từ thực đơn phổ biến hoặc tự nhập thủ công?",
                style: TextStyle(color: Colors.black54, fontSize: 14),
              ),
              const SizedBox(height: 20),
              const Text(
                "Chọn nhanh món ăn phổ biến:",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              // Grid of popular dishes
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                childAspectRatio: 2.8,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  _buildPopularDishItem(context, "Pho", "🍜 Phở Bò"),
                  _buildPopularDishItem(context, "Banh-Mi", "🥖 Bánh Mì Thịt"),
                  _buildPopularDishItem(context, "Com-Tam", "🍛 Cơm Tấm Sườn"),
                  _buildPopularDishItem(context, "Bot Chien", "🍳 Bột Chiên"),
                  _buildPopularDishItem(context, "Bun", "🍜 Bún Bò Huế"),
                  _buildPopularDishItem(context, "Goi-Cuon", "🌯 Gỏi Cuốn"),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),
              // Custom entry button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context); // Close bottom sheet
                    _showManualInputDialog(context);
                  },
                  icon: const Icon(Icons.edit_note, color: Colors.white),
                  label: const Text("Tự nhập thủ công...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPopularDishItem(BuildContext context, String yoloClass, String displayName) {
    return InkWell(
      onTap: () {
        Navigator.pop(context); // Close bottom sheet
        final yoloService = YoloService();
        final foodItem = yoloService.mapDetectionsToFoodItem([
          DetectionResult(
            className: yoloClass,
            confidence: 1.0,
            xMin: 0, yMin: 0, xMax: 0, yMax: 0,
          )
        ], _selectedImage ?? File(""));
        
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FoodDetailScreen(
              foodItem: foodItem,
              imageFile: _selectedImage,
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          displayName,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.black87),
        ),
      ),
    );
  }

  void _showManualInputDialog(BuildContext context) {
    final nameController = TextEditingController();
    final calorieController = TextEditingController();
    final weightController = TextEditingController(text: "150");
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.edit_note, color: AppColors.primaryGreen),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "Nhập món ăn thủ công", 
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: "Tên món ăn",
                      hintText: "Ví dụ: Xôi xéo, Bánh bao...",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? "Vui lòng nhập tên món ăn" : null,
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: calorieController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Lượng Calo (kcal)",
                      hintText: "Ví dụ: 350",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return "Vui lòng nhập số calo";
                      if (double.tryParse(v) == null) return "Vui lòng nhập số hợp lệ";
                      return null;
                    },
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: weightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Khối lượng (gram)",
                      hintText: "Ví dụ: 150",
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return "Vui lòng nhập khối lượng";
                      if (double.tryParse(v) == null) return "Vui lòng nhập số hợp lệ";
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Hủy", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  final String name = nameController.text.trim();
                  final double calories = double.parse(calorieController.text);
                  final double weight = double.parse(weightController.text);

                  // Calculate balanced macronutrients automatically based on standard healthy ratio:
                  // 50% Carb, 30% Protein, 20% Fat
                  // Protein/Carb * 4 + Fat * 9 = Calories
                  final double carbs = (calories * 0.5) / 4.0;
                  final double protein = (calories * 0.3) / 4.0;
                  final double fat = (calories * 0.2) / 9.0;

                  final foodItem = FoodItem(
                    name: name,
                    healthScore: 6,
                    totalQuantityGrams: weight,
                    totalNutrition: Nutrition(
                      calories: calories,
                      protein: protein,
                      carbs: carbs,
                      fat: fat,
                    ),
                    ingredients: [
                      Ingredient(
                        name: "Thành phần chính",
                        quantityInGrams: weight,
                        nutrition: Nutrition(
                          calories: calories,
                          protein: protein,
                          carbs: carbs,
                          fat: fat,
                        ),
                      )
                    ],
                    imagePath: _selectedImage?.path ?? "",
                  );

                  Navigator.pop(context); // Close dialog
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => FoodDetailScreen(
                        foodItem: foodItem,
                        imageFile: _selectedImage,
                      ),
                    ),
                  );
                }
              },
              child: const Text("Xác nhận", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildBracket(Alignment alignment) {
    // Determine rotation based on corner
    int turns = 0;
    if (alignment == Alignment.topRight) turns = 1;
    if (alignment == Alignment.bottomRight) turns = 2;
    if (alignment == Alignment.bottomLeft) turns = 3;

    return Align(
      alignment: alignment,
      child: RotatedBox(
        quarterTurns: turns,
        child: CustomPaint(
          size: const Size(40, 40),
          painter: BracketPainter(),
        ),
      ),
    );
  }
}

class BracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(0, 20); // Corner radius
    path.quadraticBezierTo(0, 0, 20, 0);
    path.lineTo(size.width, 0);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
