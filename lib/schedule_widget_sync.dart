import 'package:home_widget/home_widget.dart';
import 'package:svitlo/queue_schedule_repository.dart';
import 'package:svitlo/schedule_image_repository.dart';

const String scheduleWidgetProviderName =
    'ua.volyn.svitlo.schedule.ScheduleWidgetProvider';

class ScheduleWidgetState {
  const ScheduleWidgetState({
    required this.queue,
    required this.status,
    required this.nextChange,
    required this.source,
  });

  final String queue;
  final String status;
  final String nextChange;
  final String source;
}

ScheduleWidgetState buildScheduleWidgetState({
  required String? queue,
  required List<QueuePowerInterval>? intervals,
  required ScheduleDay? scheduleDay,
  required DateTime? scheduleDate,
  required bool isFromCache,
  required DateTime now,
}) {
  if (queue == null) {
    return const ScheduleWidgetState(
      queue: 'Чергу не обрано',
      status: 'Відкрийте застосунок, щоб вибрати свою чергу.',
      nextChange: '',
      source: '',
    );
  }

  final queueLabel = 'Черга $queue';
  if (scheduleDay != ScheduleDay.today ||
      scheduleDate == null ||
      !_sameDate(scheduleDate, now) ||
      intervals == null ||
      intervals.isEmpty) {
    return ScheduleWidgetState(
      queue: queueLabel,
      status: 'Відкрийте застосунок, щоб оновити графік.',
      nextChange: '',
      source: '',
    );
  }

  final minute = now.hour * 60 + now.minute;
  final current = intervals.where(
    (interval) => interval.startMinute <= minute && minute < interval.endMinute,
  );
  if (current.isEmpty) {
    return ScheduleWidgetState(
      queue: queueLabel,
      status: 'Немає даних на цей час.',
      nextChange: '',
      source: isFromCache ? 'Кешовані дані' : 'Офіційний графік',
    );
  }

  final currentAvailability = current.first.availability;
  final next = intervals.where(
    (interval) =>
        interval.startMinute > minute &&
        interval.availability != currentAvailability,
  );
  final nextChange = next.isEmpty
      ? 'Наступну зміну не вказано'
      : 'Наступна зміна о ${_formatMinute(next.first.startMinute)}';
  return ScheduleWidgetState(
    queue: queueLabel,
    status: currentAvailability == PowerAvailability.available
        ? 'За графіком світло є'
        : 'За графіком можливе відключення',
    nextChange: nextChange,
    source: isFromCache ? 'Кешовані дані' : 'Офіційний графік',
  );
}

Future<void> syncScheduleWidget({
  required String? queue,
  required OfficialScheduleImage? schedule,
  required DateTime now,
}) async {
  final intervals =
      queue != null && schedule != null && schedule.day == ScheduleDay.today
      ? await readQueuePowerIntervals(schedule.imageBytes, queue)
      : null;
  final state = buildScheduleWidgetState(
    queue: queue,
    intervals: intervals,
    scheduleDay: schedule?.day,
    scheduleDate: schedule?.scheduleDate,
    isFromCache: schedule?.isFromCache ?? false,
    now: now,
  );
  await HomeWidget.saveWidgetData<String>('queue', state.queue);
  await HomeWidget.saveWidgetData<String>('status', state.status);
  await HomeWidget.saveWidgetData<String>('nextChange', state.nextChange);
  await HomeWidget.saveWidgetData<String>('source', state.source);
  await HomeWidget.saveWidgetData<String>('updatedAt', _formatTime(now));
  await HomeWidget.updateWidget(
    qualifiedAndroidName: scheduleWidgetProviderName,
  );
}

bool _sameDate(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

String _formatMinute(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:'
    '${(minute % 60).toString().padLeft(2, '0')}';

String _formatTime(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';
