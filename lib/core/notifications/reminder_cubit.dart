import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dhikr_reminders_data.dart';
import 'notification_service.dart';

part 'reminder_state.dart';

class ReminderCubit extends Cubit<ReminderState> {
  static const String _keyEnabled = 'reminders_enabled';
  static const String _keyIntervalHours = 'reminders_interval_hours';
  static const String _keyQuietHoursEnabled = 'reminders_quiet_hours_enabled';
  static const String _keyQuietStartHour = 'reminders_quiet_start_hour';
  static const String _keyQuietEndHour = 'reminders_quiet_end_hour';
  static const String _keyStartIndex = 'reminders_start_index';
  static const String _keyScheduledEpochs = 'reminders_scheduled_epochs';

  static const int _refillThreshold = 30;
  static const List<int> supportedIntervals = [1, 2, 3, 6, 24];

  final NotificationService notificationService;

  ReminderCubit({required this.notificationService})
      : super(const ReminderState(isLoading: true)) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_keyEnabled) ?? false;
      final intervalHours = prefs.getInt(_keyIntervalHours) ?? 2;
      final quietHoursEnabled = prefs.getBool(_keyQuietHoursEnabled) ?? true;
      final quietStartHour = prefs.getInt(_keyQuietStartHour) ?? 22;
      final quietEndHour = prefs.getInt(_keyQuietEndHour) ?? 7;

      if (isClosed) return;
      emit(
        ReminderState(
          enabled: enabled,
          intervalHours: supportedIntervals.contains(intervalHours)
              ? intervalHours
              : 2,
          quietHoursEnabled: quietHoursEnabled,
          quietStartHour: quietStartHour.clamp(0, 23),
          quietEndHour: quietEndHour.clamp(0, 23),
          isLoading: false,
          permissionDenied: false,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(isLoading: false));
    }
  }

  /// Tops up the rolling 60-notification queue on app start/resume if fewer
  /// than [_refillThreshold] notifications remain, seamlessly continuing the
  /// dhikr rotation from where it left off.
  Future<void> refreshScheduleIfNeeded({
    required String notificationTitle,
  }) async {
    if (state.isLoading || !state.enabled) return;

    final pendingCount = await notificationService.getPendingNotificationCount();
    if (pendingCount >= _refillThreshold) return;

    await _applySchedule(state, notificationTitle: notificationTitle);
  }

  Future<void> toggleReminders(
    bool enabled, {
    required String notificationTitle,
  }) async {
    if (enabled) {
      final granted = await notificationService.requestPermissions();
      if (!granted) {
        if (isClosed) return;
        emit(state.copyWith(enabled: false, permissionDenied: true));
        return;
      }
    }

    final nextState = state.copyWith(
      enabled: enabled,
      permissionDenied: false,
    );
    await _saveSettings(nextState);

    if (enabled) {
      await _applySchedule(nextState, notificationTitle: notificationTitle);
    } else {
      await notificationService.cancelAll();
      await _clearScheduleTracking();
    }

    if (isClosed) return;
    emit(nextState);
  }

  Future<void> setInterval(
    int intervalHours, {
    required String notificationTitle,
  }) async {
    if (!supportedIntervals.contains(intervalHours)) return;
    final nextState = state.copyWith(
      intervalHours: intervalHours,
      permissionDenied: false,
    );
    await _saveSettings(nextState);

    if (nextState.enabled) {
      await _applySchedule(nextState, notificationTitle: notificationTitle);
    }

    if (isClosed) return;
    emit(nextState);
  }

  Future<void> toggleQuietHours(
    bool quietHoursEnabled, {
    required String notificationTitle,
  }) async {
    final nextState = state.copyWith(
      quietHoursEnabled: quietHoursEnabled,
      permissionDenied: false,
    );
    await _saveSettings(nextState);

    if (nextState.enabled) {
      await _applySchedule(nextState, notificationTitle: notificationTitle);
    }

    if (isClosed) return;
    emit(nextState);
  }

  Future<void> setQuietHours({
    required int startHour,
    required int endHour,
    required String notificationTitle,
  }) async {
    final nextState = state.copyWith(
      quietStartHour: startHour.clamp(0, 23),
      quietEndHour: endHour.clamp(0, 23),
      permissionDenied: false,
    );
    await _saveSettings(nextState);

    if (nextState.enabled) {
      await _applySchedule(nextState, notificationTitle: notificationTitle);
    }

    if (isClosed) return;
    emit(nextState);
  }

  Future<bool> sendTestNotification({
    required String notificationTitle,
  }) async {
    final granted = await notificationService.requestPermissions();
    if (!granted) {
      if (!isClosed) {
        emit(state.copyWith(permissionDenied: true));
      }
      return false;
    }

    await notificationService.showTestNotification(title: notificationTitle);
    return true;
  }

  Future<void> _saveSettings(ReminderState s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, s.enabled);
    await prefs.setInt(_keyIntervalHours, s.intervalHours);
    await prefs.setBool(_keyQuietHoursEnabled, s.quietHoursEnabled);
    await prefs.setInt(_keyQuietStartHour, s.quietStartHour);
    await prefs.setInt(_keyQuietEndHour, s.quietEndHour);
  }

  Future<int> _computeNextStartIndex(SharedPreferences prefs) async {
    if (kDhikrReminders.isEmpty) return 0;

    final savedStartIndex = prefs.getInt(_keyStartIndex) ?? 0;
    final savedEpochs = prefs.getStringList(_keyScheduledEpochs) ?? const [];
    if (savedEpochs.isEmpty) return savedStartIndex % kDhikrReminders.length;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    int firedCount = 0;
    for (final raw in savedEpochs) {
      final epoch = int.tryParse(raw);
      if (epoch != null && epoch <= nowMs) {
        firedCount++;
      }
    }
    return (savedStartIndex + firedCount) % kDhikrReminders.length;
  }

  Future<void> _clearScheduleTracking() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyScheduledEpochs);
  }

  Future<void> _applySchedule(
    ReminderState s, {
    required String notificationTitle,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final startIndex = await _computeNextStartIndex(prefs);

    final slots = await notificationService.scheduleDhikrReminders(
      intervalHours: s.intervalHours,
      quietHoursEnabled: s.quietHoursEnabled,
      quietStartHour: s.quietStartHour,
      quietEndHour: s.quietEndHour,
      title: notificationTitle,
      startIndex: startIndex,
    );

    await prefs.setInt(_keyStartIndex, startIndex);
    await prefs.setStringList(
      _keyScheduledEpochs,
      slots.map((slot) => slot.dateTime.millisecondsSinceEpoch.toString()).toList(),
    );
  }
}
