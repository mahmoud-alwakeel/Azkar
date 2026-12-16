part of 'reminder_cubit.dart';

class ReminderState {
  final bool enabled;
  final int intervalHours;
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;
  final bool isLoading;
  final bool permissionDenied;

  const ReminderState({
    this.enabled = false,
    this.intervalHours = 2,
    this.quietHoursEnabled = true,
    this.quietStartHour = 22,
    this.quietEndHour = 7,
    this.isLoading = false,
    this.permissionDenied = false,
  });

  ReminderState copyWith({
    bool? enabled,
    int? intervalHours,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    bool? isLoading,
    bool? permissionDenied,
  }) {
    return ReminderState(
      enabled: enabled ?? this.enabled,
      intervalHours: intervalHours ?? this.intervalHours,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      isLoading: isLoading ?? this.isLoading,
      permissionDenied: permissionDenied ?? this.permissionDenied,
    );
  }
}
