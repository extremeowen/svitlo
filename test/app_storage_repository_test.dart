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

  test('persists supported theme modes and rejects invalid values', () async {
    expect(await storage.readThemeMode(), isNull);

    await storage.saveThemeMode('dark');
    expect(await storage.readThemeMode(), 'dark');

    await expectLater(
      storage.saveThemeMode('neon'),
      throwsA(isA<AppStorageException>()),
    );
    await File('${directory.path}${Platform.pathSeparator}theme_mode.txt')
        .writeAsString('neon');
    await expectLater(
      storage.readThemeMode(),
      throwsA(isA<AppStorageException>()),
    );
  });

  test('stores recent addresses and favorites locally', () async {
    const first = SavedAddress(
      locality: 'Луцьк',
      street: 'Лесі Українки',
      house: '1-А',
      gpvQueue: '6.1',
      gavQueue: 'Не залучено',
    );
    const second = SavedAddress(
      locality: 'Луцьк',
      street: 'Київський майдан',
      house: '2',
      gpvQueue: '4.2',
      gavQueue: 'Не залучено',
    );

    await storage.recordRecentAddress(first);
    await storage.recordRecentAddress(second);
    await storage.recordRecentAddress(first);
    await storage.setAddressFavorite(first, isFavorite: true);

    final addressBook = await storage.readAddressBook();
    expect(addressBook.favorites.map((address) => address.key), [first.key]);
    expect(addressBook.recents.map((address) => address.key), [
      first.key,
      second.key,
    ]);

    final cleared = await storage.clearRecentAddresses();
    expect(cleared.favorites.map((address) => address.key), [first.key]);
    expect(cleared.recents, isEmpty);
  });

  test(
    'limits recent addresses and rejects malformed address-book data',
    () async {
      for (
        var index = 0;
        index < AppStorageRepository.maxRecentAddresses + 2;
        index++
      ) {
        await storage.recordRecentAddress(
          SavedAddress(
            locality: 'Луцьк',
            street: 'Вулиця $index',
            house: '1',
            gpvQueue: '1.1',
            gavQueue: 'Не залучено',
          ),
        );
      }

      expect(
        (await storage.readAddressBook()).recents,
        hasLength(AppStorageRepository.maxRecentAddresses),
      );
      await File('${directory.path}${Platform.pathSeparator}address_book.json')
          .writeAsString('{broken');
      await expectLater(
        storage.readAddressBook(),
        throwsA(isA<AppStorageException>()),
      );
    },
  );

  test('serializes address updates and enforces the favorites limit', () async {
    final addresses = List.generate(
      AppStorageRepository.maxFavoriteAddresses,
      (index) => SavedAddress(
        locality: 'Луцьк',
        street: 'Вулиця $index',
        house: '1',
        gpvQueue: '1.1',
        gavQueue: 'Не залучено',
      ),
    );
    await Future.wait([
      for (final address in addresses)
        storage.setAddressFavorite(address, isFavorite: true),
    ]);

    expect(
      (await storage.readAddressBook()).favorites,
      hasLength(AppStorageRepository.maxFavoriteAddresses),
    );
    await expectLater(
      storage.setAddressFavorite(
        const SavedAddress(
          locality: 'Луцьк',
          street: 'Нова вулиця',
          house: '1',
          gpvQueue: '1.1',
          gavQueue: 'Не залучено',
        ),
        isFavorite: true,
      ),
      throwsA(isA<AppStorageException>()),
    );
  });

  test('does not accept an invalid queue from local storage', () async {
    await File('${directory.path}${Platform.pathSeparator}selected_queue.txt')
        .writeAsString('99.9');

    await expectLater(
      storage.readSelectedQueue(),
      throwsA(isA<AppStorageException>()),
    );
  });

  test('persists supported app languages and rejects unknown values', () async {
    expect(await storage.readLanguageCode(), 'uk');

    await storage.saveLanguageCode('en');
    expect(await storage.readLanguageCode(), 'en');

    await expectLater(
      storage.saveLanguageCode('fr'),
      throwsA(isA<AppStorageException>()),
    );
  });

  test('persists validated reminder and widget appearance settings', () async {
    expect((await storage.readReminderSettings()).leadTimeMinutes, 15);
    expect((await storage.readWidgetAppearance()).accent, 'orange');

    const reminders = ReminderSettings(
      leadTimeMinutes: 5,
      notifyBeforeOutages: false,
      notifyBeforeRestoration: true,
    );
    const appearance = WidgetAppearanceSettings(
      accent: 'blue',
      background: 'light',
      showNextChange: false,
      showSource: true,
    );
    await storage.saveReminderSettings(reminders);
    await storage.saveWidgetAppearance(appearance);

    final savedReminders = await storage.readReminderSettings();
    expect(savedReminders.leadTimeMinutes, reminders.leadTimeMinutes);
    expect(savedReminders.notifyBeforeOutages, reminders.notifyBeforeOutages);
    expect(
      savedReminders.notifyBeforeRestoration,
      reminders.notifyBeforeRestoration,
    );
    expect(
      savedReminders.notifyOnScheduleChange,
      reminders.notifyOnScheduleChange,
    );
    final savedAppearance = await storage.readWidgetAppearance();
    expect(savedAppearance.accent, appearance.accent);
    expect(savedAppearance.background, appearance.background);
    expect(savedAppearance.showNextChange, appearance.showNextChange);
    expect(savedAppearance.showSource, appearance.showSource);
    await expectLater(
      storage.saveReminderSettings(const ReminderSettings(leadTimeMinutes: 10)),
      throwsA(isA<AppStorageException>()),
    );
  });

  test(
    'defaults schedule-change notifications for previously saved settings',
    () async {
      await File(
        '${directory.path}${Platform.pathSeparator}reminder_settings.json',
      ).writeAsString(
        '{"version":1,"leadTimeMinutes":15,'
        '"notifyBeforeOutages":true,"notifyBeforeRestoration":true}',
      );

      expect(
        (await storage.readReminderSettings()).notifyOnScheduleChange,
        isTrue,
      );
    },
  );

  test('bounds and clears local schedule change history', () async {
    final firstDate = DateTime(2026, 12, 12);
    for (
      var index = 0;
      index < AppStorageRepository.maxScheduleHistoryEntries + 2;
      index++
    ) {
      await storage.recordScheduleChange(
        ScheduleChangeEntry(
          detectedAt: firstDate.add(Duration(minutes: index)),
          scheduleDate: firstDate,
          publishedAt: firstDate,
          queue: '4.2',
        ),
      );
    }

    final history = await storage.readScheduleChangeHistory();
    expect(history, hasLength(AppStorageRepository.maxScheduleHistoryEntries));
    expect(
      history.first.detectedAt,
      firstDate.add(const Duration(minutes: 51)),
    );

    await storage.clearScheduleChangeHistory();
    expect(await storage.readScheduleChangeHistory(), isEmpty);
  });

  test('persists completion of the introductory guide', () async {
    expect(await storage.readIntroGuideCompleted(), isFalse);

    await storage.saveIntroGuideCompleted(true);
    expect(await storage.readIntroGuideCompleted(), isTrue);
  });
}
