import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/food_item.dart';
import '../config/app_config.dart';
import '../config/app_messages.dart';

class GeminiService {
  // Gemini: chỉ dùng cho phân tích ẢNH món ăn (vì có multimodal)
  static String get _geminiUrl => "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=${AppConfig.geminiApiKey}";

  // ── OpenRouter – dùng cho Chat AI và thông báo ──
  Future<String?> _openCodeChat(String prompt) async {
    try {
      final response = await http.post(
        Uri.parse(AppConfig.openRouterUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AppConfig.openRouterApiKey}',
          'HTTP-Referer': 'https://food-calo-app.local',
          'X-Title': 'Food Calo App',
        },
        body: jsonEncode({
          "model": AppConfig.openRouterModel,
          "messages": [
            {"role": "user", "content": prompt}
          ]
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        return data['choices'][0]['message']['content'] as String?;
      } else {
        print("OpenRouter API error: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      print("OpenRouter Error: $e");
    }
    return null;
  }

  Future<FoodItem?> analyzeFoodWithGemini(File image, {String? yoloLabel}) async {
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);

      final prompt = """
        Dựa trên hình ảnh thực tế và gợi ý từ model nhận diện (YOLO nhãn: ${yoloLabel ?? "Chưa rõ"}), hãy phân tích chi tiết:
        1. Ước lượng tổng trọng lượng (grams) dựa trên kích thước tô/đĩa trong ảnh.
        2. Xác định các thành phần thực tế (ví dụ: nếu có thêm rau sống, giá đậu, trứng, hành lá, ớt... mà dataset cơ bản có thể thiếu, hãy bổ sung vào).
        3. Tính toán Calo và dinh dưỡng dựa trên thực tế hình ảnh (Ví dụ: tô nhiều thịt hơn bình thường thì tăng calo thịt).

        Trả về kết quả JSON duy nhất:
        {
          "name": "Tên món ăn (Ví dụ: Phở Bò đặc biệt)",
          "healthScore": 1-10,
          "totalQuantityGrams": khối lượng thực tế ước tính,
          "totalNutrition": {
            "calories": calo,
            "protein": gram,
            "carbs": gram,
            "fat": gram
          },
          "ingredients": [
            {
              "name": "tên thành phần cụ thể",
              "quantityInGrams": khối lượng,
              "nutrition": {"calories": calo, "protein": g, "carbs": g, "fat": g}
            }
          ]
        }
        Lưu ý: Chỉ trả về JSON, không giải thích.
      """;

      final response = await http.post(
        Uri.parse(_geminiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [{
            "parts": [
              {"text": prompt},
              {"inline_data": {"mime_type": "image/jpeg", "data": base64Image}}
            ]
          }]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        String textResponse = data['candidates'][0]['content']['parts'][0]['text'];
        
        // Clean markdown
        textResponse = textResponse.replaceAll('```json', '').replaceAll('```', '').trim();
        
        final Map<String, dynamic> foodJson = jsonDecode(textResponse);
        
        if (foodJson['name'] == "Không rõ") return null;

        return FoodItem(
          name: foodJson['name'],
          healthScore: foodJson['healthScore'],
          totalQuantityGrams: (foodJson['totalQuantityGrams'] ?? 0).toDouble(),
          totalNutrition: Nutrition(
            calories: (foodJson['totalNutrition']['calories'] ?? 0).toDouble(),
            protein: (foodJson['totalNutrition']['protein'] ?? 0).toDouble(),
            carbs: (foodJson['totalNutrition']['carbs'] ?? 0).toDouble(),
            fat: (foodJson['totalNutrition']['fat'] ?? 0).toDouble(),
          ),
          imagePath: image.path,
          ingredients: (foodJson['ingredients'] as List).map((i) => Ingredient(
            name: i['name'],
            quantityInGrams: (i['quantityInGrams'] ?? 0).toDouble(),
            nutrition: Nutrition(
              calories: (i['nutrition']['calories'] ?? 0).toDouble(),
              protein: (i['nutrition']['protein'] ?? 0).toDouble(),
              carbs: (i['nutrition']['carbs'] ?? 0).toDouble(),
              fat: (i['nutrition']['fat'] ?? 0).toDouble(),
            ),
          )).toList(),
        );
      } else {
        print("Gemini API Error: ${response.body}");
      }
    } catch (e) {
      print("Gemini Service Error: $e");
    }
    return null;
  }

  Future<String> getTrendyNotification(String type, {String? customContext}) async {
    try {
      String context = "";
      if (customContext != null) {
        context = customContext;
      } else {
        if (type == "water") {
          context = "nhắc nhở người dùng uống nước";
        } else if (type == "over_calorie") {
          context = "cảnh báo người dùng đã ăn vượt mức calo cho phép";
        } else if (type == "check_calorie") {
          context = "nhắc người dùng chụp ảnh món ăn để kiểm tra calo";
        } else if (type == "weather_tip") {
          context = "đưa ra lời khuyên sức khỏe dựa trên thời tiết (nắng nóng/mưa lạnh)";
        } else if (type == "morning_greet") {
          context = "chào buổi sáng và truyền động lực bắt đầu ngày mới lành mạnh";
        } else if (type == "troll_reminder") {
          context = "trêu chọc nhẹ nhàng (troll) vì người dùng lười vận động hoặc quên log đồ ăn";
        } else if (type == "achievement") {
          context = "chúc mừng người dùng vừa đạt được một cột mốc hoặc huy hiệu sức khỏe";
        }
      }

      final prompt = """
        Thời gian hiện tại: Tháng 5 năm 2026.
        Hãy đóng vai một Gen Z Việt Nam thế hệ mới, rất "thấm" văn hóa mạng xã hội (đặc biệt là các bài đăng tự sự hài hước, dí dỏm, hơi suy hoặc tự trào trên Threads và TikTok).
        Hãy viết ĐÚNG 1 câu ngắn gọn, cực kỳ tự nhiên để $context.
        
        Yêu cầu về văn phong:
        - Viết tự nhiên như một người bạn thật sự đang nhắn tin hoặc đăng Threads (hơi lười viết hoa, dùng từ ngữ nói chuyện hằng ngày).
        - Sử dụng các tiếng lóng (slang), cách đặt câu thịnh hành của giới trẻ Việt Nam ở thời điểm hiện tại.
        - Tuyệt đối TRÁNH các từ lóng đã lỗi thời, sến súa (như "amazing good job", "ô mai gót", "xịn sò", "đỉnh chóp", "chủ tịch", "chơi hệ", "bắt trend",...).
        - Không kèm lời giải thích, chỉ trả về đúng 1 câu duy nhất.
      """;

      final text = await _openCodeChat(prompt);
      if (text != null) return text.trim();
    } catch (e) {
      print("Gemini Trendy Notification Error: $e");
    }
    return _getLocalFallback(type);
  }

  Future<String> getMealReminder(String mealType, {String? customContext}) async {
    try {
      final context = customContext ?? _getDefaultMealContext(mealType);
      final prompt = """
        Thời gian hiện tại: Tháng 5 năm 2026.
        Hãy đóng vai một Gen Z Việt Nam thế hệ mới.
        Hãy viết ĐÚNG 1 câu ngắn gọn, tự nhiên để $context.
        
        Yêu cầu văn phong:
        - Viết như bạn bè nhắn tin, dùng từ ngữ giới trẻ hiện tại.
        - TRÁNH từ lóng cũ như "xịn sò", "đỉnh chóp", "chủ tịch", "ômai gót".
        - Chỉ trả về 1 câu duy nhất, không giải thích.
      """;

      final text = await _openCodeChat(prompt);
      if (text != null) return text.trim();
    } catch (e) {
      print("Gemini Meal Reminder Error: $e");
    }
    return AppMessages.getRandomMealReminder(mealType);
  }

  String _getLocalFallback(String type) {
    switch (type) {
      case 'water': return AppMessages.getRandomWaterReminder();
      case 'over_calorie': return AppMessages.getRandomOverCalorieAlert();
      case 'check_calorie': return AppMessages.getRandomCheckCalorieReminder();
      case 'morning_greet': return "Chào buổi sáng! Hôm nay hãy bắt đầu với thật nhiều năng lượng nhé! ☀️";
      case 'weather_tip': return "Thời tiết hôm nay thất thường, nhớ giữ sức khỏe nha bạn ơi! 🌤️";
      case 'troll_reminder': return "Lười quên log đồ ăn hả? Mau lên app quét liền đi cậu! 📸";
      case 'achievement': return AppMessages.getRandomGoalAchieved();
      default: return "Đến giờ rồi bạn ơi! ✨";
    }
  }

  String _getDefaultMealContext(String mealType) {
    switch (mealType) {
      case 'breakfast': return "nhắc người dùng ăn bữa sáng đầy đủ dinh dưỡng, tạo động lực bắt đầu ngày mới";
      case 'lunch': return "nhắc người dùng ăn bữa trưa lành mạnh, cân đối dinh dưỡng";
      case 'afternoon': return "nhắc người dùng ăn bữa xế chiều nhẹ nhàng, tránh đồ ngọt nhiều calo";
      case 'dinner': return "nhắc người dùng ăn bữa tối nhẹ nhàng, tránh ăn quá no trước khi ngủ";
      default: return "nhắc người dùng ăn bữa ăn đúng giờ";
    }
  }

  // ===============================================================
  // CHAT AI: PHÂN LOẠI 3 CHẾ ĐỘ TỰ ĐỘNG
  // 1. Gợi ý địa điểm / quán ăn (TikTok/Threads trending)
  // 2. Nhập danh sách thành phần → tính tổng calo
  // 3. Tra cứu món đơn lẻ
  // ===============================================================
  Future<ChatResponse> chat(String message) async {
    try {
      final prompt = """
Bạn là trợ lý ẩm thực AI tích hợp trong app tracking calo của người Việt Nam, thế hệ Gen Z.
Thời điểm hiện tại: Tháng 5 năm 2026.

⚡ QUAN TRỌNG - XỬ LÝ TIẾNG VIỆT KHÔNG DẤU:
Người dùng thường nhập tiếng Việt KHÔNG DẤU. Hãy tự động nhận diện và hiểu đúng nghĩa:
- "pho bo" = "phở bò", "com tam" = "cơm tấm", "banh mi" = "bánh mì"
- "bun bo" = "bún bò", "bun cha" = "bún chả", "bun rieu" = "bún riêu"
- "ga nuong" = "gà nướng", "ga ran" = "gà rán", "thit kho" = "thịt kho"
- "tra sua" = "trà sữa", "ca phe" = "cà phê", "nuoc cam" = "nước cam"
- "goi cuon" = "gỏi cuốn", "cha gio" = "chả giò", "banh xeo" = "bánh xèo"
- "mi quang" = "mì Quảng", "hu tieu" = "hủ tiếu", "xoi" = "xôi"
- "quan an" = "quán ăn", "dia diem" = "địa điểm", "goi y" = "gợi ý"
Bất kỳ từ không dấu nào khác cũng hãy tự suy luận tương tự.

Phân loại tin nhắn người dùng vào 1 trong 3 trường hợp và xử lý theo đúng format:

═══════════════════════════════
TRƯỜNG HỢP 1 – GỢI Ý ĐỊA ĐIỂM / QUÁN ĂN
Nhận diện khi: người dùng hỏi về quán, địa điểm, nên ăn ở đâu, gợi ý quán, review.
Ví dụ: "gợi ý quán bún bò", "ăn gì ở Hà Nội ngon", "quán trà sữa nào hot", "đang viral trên tiktok"

→ Trả lời bằng văn bản tự nhiên, thân thiện, theo phong cách content creator ẩm thực Việt Nam đang hot trên TikTok/Threads.
→ Viết như đang review quán thật, không khô khan, có cảm xúc.
→ Gợi ý 3-5 địa điểm/quán có tên thực tế hoặc loại hình phổ biến (ghi rõ thành phố nếu người dùng đề cập), kèm lý do tại sao nên đến (ví dụ: "viral vì phần ăn to", "cmt TikTok toàn 5 sao", "queue dài cả tiếng mà vẫn worth it").
→ QUAN TRỌNG: Nếu người dùng yêu cầu một địa chỉ/khu vực cụ thể, BẮT BUỘC phải tìm các quán đúng tại địa điểm đó, hoặc gần cạnh nhất có thể (sai số bán kính tối đa 5km).
→ Phong cách: Gen Z Việt, dùng slang hiện tại tự nhiên, không sến, không cũ.
→ KHÔNG trả về JSON. Chỉ trả về văn bản, KHÔNG có ===JSON=== hay ===END===.

═══════════════════════════════
TRƯỜNG HỢP 2 – NHẬP DANH SÁCH THÀNH PHẦN MÓN ĂN
Nhận diện khi: người dùng liệt kê nhiều thành phần, nguyên liệu, hoặc nhiều món riêng lẻ cách nhau bằng dấu phẩy, "và", "với", "+".
Ví dụ: "cơm trắng, trứng ốp la, rau muống", "bún + thịt bò + giá đỗ + hành"

→ Tính tổng lượng dinh dưỡng cho toàn bộ các thành phần.
→ Đặt tên chung cho bữa ăn (tự nhiên, thực tế, ngắn gọn).
→ Trả về đúng format:
===JSON===
{"name": "tên bữa ăn tổng hợp", "quantity": tổng_gram, "calories": tổng_calo, "protein": tổng_protein, "carbs": tổng_carbs, "fat": tổng_fat}
===END===
Sau đó thêm 1 dòng tóm tắt thân thiện phía sau JSON.

═══════════════════════════════
TRƯỜNG HỢP 3 – TRA CỨU MÓN ĐƠN
Nhận diện khi: người dùng nhập tên 1 món ăn hoặc đồ uống, có thể kèm số lượng.
Ví dụ: "phở bò 1 tô", "bánh mì 200g", "cà phê sữa"

→ Trả về đúng format:
===JSON===
{"name": "tên món", "quantity": số_gam, "calories": calo, "protein": protein, "carbs": carbs, "fat": fat}
===END===
Và thêm 1 câu nhận xét sức khỏe vui vẻ, Gen Z phía sau.

═══════════════════════════════
Quy tắc chung:
- Số lượng mặc định nếu không rõ: 100g cho đồ ăn, 250ml cho đồ uống, 400g cho một tô bún/phở.
- Dùng dữ liệu dinh dưỡng chuẩn của Việt Nam.
- Văn phong luôn thân thiện, tự nhiên như bạn bè.

Tin nhắn người dùng: $message
""";

      final rawText = await _openCodeChat(prompt);
      if (rawText != null) {
        FoodParseResult? food;
        String displayText = rawText.trim();

        final jsonStart = rawText.indexOf('===JSON===');
        final jsonEnd = rawText.indexOf('===END===');

        if (jsonStart != -1 && jsonEnd != -1) {
          final jsonStr = rawText.substring(jsonStart + 10, jsonEnd).trim();
          try {
            final json = jsonDecode(jsonStr) as Map<String, dynamic>;
            food = FoodParseResult(
              name: json['name'] ?? '',
              quantity: (json['quantity'] ?? 0).toDouble(),
              calories: (json['calories'] ?? 0).toDouble(),
              protein: (json['protein'] ?? 0).toDouble(),
              carbs: (json['carbs'] ?? 0).toDouble(),
              fat: (json['fat'] ?? 0).toDouble(),
            );
          } catch (_) {}

          // Lấy phần text trước và sau JSON block
          final beforeJson = rawText.substring(0, jsonStart).trim();
          final afterJson = rawText.substring(jsonEnd + 9).trim();
          displayText = [beforeJson, afterJson].where((s) => s.isNotEmpty).join('\n').trim();
        }

        return ChatResponse(text: displayText, food: food);
      } else {
        print("OpenCode trả về null, dùng local fallback");
      }
    } catch (e) {
      print("Gemini Chat Error: $e");
    }
    return _localLookup(message);
  }

  FoodParseResult? findClosestFoodLocal(String input) {
    return _findClosestFood(input);
  }

  FoodParseResult? _findClosestFood(String input) {
    final query = removeVietnamese(input.toLowerCase().trim());
    FoodParseResult? best;
    int bestScore = 0;
    for (final entry in _foodDatabase) {
      int score = 0;
      for (final keyword in entry.keywords) {
        if (query.contains(keyword)) {
          score += keyword.length;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = entry.result;
      }
    }
    return best;
  }

  ChatResponse _localLookup(String message) {
    final food = _findClosestFood(message);
    if (food != null) {
      return ChatResponse(text: '', food: food);
    }
    return ChatResponse(text: 'Không tìm thấy thông tin "${message}". Thử lại với tên khác nhé!', food: null);
  }
}

String removeVietnamese(String str) {
  const replacements = {
    'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
    'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
    'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
    'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
    'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    'đ': 'd',
    'À': 'A', 'Á': 'A', 'Ả': 'A', 'Ã': 'A', 'Ạ': 'A',
    'Ă': 'A', 'Ằ': 'A', 'Ắ': 'A', 'Ẳ': 'A', 'Ẵ': 'A', 'Ặ': 'A',
    'Â': 'A', 'Ầ': 'A', 'Ấ': 'A', 'Ẩ': 'A', 'Ẫ': 'A', 'Ậ': 'A',
    'È': 'E', 'É': 'E', 'Ẻ': 'E', 'Ẽ': 'E', 'Ẹ': 'E',
    'Ê': 'E', 'Ề': 'E', 'Ế': 'E', 'Ể': 'E', 'Ễ': 'E', 'Ệ': 'E',
    'Ì': 'I', 'Í': 'I', 'Ỉ': 'I', 'Ĩ': 'I', 'Ị': 'I',
    'Ò': 'O', 'Ó': 'O', 'Ỏ': 'O', 'Õ': 'O', 'Ọ': 'O',
    'Ô': 'O', 'Ồ': 'O', 'Ố': 'O', 'Ổ': 'O', 'Ỗ': 'O', 'Ộ': 'O',
    'Ơ': 'O', 'Ờ': 'O', 'Ớ': 'O', 'Ở': 'O', 'Ỡ': 'O', 'Ợ': 'O',
    'Ù': 'U', 'Ú': 'U', 'Ủ': 'U', 'Ũ': 'U', 'Ụ': 'U',
    'Ư': 'U', 'Ừ': 'U', 'Ứ': 'U', 'Ử': 'U', 'Ữ': 'U', 'Ự': 'U',
    'Ỳ': 'Y', 'Ý': 'Y', 'Ỷ': 'Y', 'Ỹ': 'Y', 'Ỵ': 'Y',
    'Đ': 'D',
  };
  return str.split('').map((c) => replacements[c] ?? c).join('');
}

class _FoodEntry {
  final List<String> keywords;
  final FoodParseResult result;
  const _FoodEntry(this.keywords, this.result);
}

const List<_FoodEntry> _foodDatabase = [
  _FoodEntry(['pho', 'phở'], FoodParseResult(name: 'Phở bò', quantity: 400, calories: 350, protein: 20, carbs: 45, fat: 8)),
  _FoodEntry(['bun bo', 'bún bò', 'bun bo hue', 'bún bò huế'], FoodParseResult(name: 'Bún bò Huế', quantity: 400, calories: 380, protein: 22, carbs: 48, fat: 10)),
  _FoodEntry(['bun cha', 'bún chả'], FoodParseResult(name: 'Bún chả', quantity: 350, calories: 420, protein: 18, carbs: 50, fat: 14)),
  _FoodEntry(['com tam', 'cơm tấm', 'com tam suon', 'cơm tấm sườn'], FoodParseResult(name: 'Cơm tấm sườn', quantity: 350, calories: 480, protein: 22, carbs: 60, fat: 16)),
  _FoodEntry(['com rang', 'cơm rang', 'com chien', 'cơm chiên'], FoodParseResult(name: 'Cơm rang', quantity: 300, calories: 420, protein: 12, carbs: 55, fat: 18)),
  _FoodEntry(['banh mi', 'bánh mì'], FoodParseResult(name: 'Bánh mì', quantity: 200, calories: 280, protein: 10, carbs: 38, fat: 8)),
  _FoodEntry(['banh mi thit', 'bánh mì thịt'], FoodParseResult(name: 'Bánh mì thịt', quantity: 250, calories: 350, protein: 14, carbs: 40, fat: 12)),
  _FoodEntry(['hu tieu', 'hủ tiếu'], FoodParseResult(name: 'Hủ tiếu', quantity: 400, calories: 320, protein: 16, carbs: 44, fat: 6)),
  _FoodEntry(['mi quang', 'mì quảng'], FoodParseResult(name: 'Mì Quảng', quantity: 350, calories: 370, protein: 18, carbs: 46, fat: 12)),
  _FoodEntry(['mi xao', 'mì xào', 'mi xao bo', 'mì xào bò'], FoodParseResult(name: 'Mì xào bò', quantity: 300, calories: 400, protein: 18, carbs: 48, fat: 16)),
  _FoodEntry(['goi cuon', 'gỏi cuốn'], FoodParseResult(name: 'Gỏi cuốn', quantity: 150, calories: 90, protein: 6, carbs: 12, fat: 2)),
  _FoodEntry(['cha gio', 'chả giò', 'nem ran', 'nem rán'], FoodParseResult(name: 'Chả giò', quantity: 100, calories: 250, protein: 8, carbs: 20, fat: 16)),
  _FoodEntry(['com ga', 'cơm gà', 'com ga xoi', 'cơm gà xối'], FoodParseResult(name: 'Cơm gà', quantity: 300, calories: 420, protein: 24, carbs: 50, fat: 14)),
  _FoodEntry(['com suon', 'cơm sườn'], FoodParseResult(name: 'Cơm sườn', quantity: 350, calories: 460, protein: 20, carbs: 58, fat: 15)),
  _FoodEntry(['lau', 'lẩu'], FoodParseResult(name: 'Lẩu', quantity: 500, calories: 350, protein: 22, carbs: 25, fat: 18)),
  _FoodEntry(['bun rieu', 'bún riêu'], FoodParseResult(name: 'Bún riêu', quantity: 400, calories: 320, protein: 18, carbs: 44, fat: 8)),
  _FoodEntry(['chao', 'cháo'], FoodParseResult(name: 'Cháo', quantity: 300, calories: 180, protein: 8, carbs: 30, fat: 3)),
  _FoodEntry(['xoi', 'xôi'], FoodParseResult(name: 'Xôi', quantity: 200, calories: 350, protein: 8, carbs: 52, fat: 12)),
  _FoodEntry(['banh cuon', 'bánh cuốn'], FoodParseResult(name: 'Bánh cuốn', quantity: 200, calories: 240, protein: 10, carbs: 36, fat: 6)),
  _FoodEntry(['banh xeo', 'bánh xèo'], FoodParseResult(name: 'Bánh xèo', quantity: 200, calories: 320, protein: 10, carbs: 30, fat: 18)),
  _FoodEntry(['bot chien', 'bột chiên'], FoodParseResult(name: 'Bột chiên', quantity: 200, calories: 350, protein: 4, carbs: 40, fat: 20)),
  _FoodEntry(['trung', 'trứng'], FoodParseResult(name: 'Trứng ốp la', quantity: 100, calories: 155, protein: 13, carbs: 1, fat: 11)),
  _FoodEntry(['rau', 'rau muong', 'rau muống'], FoodParseResult(name: 'Rau muống luộc', quantity: 150, calories: 30, protein: 3, carbs: 5, fat: 0.3)),
  _FoodEntry(['thit kho', 'thịt kho', 'thit kho tau', 'thịt kho tàu'], FoodParseResult(name: 'Thịt kho tàu', quantity: 150, calories: 350, protein: 18, carbs: 10, fat: 28)),
  _FoodEntry(['ca', 'ca kho', 'cá', 'cá kho'], FoodParseResult(name: 'Cá kho tộ', quantity: 150, calories: 220, protein: 24, carbs: 2, fat: 14)),
  _FoodEntry(['canh', 'canh chua'], FoodParseResult(name: 'Canh chua', quantity: 250, calories: 60, protein: 4, carbs: 8, fat: 1)),
  _FoodEntry(['mi tom', 'mì tôm'], FoodParseResult(name: 'Mì tôm', quantity: 200, calories: 280, protein: 8, carbs: 40, fat: 10)),
  _FoodEntry(['pizza'], FoodParseResult(name: 'Pizza', quantity: 200, calories: 480, protein: 16, carbs: 50, fat: 22)),
  _FoodEntry(['burger', 'hamburger'], FoodParseResult(name: 'Burger', quantity: 200, calories: 450, protein: 20, carbs: 38, fat: 24)),
  _FoodEntry(['salad', 'sa lat', 'xà lách'], FoodParseResult(name: 'Salad rau', quantity: 200, calories: 80, protein: 3, carbs: 10, fat: 4)),
  _FoodEntry(['suon nuong', 'sườn nướng'], FoodParseResult(name: 'Sườn nướng', quantity: 200, calories: 380, protein: 22, carbs: 8, fat: 28)),
  _FoodEntry(['bap', 'ngô', 'bap luoc', 'ngô luộc'], FoodParseResult(name: 'Bắp luộc', quantity: 200, calories: 180, protein: 6, carbs: 36, fat: 2)),
  _FoodEntry(['khoai tay chien', 'khoai tây chiên', 'french fries', 'khoai tay'], FoodParseResult(name: 'Khoai tây chiên', quantity: 150, calories: 350, protein: 4, carbs: 40, fat: 20)),
  _FoodEntry(['com', 'cơm trắng'], FoodParseResult(name: 'Cơm trắng', quantity: 200, calories: 230, protein: 4, carbs: 50, fat: 0.5)),
  _FoodEntry(['ga nuong', 'gà nướng'], FoodParseResult(name: 'Gà nướng', quantity: 200, calories: 280, protein: 26, carbs: 2, fat: 18)),
  _FoodEntry(['ga ran', 'gà rán'], FoodParseResult(name: 'Gà rán', quantity: 200, calories: 380, protein: 20, carbs: 15, fat: 28)),
  _FoodEntry(['bun thit nuong', 'bún thịt nướng'], FoodParseResult(name: 'Bún thịt nướng', quantity: 350, calories: 400, protein: 18, carbs: 50, fat: 12)),
  _FoodEntry(['nem nuong', 'nem nướng'], FoodParseResult(name: 'Nem nướng', quantity: 150, calories: 280, protein: 14, carbs: 18, fat: 16)),
  _FoodEntry(['banh trang tron', 'bánh tráng trộn'], FoodParseResult(name: 'Bánh tráng trộn', quantity: 150, calories: 250, protein: 5, carbs: 30, fat: 14)),
  _FoodEntry(['chè', 'che'], FoodParseResult(name: 'Chè', quantity: 200, calories: 200, protein: 2, carbs: 40, fat: 4)),
  _FoodEntry(['sua chua', 'sữa chua', 'yaourt'], FoodParseResult(name: 'Sữa chua', quantity: 100, calories: 60, protein: 3, carbs: 8, fat: 2)),
  _FoodEntry(['banh flan', 'flan'], FoodParseResult(name: 'Bánh flan', quantity: 100, calories: 150, protein: 4, carbs: 18, fat: 6)),
  _FoodEntry(['tra sua', 'trà sữa', 'tra sua tran chau', 'trà sữa trân châu'], FoodParseResult(name: 'Trà sữa trân châu', quantity: 500, calories: 350, protein: 2, carbs: 60, fat: 12)),
  _FoodEntry(['ca phe', 'cà phê', 'cafe'], FoodParseResult(name: 'Cà phê đen', quantity: 250, calories: 5, protein: 0.5, carbs: 0, fat: 0)),
  _FoodEntry(['ca phe sua', 'cà phê sữa', 'cafe sua'], FoodParseResult(name: 'Cà phê sữa', quantity: 250, calories: 120, protein: 3, carbs: 18, fat: 4)),
  _FoodEntry(['nuoc cam', 'nước cam', 'cam vat'], FoodParseResult(name: 'Nước cam ép', quantity: 250, calories: 110, protein: 1, carbs: 25, fat: 0)),
  _FoodEntry(['nuoc ngot', 'nước ngọt', 'coca', 'pepsi', 'sting'], FoodParseResult(name: 'Nước ngọt có ga', quantity: 330, calories: 140, protein: 0, carbs: 35, fat: 0)),
  _FoodEntry(['bia'], FoodParseResult(name: 'Bia', quantity: 330, calories: 150, protein: 1, carbs: 12, fat: 0)),
];

class FoodParseResult {
  final String name;
  final double quantity;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const FoodParseResult({
    required this.name,
    required this.quantity,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
}

class ChatResponse {
  final String text;
  final FoodParseResult? food;

  ChatResponse({required this.text, this.food});
}
