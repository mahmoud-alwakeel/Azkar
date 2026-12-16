import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'dhikr_reminders_data.dart';

class ScheduledDhikrSlot {
  final DateTime dateTime;
  final String message;
  final int dhikrIndex;

  const ScheduledDhikrSlot({
    required this.dateTime,
    required this.message,
    required this.dhikrIndex,
  });
}

class NotificationService {
  static const String _channelId = 'dhikr_reminders_channel';
  static const String _channelName = 'Dhikr Reminders';
  static const String _channelDescription =
      'Periodic offline dhikr reminder notifications';
  static const int _baseNotificationId = 100;
  static const int _testNotificationId = 999;

  /// iOS caps pending local notifications at 64; 60 leaves room for test alerts.
  static const int maxScheduledSlots = 60;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _testIndex = 0;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  Future<void> init() async {
    if (_initialized || !_isSupportedPlatform) return;

    tz_data.initializeTimeZones();
    _configureLocalTimeZone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  void _configureLocalTimeZone() {
    final localOffsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.currentTimeZone.offset == localOffsetMs) {
        tz.setLocalLocation(location);
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
  }

  Future<bool> requestPermissions() async {
    if (!_isSupportedPlatform) return false;
    await init();

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidPlugin?.requestNotificationsPermission();
      return granted ?? true;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.macOS) {
      final macPlugin = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      final granted = await macPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return true;
  }

  /// Returns whether [hour] (0..23) falls inside the quiet window `[startHour, endHour)`.
  static bool isInQuietHours(int hour, int startHour, int endHour) {
    if (startHour == endHour) return false;
    if (startHour < endHour) {
      return hour >= startHour && hour < endHour;
    }
    // Overnight window, e.g. 22:00 -> 07:00
    return hour >= startHour || hour < endHour;
  }

  /// Computes the active hours (0..23) within a single day when notifications can fire.
  static List<int> computeActiveHours({
    required int intervalHours,
    required bool quietHoursEnabled,
    required int quietStartHour,
    required int quietEndHour,
  }) {
    if (intervalHours <= 0) return const [];

    if (intervalHours >= 24) {
      const defaultDailyHour = 9;
      if (!quietHoursEnabled ||
          !isInQuietHours(defaultDailyHour, quietStartHour, quietEndHour)) {
        return const [defaultDailyHour];
      }
      return [quietEndHour % 24];
    }

    final startHour = quietHoursEnabled ? (quietEndHour % 24) : 0;
    final hours = <int>[];
    for (int offset = 0; offset < 24; offset += intervalHours) {
      final hour = (startHour + offset) % 24;
      if (!quietHoursEnabled ||
          !isInQuietHours(hour, quietStartHour, quietEndHour)) {
        if (!hours.contains(hour)) {
          hours.add(hour);
        }
      }
    }
    hours.sort();
    return hours;
  }

  /// Generates up to [maxSlots] upcoming notification slots starting strictly after [from],
  /// rotating continuously through [messages] across hours and across days.
  static List<ScheduledDhikrSlot> generateUpcomingSlots({
    required DateTime from,
    required int intervalHours,
    required bool quietHoursEnabled,
    required int quietStartHour,
    required int quietEndHour,
    int startIndex = 0,
    int maxSlots = maxScheduledSlots,
    List<String> messages = kDhikrReminders,
  }) {
    if (messages.isEmpty || maxSlots <= 0) return const [];

    final activeHours = computeActiveHours(
      intervalHours: intervalHours,
      quietHoursEnabled: quietHoursEnabled,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
    if (activeHours.isEmpty) return const [];

    final slots = <ScheduledDhikrSlot>[];
    var dayCursor = DateTime(from.year, from.month, from.day);
    var dhikrCursor = startIndex % messages.length;

    while (slots.length < maxSlots) {
      for (final hour in activeHours) {
        if (slots.length >= maxSlots) break;
        final candidate = DateTime(
          dayCursor.year,
          dayCursor.month,
          dayCursor.day,
          hour,
        );
        if (candidate.isAfter(from)) {
          slots.add(
            ScheduledDhikrSlot(
              dateTime: candidate,
              message: messages[dhikrCursor],
              dhikrIndex: dhikrCursor,
            ),
          );
          dhikrCursor = (dhikrCursor + 1) % messages.length;
        }
      }
      dayCursor = dayCursor.add(const Duration(days: 1));
    }

    return slots;
  }

  NotificationDetails _buildNotificationDetails(String body) {
    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(body),
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  /// Schedules up to [maxScheduledSlots] upcoming offline notifications rotating
  /// continuously through the dhikr list across hours and days.
  /// Returns the scheduled slots so callers can track rotation progress.
  Future<List<ScheduledDhikrSlot>> scheduleDhikrReminders({
    required int intervalHours,
    required bool quietHoursEnabled,
    required int quietStartHour,
    required int quietEndHour,
    required String title,
    int startIndex = 0,
  }) async {
    if (!_isSupportedPlatform) return const [];
    await init();
    await cancelAll();

    final now = tz.TZDateTime.now(tz.local);
    final slots = generateUpcomingSlots(
      from: DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute,
        now.second,
      ),
      intervalHours: intervalHours,
      quietHoursEnabled: quietHoursEnabled,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
      startIndex: startIndex,
    );

    for (int i = 0; i < slots.length; i++) {
      final slot = slots[i];
      final scheduledDate = tz.TZDateTime(
        tz.local,
        slot.dateTime.year,
        slot.dateTime.month,
        slot.dateTime.day,
        slot.dateTime.hour,
        slot.dateTime.minute,
      );
      await _plugin.zonedSchedule(
        _baseNotificationId + i,
        title,
        slot.message,
        scheduledDate,
        _buildNotificationDetails(slot.message),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }

    return slots;
  }

  Future<int> getPendingNotificationCount() async {
    if (!_isSupportedPlatform) return 0;
    await init();
    final pending = await _plugin.pendingNotificationRequests();
    return pending.length;
  }

  Future<void> showTestNotification({required String title}) async {
    if (!_isSupportedPlatform || kDhikrReminders.isEmpty) return;
    await init();

    final dhikr = kDhikrReminders[_testIndex % kDhikrReminders.length];
    _testIndex++;

    await _plugin.show(
      _testNotificationId,
      title,
      dhikr,
      _buildNotificationDetails(dhikr),
    );
  }

  Future<void> cancelAll() async {
    if (!_isSupportedPlatform) return;
    await init();
    await _plugin.cancelAll();
  }
}
