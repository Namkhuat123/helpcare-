import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/notification_service.dart';

class NotificationTestBottomSheet extends StatefulWidget {
  const NotificationTestBottomSheet({super.key});

  @override
  State<NotificationTestBottomSheet> createState() => _NotificationTestBottomSheetState();
}

class _NotificationTestBottomSheetState extends State<NotificationTestBottomSheet> {
  final NotificationService _notificationService = NotificationService();
  String? _loadingType;

  Future<void> _triggerNotification(String type, Future<void> Function() action) async {
    if (_loadingType != null) return; // Đang chạy cái khác
    
    setState(() {
      _loadingType = type;
    });

    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🔔 Đã kích hoạt thông báo: $type thành công!'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Lỗi kích hoạt thông báo: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingType = null;
        });
      }
    }
  }

  Future<void> _triggerAllSequentially() async {
    if (_loadingType != null) return;

    setState(() { _loadingType = 'all'; });

    try {
      final actions = [
        ('weather_tip', _notificationService.showWeatherTip()),
        ('morning_greet', _notificationService.showMorningGreet()),
        ('troll_reminder', _notificationService.showTrollReminder()),
        ('achievement', _notificationService.showAchievement()),
      ];

      for (final entry in actions) {
        if (!mounted) break;
        setState(() { _loadingType = entry.$1; });
        await entry.$2;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Đã phát: ${entry.$1}'),
              behavior: SnackBarBehavior.floating,
              backgroundColor: AppColors.primaryGreen,
              duration: const Duration(seconds: 1),
            ),
          );
        }
        await Future.delayed(const Duration(seconds: 1));
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('🎉 Đã phát xong tất cả thông báo!'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Lỗi: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() { _loadingType = null; });
      }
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
                      color: Colors.blue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.psychology_outlined,
                      color: Colors.blueAccent,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Góc Thử Nghiệm AI",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          "Bắn thông báo Gen Z \"bắt trend\" tự động từ Gemini",
                          style: TextStyle(
                            fontSize: 12,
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

              const Text(
                "Các thông báo dưới đây sử dụng mô hình AI Gemini Flash để tạo nội dung dính trend thời gian thực. Hãy bấm để kiểm tra trên điện thoại của bạn:",
                style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.4),
              ),
              const SizedBox(height: 20),

              // Nút phát lần lượt
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _loadingType != null ? null : () => _triggerAllSequentially(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _loadingType == 'all'
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    _loadingType == 'all' ? "Đang phát..." : "Phát lần lượt tất cả",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Danh sách thông báo AI
              _buildNotificationItem(
                title: "☀️ Lời khuyên thời tiết (AI)",
                subtitle: "Lời khuyên sức khỏe theo thời tiết nắng nóng/mưa lạnh thực tế.",
                emoji: "🌤️",
                type: "weather_tip",
                action: () => _notificationService.showWeatherTip(),
              ),
              _buildNotificationItem(
                title: "🌅 Chào buổi sáng dồi dào năng lượng (AI)",
                subtitle: "Lời chào ngày mới truyền động lực khỏe khoắn từ AI.",
                emoji: "🌅",
                type: "morning_greet",
                action: () => _notificationService.showMorningGreet(),
              ),
              _buildNotificationItem(
                title: "👻 Troll nhẹ nhàng (AI)",
                subtitle: "Trêu đùa hóm hỉnh khi người dùng lười hoặc quên ghi nhận đồ ăn.",
                emoji: "🤪",
                type: "troll_reminder",
                action: () => _notificationService.showTrollReminder(),
              ),
              _buildNotificationItem(
                title: "🏆 Chúc mừng thành tích (AI)",
                subtitle: "Lời khen Gen Z độc lạ khi bạn đạt mốc sức khỏe hoặc huy hiệu.",
                emoji: "🎉",
                type: "achievement",
                action: () => _notificationService.showAchievement(),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: AppColors.divider),
              ),

              const Text(
                "Thông báo hệ thống định kỳ (Tĩnh):",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              _buildNotificationItem(
                title: "🚰 Nhắc uống nước định kỳ",
                subtitle: "Thông báo nhắc uống nước vui vẻ từ danh sách mẫu.",
                emoji: "💧",
                type: "water",
                action: () => _notificationService.scheduleWaterReminder(),
              ),
              _buildNotificationItem(
                title: "🚨 Báo động vượt calo tối đa",
                subtitle: "Thông báo bắn ngay khi người dùng ăn vượt calo mục tiêu.",
                emoji: "🚨",
                type: "over_calorie",
                action: () => _notificationService.showOverCalorieAlert(),
              ),
              _buildNotificationItem(
                title: "🔔 Thông báo hệ thống cơ bản",
                subtitle: "Kiểm tra kết nối và cấu hình thông báo cục bộ.",
                emoji: "⚙️",
                type: "static_test",
                action: () => _notificationService.showTestNotification(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required String title,
    required String subtitle,
    required String emoji,
    required String type,
    required Future<void> Function() action,
  }) {
    final bool isLoading = _loadingType == type;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 3),
          )
        ]
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              shape: BoxShape.circle,
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: _loadingType != null ? null : () => _triggerNotification(type, action),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen.withOpacity(0.1),
              foregroundColor: AppColors.primaryGreen,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primaryGreen,
                    ),
                  )
                : const Text(
                    "Thử",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
          ),
        ],
      ),
    );
  }
}
