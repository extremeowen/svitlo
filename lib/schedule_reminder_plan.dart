import 'package:svitlo/queue_schedule_repository.dart';

class ScheduleReminder {
  const ScheduleReminder({
    required this.id,
    required this.triggerAt,
    required this.eventAt,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime triggerAt;
  final DateTime eventAt;
  final String title;
  final String body;
}

List<ScheduleReminder> planScheduleReminders({
  required String queue,
  required List<QueuePowerInterval> intervals,
  required DateTime scheduleDate,
  required DateTime now,
  Duration leadTime = const Duration(minutes: 15),
}) {
  final reminders = <ScheduleReminder>[];
  final date = DateTime(
    scheduleDate.year,
    scheduleDate.month,
    scheduleDate.day,
  );

  for (var index = 1; index < intervals.length; index++) {
    final previous = intervals[index - 1];
    final current = intervals[index];
    if (previous.availability == current.availability) continue;

    final isOutage = current.availability == PowerAvailability.outage;
    final eventAt = date.add(Duration(minutes: current.startMinute));
    final triggerAt = eventAt.subtract(leadTime);
    if (!triggerAt.isAfter(now)) continue;

    reminders.add(
      ScheduleReminder(
        id: current.startMinute + 1,
        triggerAt: triggerAt,
        eventAt: eventAt,
        title: isOutage ? 'Можливе відключення' : 'Можливе відновлення',
        body: isOutage
            ? 'Черга $queue: за графіком відключення о ${_formatTime(eventAt)}.'
            : 'Черга $queue: за графіком живлення має відновитися о '
                  '${_formatTime(eventAt)}.',
      ),
    );
  }

  return reminders;
}

String _formatTime(DateTime dateTime) =>
    '${dateTime.hour.toString().padLeft(2, '0')}:'
    '${dateTime.minute.toString().padLeft(2, '0')}';
