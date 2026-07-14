import 'dart:math';

class AppMessages {
  static final Random _random = Random();

  // 1. Nhắc uống nước
  static const List<String> waterReminders = [
    "Ét o ét! Cơ thể đang kêu gào đòi nước kìa. Tu ực ực ngay đi cậu ơi 🚰",
    "Gét gô! Uống miếng nước cho đời thêm mượt, da dẻ thêm mọng nào 💧",
    "Đừng để nhan sắc tàn phai chỉ vì thiếu nước. Bổ sung ngay 1 ly đi đồng âm 💦",
    "Flex nhẹ cơ thể khoẻ mạnh bằng một ly nước lọc nào! Mãi keo 🥤",
    "Chủ tịch ơi, mải mê kiếm tiền cũng đừng quên uống nước nha! 🧊"
  ];

  // 2. Cảnh báo quá calo
  static const List<String> overCalorieAlerts = [
    "Toang rùi bu em ạ! Calo nay vượt chỉ tiêu mất tiêu. Mai phải tém tém lại thui 🐷",
    "Bất ổn rùi nha! Hệ thống báo động đỏ, nay nạp hơi nhiều 'năng lượng' rồi đó 🛑",
    "Cơ bụng đang hướng nội mà calo cứ hướng ngoại thế này. Hãm phanh lại bạn ơi! 🍕",
    "Tới công chuyện luôn! Calo lố rồi, tối nay vác xác ra công viên chạy bù đi nha 🏃‍♂️",
    "Thôi xong, lỡ miệng cắn một miếng mà calo bay vút. Nay nhịn trà sữa nha 🥲"
  ];

  // 3. Nhắc check / log calo
  static const List<String> checkCalorieReminders = [
    "Ăn gì chưa nà? Quét cái hình xem nay nạp bao nhiêu calo rồi người đẹp ơi 📸",
    "Đừng để calo là 'vùng đất cấm'. Mở app quét liền tay cho eo thon dáng gọn nào 🥗",
    "Chưa log thức ăn là chưa xong nhiệm vụ đâu nha. Check nhẹ cái xem nay sống sao rồi 🧐",
    "Xin lỗi vì đã làm phiền, nhưng bạn đã nhập calo bữa nay chưa? Nhập đi cho app vui mừ 🥺",
    "Ăn ngon nhớ đừng nuốt vội, chụp cái ảnh cho app tính calo đã nào chủ tịch! 🍽️"
  ];

  // --- ĐỀ XUẤT THÊM (Bonus) ---

  // 4. Khen ngợi khi đạt mục tiêu (ăn đúng chuẩn không bị lố)
  static const List<String> goalAchievedMotivations = [
    "Xuất sắc 10 điểm không có nhưng! Hôm nay ăn uống heo-thì quá nè 💯",
    "Đỉnh nóc, kịch trần, bay phấp phới! Giữ vững phong độ này mấy chốc mà dáng chuẩn siêu mẫu ✨",
    "Kỷ luật là sức mạnh! Nay kiểm soát calo quá mượt, tự thưởng một tràng pháo tay 👏"
  ];

  // 5. Khuyên vận động (khi ngồi quá lâu hoặc sắp lố calo nhẹ)
  static const List<String> workoutMotivations = [
    "Ngồi lâu đau lưng mỏi gối tê tay. Đứng lên vươn vai, squat 10 cái cho giãn gân cốt nào! 🏋️‍♀️",
    "Lỡ mồm một xíu không sao, đứng lên plank 1 phút rồi mình bỏ qua cho nhau nha 🧘‍♂️"
  ];

