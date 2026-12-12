import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:svitlo/queue_lookup_repository.dart';
import 'package:svitlo/main.dart';
import 'package:svitlo/schedule_image_repository.dart';

void main() {
  testWidgets('separates schedule, queue selection, and settings into tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadSchedule: () async =>
              OfficialScheduleImage(imageBytes: Uint8List(0)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Офіційний графік усіх черг'), findsOneWidget);
    expect(find.text('Знайти чергу'), findsNothing);

    await tester.tap(find.text('Черга'));
    await tester.pumpAndSettle();
    expect(find.text('Знайти чергу'), findsOneWidget);
    expect(find.text('Сповіщення'), findsNothing);

    await tester.tap(find.text('Налаштування'));
    await tester.pumpAndSettle();
    expect(find.text('Сповіщення'), findsOneWidget);
    expect(find.text('Знайти чергу'), findsNothing);
  });

  testWidgets('selects a house from official lookup results', (tester) async {
    String? requestedLocality;
    String? requestedStreet;
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadSchedule: () async =>
              OfficialScheduleImage(imageBytes: Uint8List(0)),
          lookupQueue: ({required locality, required street}) async {
            requestedLocality = locality;
            requestedStreet = street;
            return const [
              QueueAddressRecord(
                locality: 'Луцьк',
                street: 'Лесі Українки',
                houses: '1, 1-А, 2',
                gpvQueue: '6.1',
                gavQueue: 'Не залучено',
              ),
            ];
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Черга'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('За адресою'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Населений пункт',
      ),
      'Луцьк',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Вулиця',
      ),
      'Лесі Українки',
    );
    await tester.tap(find.text('Знайти будинки'));
    await tester.pumpAndSettle();

    expect(requestedLocality, 'Луцьк');
    expect(requestedStreet, 'Лесі Українки');
    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Луцьк, Лесі Українки, 2 — ГПВ 6.1').last);
    await tester.pumpAndSettle();

    expect(find.text('Черга ГПВ 6.1'), findsOneWidget);
    await tester.tap(find.text('Черга'));
    await tester.pumpAndSettle();
    expect(find.text('Луцьк, Лесі Українки, 2'), findsOneWidget);
  });

  testWidgets('manually selects a queue without entering an address', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadSchedule: () async =>
              OfficialScheduleImage(imageBytes: Uint8List(0)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Черга'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Обрати чергу вручну'));
    await tester.pumpAndSettle();

    expect(find.text('Обрати свою чергу ГПВ'), findsOneWidget);
    expect(find.text('Оберіть підчергу'), findsOneWidget);
    final fieldRect = tester.getRect(
      find.byType(DropdownButtonFormField<String>),
    );
    final hintRect = tester.getRect(find.text('Оберіть підчергу'));
    expect(hintRect.center.dy, closeTo(fieldRect.center.dy, 12));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.1').last);
    await tester.pumpAndSettle();

    expect(find.text('Черга ГПВ 1.1'), findsOneWidget);
    expect(find.text('Показати офіційний графік'), findsOneWidget);
  });

  testWidgets('switches between today and tomorrow schedules', (tester) async {
    final loadedDays = <ScheduleDay>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadScheduleForDay: (day) async {
            loadedDays.add(day);
            return OfficialScheduleImage(imageBytes: Uint8List(0), day: day);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loadedDays, [ScheduleDay.today]);
    await tester.tap(find.text('Завтра').first);
    await tester.pumpAndSettle();

    expect(loadedDays, [ScheduleDay.today, ScheduleDay.tomorrow]);
    expect(find.text('Завтра'), findsOneWidget);
  });

  testWidgets('shows explicit age when the schedule is stale', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadSchedule: () async => OfficialScheduleImage(
            imageBytes: Uint8List(0),
            updatedAt: DateTime.now().subtract(const Duration(minutes: 20)),
            fetchedAt: DateTime.now().subtract(const Duration(minutes: 20)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Перевірено:'), findsOneWidget);
    expect(find.textContaining('дані можуть бути застарілими'), findsOneWidget);
  });

  testWidgets('supports larger system text without layout overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.8)),
          child: child!,
        ),
        home: SchedulePage(
          loadSchedule: () async =>
              OfficialScheduleImage(imageBytes: Uint8List(0)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Черга'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Налаштування'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('automatically reloads the schedule every five minutes', (
    tester,
  ) async {
    var loadCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(
          loadSchedule: () async {
            loadCount++;
            return OfficialScheduleImage(imageBytes: Uint8List(0));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loadCount, 1);
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    expect(loadCount, 1);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(loadCount, 2);
  });
}
