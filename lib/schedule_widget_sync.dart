import 'package:home_widget/home_widget.dart';
import 'package:svitlo/app_localization.dart';
import 'package:svitlo/app_storage_repository.dart';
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
  String languageCode = 'uk',
}) {
  if (queue == null) {
    return ScheduleWidgetState(
      queue: localizeAppText('Чергу не обрано', languageCode),
      status: localizeAppText(
        'Відкрийте застосунок, щоб вибрати свою чергу.',
        languageCode,
      ),
      nextChange: '',
      source: '',
    );
  }

  final queueLabel = localizeAppText('Черга $queue', languageCode);
  if (scheduleDay != ScheduleDay.today ||
      scheduleDate == null ||
      !_sameDate(scheduleDate, now) ||
      intervals == null ||
      intervals.isEmpty) {
    return ScheduleWidgetState(
      queue: queueLabel,
      status: localizeAppText(
        'Відкрийте застосунок, щоб оновити графік.',
        languageCode,
      ),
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
      status: localizeAppText('Немає даних на цей час.', languageCode),
      nextChange: '',
      source: localizeAppText(
        isFromCache ? 'Кешовані дані' : 'Офіційний графік',
        languageCode,
      ),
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
    status: localizeAppText(
      currentAvailability == PowerAvailability.available
          ? 'За графіком світло є'
          : 'За графіком можливе відключення',
      languageCode,
    ),
    nextChange: localizeAppText(nextChange, languageCode),
    source: localizeAppText(
      isFromCache ? 'Кешовані дані' : 'Офіційний графік',
      languageCode,
    ),
  );
}

Future<void> syncScheduleWidget({
  required String? queue,
  required OfficialScheduleImage? schedule,
  required DateTime now,
  String languageCode = 'uk',
  WidgetAppearanceSettings appearance = const WidgetAppearanceSettings(),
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
    languageCode: languageCode,
  );
  await HomeWidget.saveWidgetData<String>('queue', state.queue);
  await HomeWidget.saveWidgetData<String>('status', state.status);
  await HomeWidget.saveWidgetData<String>('nextChange', state.nextChange);
  await HomeWidget.saveWidgetData<String>('source', state.source);
  await HomeWidget.saveWidgetData<String>('updatedAt', _formatTime(now));
  await HomeWidget.saveWidgetData<String>('widgetAccent', appearance.accent);
  await HomeWidget.saveWidgetData<String>('languageCode', languageCode);
  await HomeWidget.saveWidgetData<String>(
    'widgetBackground',
    appearance.background,
  );
  await HomeWidget.saveWidgetData<bool>(
    'showNextChange',
    appearance.showNextChange,
  );
  await HomeWidget.saveWidgetData<bool>('showSource', appearance.showSource);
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
