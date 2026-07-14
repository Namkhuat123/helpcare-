import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/challenge_service.dart';

class ChallengeBottomSheet extends StatefulWidget {
  const ChallengeBottomSheet({super.key});

  @override
  State<ChallengeBottomSheet> createState() => _ChallengeBottomSheetState();
}

class _ChallengeBottomSheetState extends State<ChallengeBottomSheet> {
  final ChallengeService _challengeService = ChallengeService();
  int _streak = 0;
  List<String> _badges = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    // Đảm bảo cập nhật check-in ngày hôm nay
    await _challengeService.checkIn();
    
    int streak = await _challengeService.getCurrentStreak();
    List<String> badges = await _challengeService.getEarnedBadges();
    
    if (mounted) {
      setState(() {
        _streak = streak;
        _badges = badges;
        _isLoading = false;
      });
    }
  }

  Future<void> _simulateStreak(int days) async {
    setState(() {
      _isLoading = true;
    });
    await _challengeService.testSimulateStreak(days);
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚡ Đã giả lập thành công chuỗi $days ngày check-in!'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primaryGreen,
        ),
      );
    }
  }

  Future<void> _resetData() async {
    setState(() => _isLoading = true);
    await _challengeService.testResetBadges();
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🔄 Đã khởi động lại toàn bộ dữ liệu streak và huy hiệu.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _simulateFoodChallenge(int logsCount, double calories, int target) async {
    setState(() => _isLoading = true);
    await _challengeService.checkFoodLogChallenges(logsCount, calories, target);
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🍽️ Giả lập $logsCount bữa / ${calories.toInt()} kcal hoàn tất!'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primaryGreen,
        ),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(32),
          topRight: Radius.circular(32),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 20,
            spreadRadius: 5,
            offset: Offset(0, -5),
          )
        ]
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thanh kéo drag handle
              Center(
                child: Container(
                  width: 50,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreen.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pets,
                      color: AppColors.primaryGreen,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Thử thách & Huy hiệu",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          "Duy trì kỷ luật để mở khóa toàn bộ!",
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, size: 18),
                    ),
                  )
                ],
              ),
              const SizedBox(height: 24),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: CircularProgressIndicator(
                      color: AppColors.primaryGreen,
                    ),
                  ),
                )
              else ...[
                // Thẻ chuỗi ngày Check-in
                _buildStreakCard(),
                const SizedBox(height: 24),

                // Danh sách huy hiệu
                const Text(
                  "Bộ sưu tập huy hiệu",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildBadgesGrid(),
                const SizedBox(height: 32),

                // Khu vực Test dành cho dev/người chấm điểm
                _buildTestControlsSection(),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStreakCard() {
    String motivationMsg = "Bắt đầu hành trình chăm sóc sức khỏe của bạn ngay hôm nay!";
    if (_streak > 0) {
      if (_streak < 3) {
        motivationMsg = "Tuyệt vời! Hãy giữ vững phong độ thêm ${3 - _streak} ngày nữa để nhận huy hiệu đầu tiên nhé! 🌱";
      } else if (_streak < 7) {
        motivationMsg = "Bạn đã có cột mốc đầu tiên! Đích đến tiếp theo là 7 ngày bền bỉ! 🔥";
      } else if (_streak < 14) {
        motivationMsg = "Hơn 1 tuần rồi á! Kỷ luật thép đang dần hình thành trong bạn rồi đó! 💎";
      } else if (_streak < 30) {
        motivationMsg = "Tuyệt cú mèo! Tiến thẳng tới mốc 30 ngày để trở thành Huyền thoại sức khỏe! 👑";
      } else {
        motivationMsg = "Thật kinh ngạc! Bạn là tấm gương kỷ luật sáng ngời của vũ trụ! 👑✨";
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.amber.shade600,
            Colors.orange.shade700,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          )
        ],
      ),
      child: Row(
        children: [
          // Ngọn lửa hoạt họa hoặc hình tròn nổi bật
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Text(
              "🔥",
              style: TextStyle(fontSize: 28),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "CHUỖI CHECK-IN",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "$_streak ngày liên tiếp",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  motivationMsg,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgesGrid() {
    // === HUY HIỆU THEO CHỦ ĐỀ ===
    final List<Map<String, String>> streakBadges = [
      {'id': 'streak_3',  'emoji': '🌱', 'title': 'Mầm non',     'desc': 'Check-in 3 ngày'},
      {'id': 'streak_7',  'emoji': '🔥', 'title': 'Chiến binh',  'desc': 'Check-in 7 ngày'},
      {'id': 'streak_14', 'emoji': '💎', 'title': 'Kim cương',   'desc': 'Check-in 14 ngày'},
      {'id': 'streak_30', 'emoji': '👑', 'title': 'Huyền thoại', 'desc': 'Check-in 30 ngày'},
    ];

    final List<Map<String, String>> dailyFoodBadges = [
      {'id': 'first_meal_ever',        'emoji': '🍽️', 'title': 'Khai vị',        'desc': 'Log bữa ăn đầu tiên'},
      {'id': 'daily_3meals',           'emoji': '🥗',  'title': 'Đủ 3 bữa',      'desc': 'Ghi nhận 3 bữa/ngày'},
      {'id': 'daily_calorie_balance',  'emoji': '⚖️',  'title': 'Cân bằng',      'desc': 'Ăn đủ 90-110% calo mục tiêu'},
    ];

    final List<Map<String, String>> weeklyBadges = [
      {'id': 'weekly_log_5days',              'emoji': '📝', 'title': 'Chăm chỉ',       'desc': 'Log 5 ngày/tuần'},
      {'id': 'weekly_log_7days',              'emoji': '🌟', 'title': 'Trọn vẹn',        'desc': 'Log đủ 7 ngày/tuần'},
      {'id': 'weekly_calorie_balance_3days',  'emoji': '📊', 'title': 'Kỷ luật sắt',    'desc': 'Cân bằng calo 3 ngày liên tiếp'},
    ];

    final List<Map<String, String>> activityBadges = [
      {'id': 'daily_water_8',    'emoji': '💧', 'title': 'Thủy thần', 'desc': 'Uống 8 ly nước'},
      {'id': 'daily_steps_10k', 'emoji': '🏃', 'title': 'Chân chạy', 'desc': 'Đi 10.000 bước'},
      {'id': 'daily_burn_300',   'emoji': '🏋️', 'title': 'Đốt mỡ',   'desc': 'Tiêu hao 300 kcal'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBadgeSection('🔥 Chuỗi ngày check-in', streakBadges),
        const SizedBox(height: 20),
        _buildBadgeSection('🍽️ Nhật ký ăn uống (Hàng ngày)', dailyFoodBadges),
        const SizedBox(height: 20),
        _buildBadgeSection('📅 Duy trì (Hàng tuần)', weeklyBadges),
        const SizedBox(height: 20),
        _buildBadgeSection('💪 Vận động & Sức khỏe', activityBadges),
      ],
    );
  }

  Widget _buildBadgeSection(String title, List<Map<String, String>> badgeDefs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.82,
          ),
          itemCount: badgeDefs.length,
          itemBuilder: (context, index) {
            final badge = badgeDefs[index];
            final bool isEarned = _badges.contains(badge['id']);
            return _buildBadgeItemWidget(
              emoji: badge['emoji']!,
              title: badge['title']!,
              desc: badge['desc']!,
              isEarned: isEarned,
            );
          },
        ),
      ],
    );
  }


  Widget _buildBadgeItemWidget({
    required String emoji,
    required String title,
    required String desc,
    required bool isEarned,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isEarned ? Colors.white : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isEarned ? Colors.amber.shade300 : Colors.grey.shade200,
          width: isEarned ? 2 : 1,
        ),
        boxShadow: isEarned
            ? [
                BoxShadow(
                  color: Colors.amber.shade100.withOpacity(0.5),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ]
            : [],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Opacity(
              opacity: isEarned ? 1.0 : 0.4,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Emoji hình tròn
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isEarned ? Colors.amber.shade50 : Colors.grey.shade200,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      emoji,
                      style: const TextStyle(fontSize: 26),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isEarned ? AppColors.textPrimary : Colors.grey.shade700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                      fontSize: 9,
                      color: isEarned ? AppColors.textSecondary : Colors.grey.shade500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          if (!isEarned)
            Positioned(
              top: 8,
              right: 8,
              child: Icon(
                Icons.lock_outline,
                size: 14,
                color: Colors.grey.shade400,
              ),
            )
          else
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 10,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTestControlsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.science_outlined, color: Colors.blueAccent, size: 18),
              SizedBox(width: 8),
              Text(
                "🧪 PHÒNG THÍ NGHIỆM GIẢ LẬP (TEST)",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.blueAccent,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // --- STREAK ---
          const Text("Chuỗi check-in:", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black54)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTestButton("🌱 3 Ngày",  () => _simulateStreak(3)),
              _buildTestButton("🔥 7 Ngày",  () => _simulateStreak(7)),
              _buildTestButton("💎 14 Ngày", () => _simulateStreak(14)),
              _buildTestButton("👑 30 Ngày", () => _simulateStreak(30)),
            ],
          ),
          const SizedBox(height: 12),

          // --- NHẬT KÝ ĂN ---
          const Text("Thử thách nhật ký ăn:", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black54)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTestButton("🍽️ Bữa đầu tiên", () => _simulateFoodChallenge(1, 800, 1463)),
              _buildTestButton("🥗 Đủ 3 bữa",     () => _simulateFoodChallenge(3, 1200, 1463)),
              _buildTestButton("⚖️ Cân bằng calo", () => _simulateFoodChallenge(2, 1380, 1463)),
            ],
          ),
          const SizedBox(height: 12),

          // --- RESET ---
          ElevatedButton.icon(
            onPressed: _resetData,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade50,
              foregroundColor: Colors.redAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Colors.redAccent, width: 0.8),
              ),
            ),
            icon: const Icon(Icons.refresh, size: 14),
            label: const Text("Khởi động lại tất cả", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }


  Widget _buildTestButton(String label, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.blueAccent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.blue.shade200, width: 0.8),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
