import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/queue_schedule_repository.dart';
import 'package:svitlo/schedule_reminder_plan.dart';

void main() {
  test('plans 15-minute warnings for outage and restoration transitions', () {
    final scheduleDate = DateTime(2026, 12, 13);
    final reminders = planScheduleReminders(
      queue: '2.1',
      scheduleDate: scheduleDate,
      now: DateTime(2026, 12, 13, 7),
      intervals: const [
        QueuePowerInterval(
          startMinute: 0,
          endMinute: 480,
          availability: PowerAvailability.available,
        ),
        QueuePowerInterval(
          startMinute: 480,
          endMinute: 540,
          availability: PowerAvailability.outage,
        ),
        QueuePowerInterval(
          startMinute: 540,
          endMinute: 1440,
          availability: PowerAvailability.available,
        ),
      ],
    );

    expect(reminders, hasLength(2));
    expect(reminders[0].triggerAt, DateTime(2026, 12, 13, 7, 45));
    expect(reminders[0].eventAt, DateTime(2026, 12, 13, 8));
    expect(reminders[0].title, 'Можливе відключення');
    expect(reminders[1].triggerAt, DateTime(2026, 12, 13, 8, 45));
    expect(reminders[1].eventAt, DateTime(2026, 12, 13, 9));
    expect(reminders[1].title, 'Можливе відновлення');
  });

  test('skips elapsed alerts but keeps later changes scheduled', () {
    final reminders = planScheduleReminders(
      queue: '2.1',
      scheduleDate: DateTime(2026, 12, 13),
      now: DateTime(2026, 12, 13, 8),
      intervals: const [
        QueuePowerInterval(
          startMinute: 0,
          endMinute: 480,
          availability: PowerAvailability.available,
        ),
        QueuePowerInterval(
          startMinute: 480,
          endMinute: 540,
          availability: PowerAvailability.outage,
        ),
        QueuePowerInterval(
          startMinute: 540,
          endMinute: 1440,
          availability: PowerAvailability.available,
        ),
      ],
    );

    expect(reminders, hasLength(1));
    expect(reminders.single.title, 'Можливе відновлення');
    expect(reminders.single.triggerAt, DateTime(2026, 12, 13, 8, 45));
  });

  test('applies lead time, event filters, and English notification text', () {
    final reminders = planScheduleReminders(
      queue: '2.1',
      scheduleDate: DateTime(2026, 12, 13),
      now: DateTime(2026, 12, 13, 7),
      leadTime: const Duration(minutes: 5),
      notifyBeforeOutages: false,
      languageCode: 'en',
      intervals: const [
        QueuePowerInterval(
          startMinute: 0,
          endMinute: 480,
          availability: PowerAvailability.available,
        ),
        QueuePowerInterval(
          startMinute: 480,
          endMinute: 540,
          availability: PowerAvailability.outage,
        ),
        QueuePowerInterval(
          startMinute: 540,
          endMinute: 1440,
          availability: PowerAvailability.available,
        ),
      ],
    );

    expect(reminders, hasLength(1));
    expect(reminders.single.title, 'Possible restoration');
    expect(reminders.single.triggerAt, DateTime(2026, 12, 13, 8, 55));
    expect(reminders.single.body, contains('Queue 2.1'));
  });
}
