import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/notifications/dhikr_reminders_data.dart';
import 'package:azkar/core/notifications/notification_service.dart';

void main() {
  group('NotificationService scheduling logic', () {
    test('default dhikr list contains all 5 reminders', () {
      expect(kDhikrReminders.length, 5);
    });

    test('isInQuietHours handles overnight windows (22:00 - 07:00)', () {
      expect(NotificationService.isInQuietHours(22, 22, 7), isTrue);
      expect(NotificationService.isInQuietHours(23, 22, 7), isTrue);
      expect(NotificationService.isInQuietHours(0, 22, 7), isTrue);
      expect(NotificationService.isInQuietHours(6, 22, 7), isTrue);
      expect(NotificationService.isInQuietHours(7, 22, 7), isFalse);
      expect(NotificationService.isInQuietHours(15, 22, 7), isFalse);
      expect(NotificationService.isInQuietHours(21, 22, 7), isFalse);
    });

    test('computeActiveHours respects quiet hours for 2-hour interval', () {
      final hours = NotificationService.computeActiveHours(
        intervalHours: 2,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
      );
      expect(hours, [7, 9, 11, 13, 15, 17, 19, 21]);
    });

    test('computeActiveHours covers all 24 hours when quiet hours disabled', () {
      final hours = NotificationService.computeActiveHours(
        intervalHours: 6,
        quietHoursEnabled: false,
        quietStartHour: 22,
        quietEndHour: 7,
      );
      expect(hours, [0, 6, 12, 18]);
    });

    test('6-hour interval with quiet hours rotates continuously across days', () {
      // Active hours: [7, 13, 19] (3 slots/day)
      // Day 1: 7->#0, 13->#1, 19->#2
      // Day 2: 7->#3, 13->#4, 19->#0
      // Day 3: 7->#1, 13->#2, 19->#3
      final slots = NotificationService.generateUpcomingSlots(
        from: DateTime(2026, 12, 16, 6, 30),
        intervalHours: 6,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
        maxSlots: 9,
      );

      expect(slots.length, 9);
      expect(
        slots.map((s) => s.dhikrIndex).toList(),
        [0, 1, 2, 3, 4, 0, 1, 2, 3],
      );
      // Day 1
      expect(slots[0].dateTime, DateTime(2026, 12, 16, 7));
      expect(slots[1].dateTime, DateTime(2026, 12, 16, 13));
      expect(slots[2].dateTime, DateTime(2026, 12, 16, 19));
      // Day 2 continues with #3 and #4, then wraps back to #0
      expect(slots[3].dateTime, DateTime(2026, 12, 17, 7));
      expect(slots[3].message, kDhikrReminders[3]);
      expect(slots[4].dateTime, DateTime(2026, 12, 17, 13));
      expect(slots[4].message, kDhikrReminders[4]);
      expect(slots[5].dateTime, DateTime(2026, 12, 17, 19));
      expect(slots[5].message, kDhikrReminders[0]);
    });

    test('2-hour interval rotates across the day and continues next morning', () {
      // Active hours: [7, 9, 11, 13, 15, 17, 19, 21] (8 slots/day)
      // Day 1 gets indices [0, 1, 2, 3, 4, 0, 1, 2]
      // Day 2 starts at index 3 at 07:00
      final slots = NotificationService.generateUpcomingSlots(
        from: DateTime(2026, 12, 16, 6, 0),
        intervalHours: 2,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
        maxSlots: 10,
      );

      expect(
        slots.map((s) => s.dhikrIndex).toList(),
        [0, 1, 2, 3, 4, 0, 1, 2, 3, 4],
      );
      expect(slots[7].dateTime, DateTime(2026, 12, 16, 21));
      expect(slots[8].dateTime, DateTime(2026, 12, 17, 7));
      expect(slots[8].dhikrIndex, 3);
    });

    test('respects startIndex and maxScheduledSlots cap', () {
      final slots = NotificationService.generateUpcomingSlots(
        from: DateTime(2026, 12, 16, 10, 0),
        intervalHours: 2,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
        startIndex: 3,
      );

      expect(slots.length, NotificationService.maxScheduledSlots);
      expect(slots.first.dhikrIndex, 3);
      expect(slots[1].dhikrIndex, 4);
      expect(slots[2].dhikrIndex, 0);
    });
  });
}