  // 6. Khen ngợi khi đạt mốc chuỗi Check-in (Streak)
  static const List<String> streak3Days = [
    "3 ngày liền check-in rồi á! Ủa giỏi dữ vậy? 🌱",
    "Tuyệt vời! 3 ngày liên tiếp chăm lo sức khoẻ. Cố lên nhé! 🌟"
  ];
  static const List<String> streak7Days = [
    "1 tuần kỷ luật! Bạn đang trên đường thành gymer rồi đó 🔥",
    "7 ngày liên tiếp! Thành thói quen rồi đấy, duy trì nhé! 🏆"
  ];
  static const List<String> streak14Days = [
    "2 tuần không bỏ cuộc! Xịn đéttt 💎",
    "14 ngày liên tục! Bạn là nguồn cảm hứng cho mọi người đó! 💪"
  ];
  static const List<String> streak30Days = [
    "1 tháng kiên trì! Bạn là huyền thoại thực sự 👑",
    "30 ngày không ngừng nghỉ! Đỉnh nóc, kịch trần luôn! 🎆"
  ];

  // --- HÀM LẤY THÔNG BÁO NGẪU NHIÊN ---
  // Sử dụng random để mỗi lần thông báo là một câu khác nhau, giúp user không bị nhàm chán
  static String getRandomWaterReminder() => waterReminders[_random.nextInt(waterReminders.length)];
  static String getRandomOverCalorieAlert() => overCalorieAlerts[_random.nextInt(overCalorieAlerts.length)];
  static String getRandomCheckCalorieReminder() => checkCalorieReminders[_random.nextInt(checkCalorieReminders.length)];
  static String getRandomGoalAchieved() => goalAchievedMotivations[_random.nextInt(goalAchievedMotivations.length)];
  static String getRandomWorkoutMotivation() => workoutMotivations[_random.nextInt(workoutMotivations.length)];

  // 7. Nhắc bữa ăn
  static const Map<String, List<String>> mealReminders = {
    'breakfast': [
      "Sáng nay ăn gì ngon ngon chưa? Đừng bỏ bữa sáng nha, có sức mới khoẻ được! 🌅",
      "Bụng réo chưa? Dô quét cái bữa sáng coi nào! 🥐",
      "Bắt đầu ngày mới bằng bữa sáng đủ chất nha cậu ơi! ☀️",
    ],
    'lunch': [
      "Trưa rồi! Nghỉ tay ăn trưa thôi, nhớ chụp lại cho app tính calo nha! 🍱",
      "12 giờ rồi, bỏ điện thoại xuống mà đi ăn trưa đi cậu! 🍜",
      "Bữa trưa quan trọng lắm, ăn uống đầy đủ để chiều còn làm việc! 💪",
    ],
    'afternoon': [
      "Xế chiều rồi, đói bụng chưa? Ăn nhẹ trái cây hay sữa chua thôi nha! 🥗",
      "Chiều rồi đừng lỡ mồm vô mấy éo trà sữa nhiều đường đó! 🧋",
      "Giờ xế ăn nhẹ thôi nha, tối còn ăn nữa kìa! 🥜",
    ],
    'dinner': [
      "Tối rồi ăn nhẹ thôi, sắp ngủ rồi đừng nạp nhiều quá! 🌙",
      "Bữa tối nhẹ nhàng ít dầu mỡ để sáng mai da dẻ đẹp nha cậu! 😴",
      "Ăn tối xong nhớ đi bộ vài vòng cho tiêu bớt calo nha! 🚶",
    ],
  };

  static String getRandomMealReminder(String mealType) {
    final list = mealReminders[mealType];
    if (list == null || list.isEmpty) return "Đến giờ ăn rồi bạn ơi! 🍽️";
    return list[_random.nextInt(list.length)];
  }

  static String getRandomStreakMessage(int days) {
    if (days >= 30) return streak30Days[_random.nextInt(streak30Days.length)];
    if (days >= 14) return streak14Days[_random.nextInt(streak14Days.length)];
    if (days >= 7) return streak7Days[_random.nextInt(streak7Days.length)];
    if (days >= 3) return streak3Days[_random.nextInt(streak3Days.length)];
    return "Tuyệt vời, bạn đã check-in ngày hôm nay!";
  }
}
