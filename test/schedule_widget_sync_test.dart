import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/queue_schedule_repository.dart';
import 'package:svitlo/schedule_image_repository.dart';
import 'package:svitlo/schedule_widget_sync.dart';

void main() {
  final intervals = [
    const QueuePowerInterval(
      startMinute: 0,
      endMinute: 420,
      availability: PowerAvailability.available,
    ),
    const QueuePowerInterval(
      startMinute: 420,
      endMinute: 600,
      availability: PowerAvailability.outage,
    ),
    const QueuePowerInterval(
      startMinute: 600,
      endMinute: 1440,
      availability: PowerAvailability.available,
    ),
  ];

  test('shows the selected queue, forecast status, and next transition', () {
    final state = buildScheduleWidgetState(
      queue: '4.2',
      intervals: intervals,
      scheduleDay: ScheduleDay.today,
      scheduleDate: DateTime(2026, 12, 12),
      isFromCache: false,
      now: DateTime(2026, 12, 12, 8),
    );

    expect(state.queue, 'Черга 4.2');
    expect(state.status, 'За графіком можливе відключення');
    expect(state.nextChange, 'Наступна зміна о 10:00');
    expect(state.source, 'Офіційний графік');
  });

  test('labels cache data and avoids using tomorrow as today status', () {
    final cached = buildScheduleWidgetState(
      queue: '4.2',
      intervals: intervals,
      scheduleDay: ScheduleDay.today,
      scheduleDate: DateTime(2026, 12, 12),
      isFromCache: true,
      now: DateTime(2026, 12, 12, 8),
    );
    final tomorrow = buildScheduleWidgetState(
      queue: '4.2',
      intervals: intervals,
      scheduleDay: ScheduleDay.tomorrow,
      scheduleDate: DateTime(2026, 12, 13),
      isFromCache: false,
      now: DateTime(2026, 12, 12, 8),
    );

    expect(cached.source, 'Кешовані дані');
    expect(tomorrow.status, 'Відкрийте застосунок, щоб оновити графік.');
    expect(tomorrow.nextChange, isEmpty);
  });

  test('asks users to select a queue when none is saved', () {
    final state = buildScheduleWidgetState(
      queue: null,
      intervals: null,
      scheduleDay: null,
      scheduleDate: null,
      isFromCache: false,
      now: DateTime(2026, 12, 12),
    );

    expect(state.queue, 'Чергу не обрано');
    expect(state.status, contains('вибрати свою чергу'));
  });

  test('localizes widget state and exposes appearance preferences', () {
    final state = buildScheduleWidgetState(
      queue: '4.2',
      intervals: intervals,
      scheduleDay: ScheduleDay.today,
      scheduleDate: DateTime(2026, 12, 12),
      isFromCache: false,
      now: DateTime(2026, 12, 12, 8),
      languageCode: 'en',
    );

    expect(state.queue, 'Queue 4.2');
    expect(state.status, 'An outage is possible according to the schedule');
    expect(state.nextChange, 'Next change at 10:00');
    expect(state.source, 'Official schedule');
  });

  test('updates the widget by its fully qualified provider name', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('home_widget');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await syncScheduleWidget(
      queue: null,
      schedule: null,
      now: DateTime(2026, 12, 12, 8),
    );

    final updateCall = calls.lastWhere((call) => call.method == 'updateWidget');
    final arguments = updateCall.arguments! as Map<Object?, Object?>;
    expect(arguments['qualifiedAndroidName'], scheduleWidgetProviderName);
    expect(arguments['android'], isNull);
  });
}
