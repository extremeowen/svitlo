import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/app_storage_repository.dart';
import 'package:svitlo/schedule_image_repository.dart';

void main() {
  late Directory directory;
  late AppStorageRepository storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('volyn-outages-test-');
    storage = AppStorageRepository(directoryProvider: () async => directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('persists and removes the selected queue', () async {
    await storage.saveSelectedQueue('4.2');
    expect(await storage.readSelectedQueue(), '4.2');

    await storage.saveSelectedQueue(null);
    expect(await storage.readSelectedQueue(), isNull);
  });

  test(
    'loads the last schedule cache when the official source is unavailable',
    () async {
      final updatedAt = DateTime.utc(2026, 12, 12, 17, 5);
      final today = DateTime.now();
      await storage.saveSchedule(
        OfficialScheduleImage(
          imageBytes: Uint8List.fromList([1, 2, 3]),
          updatedAt: updatedAt,
          fetchedAt: today,
          scheduleDate: DateTime(today.year, today.month, today.day),
        ),
      );

      final schedule = await fetchScheduleWithCache(
        storage,
        fetchSchedule: () async {
          throw const ScheduleSourceException('source unavailable');
        },
      );

      expect(schedule.imageBytes, [1, 2, 3]);
      expect(schedule.fetchedAt, today);
      expect(schedule.updatedAt, updatedAt.toLocal());
      expect(schedule.isFromCache, isTrue);
      expect(schedule.cachedAt, isNotNull);
    },
  );

  test('does not use a previous date cache for today or tomorrow', () async {
    final oldDay = DateTime(2026, 12, 10);
    await storage.saveSchedule(
      OfficialScheduleImage(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        day: ScheduleDay.today,
        scheduleDate: oldDay,
      ),
    );

    expect(
      await storage.readCachedSchedule(
        day: ScheduleDay.today,
        now: DateTime(2026, 12, 12),
      ),
      isNull,
    );
    expect(
      await storage.readCachedSchedule(
        day: ScheduleDay.tomorrow,
        now: DateTime(2026, 12, 12),
      ),
      isNull,
    );
  });

  test('persists whether schedule reminders are enabled', () async {
    expect(await storage.readNotificationsEnabled(), isFalse);

    await storage.saveNotificationsEnabled(true);
    expect(await storage.readNotificationsEnabled(), isTrue);

    await storage.saveNotificationsEnabled(false);
    expect(await storage.readNotificationsEnabled(), isFalse);
  });

  test('does not accept an invalid queue from local storage', () async {
    await File('${directory.path}${Platform.pathSeparator}selected_queue.txt')
        .writeAsString('99.9');

    await expectLater(
      storage.readSelectedQueue(),
      throwsA(isA<AppStorageException>()),
    );
  });
}
