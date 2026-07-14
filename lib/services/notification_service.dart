import 'dart:async';
import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_messages.dart';
import 'gemini_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  Timer? _timer;
  Set<String> _firedTodayMeals = {};

  static const AndroidNotificationDetails _waterDetails = AndroidNotificationDetails(
    'water_channel', 'Nhắc uống nước',
    channelDescription: 'Kênh nhắc uống nước định kỳ',
    importance: Importance.high, priority: Priority.high,
  );
  static const AndroidNotificationDetails _calorieDetails = AndroidNotificationDetails(
    'calorie_alert_channel', 'Cảnh báo Calo',
    channelDescription: 'Kênh cảnh báo vượt mức calo',
    importance: Importance.max, priority: Priority.high,
  );
  static const AndroidNotificationDetails _generalDetails = AndroidNotificationDetails(
    'general_channel', 'Thông báo chung',
    importance: Importance.high, priority: Priority.high,
  );
  static const AndroidNotificationDetails _testDetails = AndroidNotificationDetails(
    'test_channel', 'Kiểm tra thông báo',
    importance: Importance.max, priority: Priority.high, showWhen: true,
  );

  // --- KÊNH BỮA ĂN ---
  static const AndroidNotificationDetails _breakfastDetails = AndroidNotificationDetails(
    'meal_breakfast_channel', 'Bữa sáng',
    channelDescription: 'Nhắc nhở bữa sáng',
    importance: Importance.high, priority: Priority.high,
  );
  static const AndroidNotificationDetails _lunchDetails = AndroidNotificationDetails(
    'meal_lunch_channel', 'Bữa trưa',
    channelDescription: 'Nhắc nhở bữa trưa',
    importance: Importance.high, priority: Priority.high,
  );
  static const AndroidNotificationDetails _afternoonDetails = AndroidNotificationDetails(
    'meal_afternoon_channel', 'Bữa chiều',
    channelDescription: 'Nhắc nhở bữa xế chiều',
    importance: Importance.high, priority: Priority.high,
  );
  static const AndroidNotificationDetails _dinnerDetails = AndroidNotificationDetails(
    'meal_dinner_channel', 'Bữa tối',
    channelDescription: 'Nhắc nhở bữa tối',
    importance: Importance.high, priority: Priority.high,
  );

  // --- ĐỊNH NGHĨA MÓN ĂN ---
  static const Map<String, MealReminderConfig> mealConfigs = {
    'breakfast': MealReminderConfig(
      id: 10, title: 'Bữa sáng 🌅', channel: _breakfastDetails,
      defaultHour: 7, defaultMinute: 0,
    ),
    'lunch': MealReminderConfig(
      id: 11, title: 'Bữa trưa 🍱', channel: _lunchDetails,
      defaultHour: 12, defaultMinute: 0,
    ),
    'afternoon': MealReminderConfig(
      id: 12, title: 'Bữa xế 🥗', channel: _afternoonDetails,
      defaultHour: 15, defaultMinute: 30,
    ),
    'dinner': MealReminderConfig(
      id: 13, title: 'Bữa tối 🌙', channel: _dinnerDetails,
      defaultHour: 19, defaultMinute: 0,
    ),
  };

  static const List<String> mealKeys = ['breakfast', 'lunch', 'afternoon', 'dinner'];

  Future<void> init() async {
    tz.initializeTimeZones();

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      print("Bỏ qua khởi tạo Notification trên Desktop để tránh lỗi crash.");
      return;
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    // Tạo tường minh các kênh thông báo (Android 8+)
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'water_channel', 'Nhắc uống nước',
          description: 'Kênh nhắc uống nước định kỳ',
          importance: Importance.high,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'calorie_alert_channel', 'Cảnh báo Calo',
          description: 'Kênh cảnh báo vượt mức calo',
          importance: Importance.max,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'general_channel', 'Thông báo chung',
          description: 'Kênh thông báo chung',
          importance: Importance.high,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'test_channel', 'Kiểm tra thông báo',
          description: 'Kênh kiểm tra thông báo',
          importance: Importance.max,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'meal_breakfast_channel', 'Bữa sáng',
          description: 'Nhắc nhở bữa sáng',
          importance: Importance.high,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'meal_lunch_channel', 'Bữa trưa',
          description: 'Nhắc nhở bữa trưa',
          importance: Importance.high,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'meal_afternoon_channel', 'Bữa chiều',
          description: 'Nhắc nhở bữa xế chiều',
          importance: Importance.high,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'meal_dinner_channel', 'Bữa tối',
          description: 'Nhắc nhở bữa tối',
          importance: Importance.high,
        ),
      );
    }
  }

  Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await Permission.location.request();

    // Xin quyền SCHEDULE_EXACT_ALARM (Android 12+)
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestExactAlarmsPermission();
  }

  // ========== UỐNG NƯỚC ==========

  Future<void> scheduleWaterReminder() async {
    try {
      await _plugin.periodicallyShow(
        id: 0,
        title: 'Đã đến lúc nạp nước! 🚰',
        body: AppMessages.getRandomWaterReminder(),
        repeatInterval: RepeatInterval.hourly,
        notificationDetails: const NotificationDetails(android: _waterDetails),
        androidScheduleMode: AndroidScheduleMode.inexact,
      );
    } catch (e) {
      print('scheduleWaterReminder error: $e');
    }
  }

  Future<void> scheduleWaterReminderWithInterval(int intervalMinutes) async {
    try {
      await cancelWaterReminder();
      if (intervalMinutes <= 0) return;

      if (intervalMinutes == 60) {
        await _plugin.periodicallyShow(
          id: 0,
          title: 'Đã đến lúc nạp nước! 🚰',
          body: AppMessages.getRandomWaterReminder(),
          repeatInterval: RepeatInterval.hourly,
          notificationDetails: const NotificationDetails(android: _waterDetails),
          androidScheduleMode: AndroidScheduleMode.inexact,
        );
        return;
      }

      // Dùng nhiều zonedSchedule cho interval không chuẩn
      final now = tz.TZDateTime.now(tz.local);
      final count = 24 * 60 ~/ intervalMinutes;
      for (int i = 0; i < count; i++) {
        final totalMinutes = i * intervalMinutes;
        final hour = totalMinutes ~/ 60;
        final minute = totalMinutes % 60;
        if (hour >= 24) break;

        tz.TZDateTime scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
        if (scheduled.isBefore(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }

        await _plugin.zonedSchedule(
          id: i + 20,
          title: 'Đã đến lúc nạp nước! 🚰',
          body: AppMessages.getRandomWaterReminder(),
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(android: _waterDetails),
          androidScheduleMode: AndroidScheduleMode.inexact,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } catch (e) {
      print('scheduleWaterReminderWithInterval error: $e');
    }
  }

  Future<void> cancelWaterReminder() async {
    await _plugin.cancel(id: 0);
    for (int i = 20; i < 44; i++) {
      await _plugin.cancel(id: i);
    }
  }

  // ========== NHẮC BỮA ĂN ==========

  /// Lên lịch 7 ngày cho bữa ăn (tránh dùng matchDateTimeComponents vì không ổn định)
  Future<void> scheduleMealReminder(String mealKey, int hour, int minute, String body) async {
    try {
      final config = mealConfigs[mealKey];
      if (config == null) return;

      // Xoá lịch cũ
      for (int i = 0; i < 14; i++) {
        await _plugin.cancel(id: config.id + i * 100);
      }

      // Lên lịch cho 7 ngày tới
      final now = tz.TZDateTime.now(tz.local);
      for (int day = 0; day < 7; day++) {
        tz.TZDateTime scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day + day, hour, minute);
        if (scheduled.isBefore(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
          continue; // Nếu vẫn trong quá khứ thì skip
        }
        if (scheduled.isBefore(now)) continue;

        await _plugin.zonedSchedule(
          id: config.id + day * 100,
          title: config.title,
          body: body,
          scheduledDate: scheduled,
          notificationDetails: NotificationDetails(android: config.channel),
          androidScheduleMode: AndroidScheduleMode.inexact,
        );
      }
    } catch (e) {
      print('scheduleMealReminder error: $e');
    }
  }

  Future<void> cancelMealReminder(String mealKey) async {
    final config = mealConfigs[mealKey];
    if (config != null) {
      for (int i = 0; i < 14; i++) {
        await _plugin.cancel(id: config.id + i * 100);
      }
    }
  }

  Future<void> cancelAllMealReminders() async {
    for (final key in mealKeys) {
      await cancelMealReminder(key);
    }
  }

  /// Tải cài đặt từ SharedPreferences và áp dụng lịch nhắc
  Future<void> loadAndApplyReminderSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Lần đầu: bật mặc định tất cả nhắc bữa ăn
      final initialized = prefs.getBool('reminder_settings_initialized') ?? false;
      if (!initialized) {
        await prefs.setBool('reminder_settings_initialized', true);
        for (final key in mealKeys) {
          await prefs.setBool('reminder_${key}_enabled', true);
        }
      }

      // Load meal reminders
      for (final key in mealKeys) {
        final enabled = prefs.getBool('reminder_${key}_enabled') ?? true;
        if (enabled) {
          final config = mealConfigs[key]!;
          final hour = prefs.getInt('reminder_${key}_hour') ?? config.defaultHour;
          final minute = prefs.getInt('reminder_${key}_minute') ?? config.defaultMinute;
          final body = prefs.getString('reminder_${key}_body') ?? AppMessages.getRandomMealReminder(key);
          await scheduleMealReminder(key, hour, minute, body);
        } else {
          await cancelMealReminder(key);
        }
      }

      // Load water reminder
      final waterEnabled = prefs.getBool('reminder_water_enabled') ?? true;
      if (waterEnabled) {
        final interval = prefs.getInt('reminder_water_interval') ?? 60;
        await scheduleWaterReminderWithInterval(interval);
      } else {
        await cancelWaterReminder();
      }

      // Timer dự phòng (kiểm tra mỗi 30s)
      startTimerCheck();
    } catch (e) {
      print('loadAndApplyReminderSettings error: $e');
    }
  }

  /// Lưu cài đặt và lên lịch lại
  Future<void> saveReminderSettings({
    required Map<String, bool> mealEnabled,
    required Map<String, int> mealHours,
    required Map<String, int> mealMinutes,
    required bool waterEnabled,
    required int waterIntervalMinutes,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final gemini = GeminiService();

      // Cancel old reminders first
      for (final key in mealKeys) {
        await cancelMealReminder(key);
        await prefs.setBool('reminder_${key}_enabled', mealEnabled[key] ?? false);
      }

      // Schedule new reminders instantly using cached or static content
      for (final key in mealKeys) {
        if (mealEnabled[key] == true) {
          final hour = mealHours[key] ?? mealConfigs[key]!.defaultHour;
          final minute = mealMinutes[key] ?? mealConfigs[key]!.defaultMinute;
          await prefs.setInt('reminder_${key}_hour', hour);
          await prefs.setInt('reminder_${key}_minute', minute);

          // Use existing or static message to save immediately
          String body = prefs.getString('reminder_${key}_body') ?? AppMessages.getRandomMealReminder(key);
          await scheduleMealReminder(key, hour, minute, body);
        }
      }

      // Fetch Gemini messages in the background to not freeze the UI
      Future.microtask(() async {
        for (final key in mealKeys) {
          if (mealEnabled[key] == true) {
            try {
              String body = await gemini.getMealReminder(key);
              if (body.isNotEmpty) {
                await prefs.setString('reminder_${key}_body', body);
                final hour = prefs.getInt('reminder_${key}_hour') ?? mealConfigs[key]!.defaultHour;
                final minute = prefs.getInt('reminder_${key}_minute') ?? mealConfigs[key]!.defaultMinute;
                await scheduleMealReminder(key, hour, minute, body);
              }
            } catch (e) {
              print('Background Gemini fetch error: $e');
            }
          }
        }
      });

      // Water reminder
      await prefs.setBool('reminder_water_enabled', waterEnabled);
      await prefs.setInt('reminder_water_interval', waterIntervalMinutes);
      if (waterEnabled) {
        await scheduleWaterReminderWithInterval(waterIntervalMinutes);
      } else {
        await cancelWaterReminder();
      }

      // Reset timer dự phòng
      _firedTodayMeals.clear();
      startTimerCheck();
    } catch (e) {
      print('saveReminderSettings error: $e');
    }
  }

  /// Kiểm tra có bất kỳ nhắc nhở nào đang bật không
  Future<bool> hasActiveReminders() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in mealKeys) {
      if (prefs.getBool('reminder_${key}_enabled') == true) return true;
    }
    if (prefs.getBool('reminder_water_enabled') != false) return true;
    return false;
  }

  // ========== DỰ PHÒNG: Timer kiểm tra mỗi 30s ==========

  /// Bắt đầu timer dự phòng: mỗi 30s kiểm tra đến giờ báo chưa
  void startTimerCheck() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await _checkAndFireReminders();
    });
  }

  void stopTimerCheck() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _checkAndFireReminders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final todayKey = '${now.year}-${now.month}-${now.day}';

      for (final key in mealKeys) {
        final enabled = prefs.getBool('reminder_${key}_enabled') == true;
        if (!enabled) continue;

        final hour = prefs.getInt('reminder_${key}_hour') ?? mealConfigs[key]!.defaultHour;
        final minute = prefs.getInt('reminder_${key}_minute') ?? mealConfigs[key]!.defaultMinute;

        if (now.hour == hour && now.minute == minute) {
          final firedKey = '${todayKey}_$key';
          if (!_firedTodayMeals.contains(firedKey)) {
            _firedTodayMeals.add(firedKey);
            final body = prefs.getString('reminder_${key}_body') ?? AppMessages.getRandomMealReminder(key);
            final config = mealConfigs[key]!;
            await _plugin.show(
              id: config.id + 200,
              title: config.title,
              body: body,
              notificationDetails: NotificationDetails(android: config.channel),
            );
          }
        }
      }

      // Cleanup fired set mỗi ngày mới
      if (_firedTodayMeals.isNotEmpty) {
        final firstKey = _firedTodayMeals.first;
        final storedDate = firstKey.split('_')[0];
        if (storedDate != todayKey) {
          _firedTodayMeals.clear();
        }
      }
    } catch (e) {
      print('_checkAndFireReminders error: $e');
    }
  }

  // ========== KIỂM TRA / GỠ LỖI ==========

  /// Gửi thông báo thử ngay lập tức cho bữa ăn
  Future<void> showTestMealReminder(String mealKey) async {
    final config = mealConfigs[mealKey];
    if (config == null) return;
    await _plugin.show(
      id: config.id + 100,
      title: '🧪 Kiểm tra: ${config.title}',
      body: AppMessages.getRandomMealReminder(mealKey),
      notificationDetails: NotificationDetails(android: config.channel),
    );
  }

  /// Gửi thông báo thử uống nước ngay lập tức
  Future<void> showTestWaterReminder() async {
    await _plugin.show(
      id: 101,
      title: '🧪 Kiểm tra: Nhắc uống nước',
      body: AppMessages.getRandomWaterReminder(),
      notificationDetails: const NotificationDetails(android: _waterDetails),
    );
  }

  /// Kiểm tra lịch: hẹn thông báo sau [minutes] phút
  Future<void> scheduleDebugTest({int minutes = 2}) async {
    final now = tz.TZDateTime.now(tz.local);
    final scheduled = now.add(Duration(minutes: minutes));
    await _plugin.zonedSchedule(
      id: 199,
      title: '🧪 Kiểm tra lịch hẹn',
      body: 'Thông báo này được hẹn ${minutes} phút sau (${scheduled.hour}:${scheduled.minute.toString().padLeft(2, '0')})',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(android: _generalDetails),
      androidScheduleMode: AndroidScheduleMode.inexact,
    );
  }

  /// Lên lịch dạng lặp: hẹn lần đầu sau [delayMinutes] phút, sau đó lặp daily
  Future<void> scheduleDailyTest({int delayMinutes = 1}) async {
    final now = tz.TZDateTime.now(tz.local);
    final scheduled = now.add(Duration(minutes: delayMinutes));
    await _plugin.zonedSchedule(
      id: 198,
      title: '🧪 Lặp mỗi ngày',
      body: 'Test lịch lặp daily - hẹn lúc ${scheduled.hour}:${scheduled.minute.toString().padLeft(2, '0')}',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(android: _generalDetails),
      androidScheduleMode: AndroidScheduleMode.inexact,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Test dùng Future.delayed (không qua AlarmManager) — xem có hiện không
  Future<void> testFutureDelayed() async {
    await Future.delayed(const Duration(seconds: 5));
    await _plugin.show(
      id: 197,
      title: '🧪 Future.delayed 5s',
      body: 'Thông báo này dùng Future.delayed, KHÔNG qua AlarmManager',
      notificationDetails: const NotificationDetails(android: _generalDetails),
    );
  }

  // ========== THÔNG BÁO TỨC THỜI ==========

  Future<void> showOverCalorieAlert() async {
    await _plugin.show(
      id: 1,
      title: 'Báo động đỏ! 🚨',
      body: AppMessages.getRandomOverCalorieAlert(),
      notificationDetails: const NotificationDetails(android: _calorieDetails),
    );
  }

  Future<void> showWeatherTip() async {
    final status = await Permission.location.status;
    if (!status.isGranted) {
      await Permission.location.request();
    }
    final msg = await GeminiService().getTrendyNotification('weather_tip');
    await _showGeneric(id: 3, title: 'Mẹo nhỏ cho hôm nay ☀️', body: msg);
  }

  Future<void> showMorningGreet() async {
    final msg = await GeminiService().getTrendyNotification('morning_greet');
    await _showGeneric(id: 4, title: 'Chào ngày mới! 🌅', body: msg);
  }

  Future<void> showTrollReminder() async {
    final msg = await GeminiService().getTrendyNotification('troll_reminder');
    await _showGeneric(id: 5, title: 'Ủa alo? 👻', body: msg);
  }

  Future<void> showAchievement() async {
    final msg = await GeminiService().getTrendyNotification('achievement');
    await _showGeneric(id: 6, title: 'Xịn đéttt! 🏆', body: msg);
  }

  Future<void> showStreakNotification(int days) async {
    final msg = await GeminiService().getTrendyNotification(
      'achievement',
      customContext: "chúc mừng người dùng vừa đạt chuỗi $days ngày check-in liên tiếp vô cùng kỷ luật",
    );
    await _plugin.show(
      id: 6,
      title: 'Chuỗi $days ngày check-in! 🎉',
      body: msg,
      notificationDetails: const NotificationDetails(android: _generalDetails),
    );
  }

  Future<void> showChallengeComplete(String challengeName) async {
    final msg = await GeminiService().getTrendyNotification(
      'achievement',
      customContext: "chúc mừng người dùng vừa hoàn thành thử thách: $challengeName",
    );
    await _plugin.show(
      id: 7,
      title: 'Tuyệt vời! 🏆',
      body: msg,
      notificationDetails: const NotificationDetails(android: _generalDetails),
    );
  }

  Future<void> showTestNotification() async {
    await _plugin.show(
      id: 99,
      title: 'Test thông báo đây! 🔔',
      body: 'Nếu bạn thấy dòng này thì hệ thống thông báo đã sẵn sàng!',
      notificationDetails: const NotificationDetails(android: _testDetails),
    );
  }

  Future<void> cancelAllNotifications() async {
    await _plugin.cancelAll();
  }

  Future<void> _showGeneric({required int id, required String title, required String body}) async {
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: _generalDetails),
    );
  }
}

class MealReminderConfig {
  final int id;
  final String title;
  final AndroidNotificationDetails channel;
  final int defaultHour;
  final int defaultMinute;

  const MealReminderConfig({
    required this.id,
    required this.title,
    required this.channel,
    required this.defaultHour,
    required this.defaultMinute,
  });
}
