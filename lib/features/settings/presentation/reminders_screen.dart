import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../configs/localization/app_localizations.dart';
import '../../../core/notifications/dhikr_reminders_data.dart';
import '../../../core/notifications/reminder_cubit.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  String _intervalLabel(int hours, AppLocalizations l10n) {
    switch (hours) {
      case 1:
        return l10n.every_hour;
      case 2:
        return l10n.every_2_hours;
      case 3:
        return l10n.every_3_hours;
      case 6:
        return l10n.every_6_hours;
      case 24:
        return l10n.once_daily;
      default:
        return l10n.every_2_hours;
    }
  }

  String _formatHour(BuildContext context, int hour) {
    return TimeOfDay(hour: hour, minute: 0).format(context);
  }

  Future<void> _pickQuietHour({
    required BuildContext context,
    required int currentHour,
    required bool isStart,
    required ReminderState state,
    required AppLocalizations l10n,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentHour, minute: 0),
    );
    if (picked == null || !context.mounted) return;

    await context.read<ReminderCubit>().setQuietHours(
          startHour: isStart ? picked.hour : state.quietStartHour,
          endHour: isStart ? state.quietEndHour : picked.hour,
          notificationTitle: l10n.reminder_notification_title,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.dhikr_reminders,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: BlocBuilder<ReminderCubit, ReminderState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (state.permissionDenied)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          color: Colors.red.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.notification_permission_denied,
                          style: TextStyle(color: Colors.red.shade900),
                        ),
                      ),
                    ],
                  ),
                ),

              // Master toggle
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SwitchListTile(
                  title: Text(
                    l10n.enable_reminders,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Text(l10n.dhikr_reminders_subtitle),
                  activeTrackColor: Colors.teal.shade200,
                  activeColor: Colors.teal,
                  value: state.enabled,
                  onChanged: (value) {
                    context.read<ReminderCubit>().toggleReminders(
                          value,
                          notificationTitle: l10n.reminder_notification_title,
                        );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Frequency selector
              Text(
                l10n.reminder_interval,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ReminderCubit.supportedIntervals.map((hours) {
                      final selected = state.intervalHours == hours;
                      return ChoiceChip(
                        label: Text(_intervalLabel(hours, l10n)),
                        selected: selected,
                        selectedColor: Colors.teal.shade100,
                        checkmarkColor: Colors.teal.shade800,
                        onSelected: (_) {
                          context.read<ReminderCubit>().setInterval(
                                hours,
                                notificationTitle:
                                    l10n.reminder_notification_title,
                              );
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Quiet hours
              Text(
                l10n.quiet_hours,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text(
                        l10n.quiet_hours,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(l10n.quiet_hours_subtitle),
                      activeTrackColor: Colors.teal.shade200,
                      activeColor: Colors.teal,
                      value: state.quietHoursEnabled,
                      onChanged: (value) {
                        context.read<ReminderCubit>().toggleQuietHours(
                              value,
                              notificationTitle:
                                  l10n.reminder_notification_title,
                            );
                      },
                    ),
                    if (state.quietHoursEnabled) ...[
                      const Divider(height: 1),
                      Row(
                        children: [
                          Expanded(
                            child: ListTile(
                              title: Text(l10n.quiet_hours_from),
                              subtitle: Text(
                                _formatHour(context, state.quietStartHour),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal,
                                ),
                              ),
                              trailing: const Icon(Icons.access_time, size: 20),
                              onTap: () => _pickQuietHour(
                                context: context,
                                currentHour: state.quietStartHour,
                                isStart: true,
                                state: state,
                                l10n: l10n,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListTile(
                              title: Text(l10n.quiet_hours_to),
                              subtitle: Text(
                                _formatHour(context, state.quietEndHour),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal,
                                ),
                              ),
                              trailing: const Icon(Icons.access_time, size: 20),
                              onTap: () => _pickQuietHour(
                                context: context,
                                currentHour: state.quietEndHour,
                                isStart: false,
                                state: state,
                                l10n: l10n,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Test notification button
              OutlinedButton.icon(
                onPressed: () async {
                  final sent = await context
                      .read<ReminderCubit>()
                      .sendTestNotification(
                        notificationTitle: l10n.reminder_notification_title,
                      );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        sent
                            ? l10n.test_notification_sent
                            : l10n.notification_permission_denied,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_outlined),
                label: Text(l10n.test_notification),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.teal,
                  side: const BorderSide(color: Colors.teal),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Rotating dhikr list preview
              Text(
                l10n.reminder_messages_title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < kDhikrReminders.length; i++) ...[
                      ListTile(
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.teal.shade50,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal.shade700,
                            ),
                          ),
                        ),
                        title: Text(
                          kDhikrReminders[i],
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(height: 1.5),
                        ),
                      ),
                      if (i < kDhikrReminders.length - 1)
                        const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
