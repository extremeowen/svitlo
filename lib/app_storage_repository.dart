import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:svitlo/queue_lookup_repository.dart';
import 'package:svitlo/schedule_image_repository.dart';

class AppStorageException implements Exception {
  const AppStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SavedAddress {
  const SavedAddress({
    required this.locality,
    required this.street,
    required this.house,
    required this.gpvQueue,
    required this.gavQueue,
  });

  final String locality;
  final String street;
  final String house;
  final String gpvQueue;
  final String gavQueue;

  String get key => [
    _normalizeAddressPart(locality),
    _normalizeAddressPart(street),
    normalizeHouseNumber(house),
  ].join('|');

  Map<String, Object> toJson() => {
    'locality': locality,
    'street': street,
    'house': house,
    'gpvQueue': gpvQueue,
    'gavQueue': gavQueue,
  };

  factory SavedAddress.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const AppStorageException(
        'Збережена адреса має некоректний формат.',
      );
    }

    String readField(String name) {
      final field = value[name];
      if (field is! String || field.trim().isEmpty) {
        throw const AppStorageException(
          'Збережена адреса містить неповні дані.',
        );
      }
      return field.trim();
    }

    return SavedAddress(
      locality: readField('locality'),
      street: readField('street'),
      house: readField('house'),
      gpvQueue: readField('gpvQueue'),
      gavQueue: readField('gavQueue'),
    );
  }
}

class AddressBook {
  const AddressBook({this.favorites = const [], this.recents = const []});

  final List<SavedAddress> favorites;
  final List<SavedAddress> recents;
}

class ReminderSettings {
  const ReminderSettings({
    this.leadTimeMinutes = 15,
    this.notifyBeforeOutages = true,
    this.notifyBeforeRestoration = true,
    this.notifyOnScheduleChange = true,
  });

  static const supportedLeadTimes = {5, 15, 30};

  final int leadTimeMinutes;
  final bool notifyBeforeOutages;
  final bool notifyBeforeRestoration;
  final bool notifyOnScheduleChange;
}

class WidgetAppearanceSettings {
  const WidgetAppearanceSettings({
    this.accent = 'orange',
    this.background = 'dark',
    this.showNextChange = true,
    this.showSource = true,
  });

  static const supportedAccents = {'orange', 'blue', 'green', 'purple'};
  static const supportedBackgrounds = {'dark', 'light'};

  final String accent;
  final String background;
  final bool showNextChange;
  final bool showSource;
}

class ScheduleChangeEntry {
  const ScheduleChangeEntry({
    required this.detectedAt,
    required this.scheduleDate,
    required this.publishedAt,
    this.queue,
  });

  final DateTime detectedAt;
  final DateTime scheduleDate;
  final DateTime? publishedAt;
  final String? queue;

  Map<String, Object?> toJson() => {
    'detectedAt': detectedAt.toIso8601String(),
    'scheduleDate': scheduleDate.toIso8601String(),
    'publishedAt': publishedAt?.toIso8601String(),
    'queue': queue,
  };

  factory ScheduleChangeEntry.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const AppStorageException(
        'Запис історії змін має некоректний формат.',
      );
    }

    DateTime readDate(String key) {
      final raw = value[key];
      if (raw is! String) {
        throw const AppStorageException(
          'Запис історії змін містить некоректну дату.',
        );
      }
      final parsed = DateTime.tryParse(raw);
      if (parsed == null) {
        throw const AppStorageException(
          'Запис історії змін містить некоректну дату.',
        );
      }
      return parsed;
    }

    final publishedAt = value['publishedAt'];
    final queue = value['queue'];
    if ((publishedAt != null && publishedAt is! String) ||
        (queue != null && queue is! String)) {
      throw const AppStorageException(
        'Запис історії змін містить некоректні дані.',
      );
    }
    final parsedPublishedAt = publishedAt == null
        ? null
        : DateTime.tryParse(publishedAt as String);
    if (publishedAt != null && parsedPublishedAt == null) {
      throw const AppStorageException(
        'Запис історії змін містить некоректну дату.',
      );
    }
    return ScheduleChangeEntry(
      detectedAt: readDate('detectedAt'),
      scheduleDate: readDate('scheduleDate'),
      publishedAt: parsedPublishedAt,
      queue: queue as String?,
    );
  }
}

class AppStorageRepository {
  AppStorageRepository({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static final _queuePattern = RegExp(r'^[1-6]\.[1-2]$');
  static const int maxFavoriteAddresses = 20;
  static const int maxRecentAddresses = 10;
  static const _queueFileName = 'selected_queue.txt';
  static const _todayScheduleFileName = 'last_schedule.json';
  static const _tomorrowScheduleFileName = 'last_schedule_tomorrow.json';
  static const _notificationsFileName = 'notifications_enabled.txt';
  static const _addressBookFileName = 'address_book.json';
  static const _themeModeFileName = 'theme_mode.txt';
  static const _languageCodeFileName = 'language_code.txt';
  static const _reminderSettingsFileName = 'reminder_settings.json';
  static const _widgetAppearanceFileName = 'widget_appearance.json';
  static const _scheduleHistoryFileName = 'schedule_change_history.json';
  static const _introGuideFileName = 'intro_guide_completed.txt';
  static const int maxScheduleHistoryEntries = 50;

  final Future<Directory> Function() _directoryProvider;
  Future<void> _addressBookOperationQueue = Future<void>.value();

  Future<String?> readSelectedQueue() async {
    final file = await _file(_queueFileName);
    if (!await file.exists()) return null;

    final queue = (await file.readAsString()).trim();
    if (!_queuePattern.hasMatch(queue)) {
      throw const AppStorageException(
        'Збережений номер черги має некоректний формат.',
      );
    }
    return queue;
  }

  Future<void> saveSelectedQueue(String? queue) async {
    final file = await _file(_queueFileName);
    if (queue == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    if (!_queuePattern.hasMatch(queue)) {
      throw const AppStorageException('Не вдалося зберегти некоректну чергу.');
    }
    await file.writeAsString(queue, flush: true);
  }

  Future<bool> readNotificationsEnabled() async {
    final file = await _file(_notificationsFileName);
    if (!await file.exists()) return false;

    final value = (await file.readAsString()).trim();
    if (value != 'true' && value != 'false') {
      throw const AppStorageException(
        'Збережене налаштування сповіщень має некоректний формат.',
      );
    }
    return value == 'true';
  }

  Future<void> saveNotificationsEnabled(bool enabled) async {
    final file = await _file(_notificationsFileName);
    await file.writeAsString('$enabled', flush: true);
  }

  Future<String?> readThemeMode() async {
    final file = await _file(_themeModeFileName);
    if (!await file.exists()) return null;

    final value = (await file.readAsString()).trim();
    if (!const {'system', 'light', 'dark'}.contains(value)) {
      throw const AppStorageException(
        'Збережене налаштування теми має некоректний формат.',
      );
    }
    return value;
  }

  Future<void> saveThemeMode(String mode) async {
    if (!const {'system', 'light', 'dark'}.contains(mode)) {
      throw const AppStorageException(
        'Не вдалося зберегти невідомий режим теми.',
      );
    }
    final file = await _file(_themeModeFileName);
    await file.writeAsString(mode, flush: true);
  }

  Future<String> readLanguageCode() async {
    final file = await _file(_languageCodeFileName);
    if (!await file.exists()) return 'uk';

    final value = (await file.readAsString()).trim();
    if (!const {'uk', 'en'}.contains(value)) {
      throw const AppStorageException(
        'Збережене налаштування мови має некоректний формат.',
      );
    }
    return value;
  }

  Future<void> saveLanguageCode(String languageCode) async {
    if (!const {'uk', 'en'}.contains(languageCode)) {
      throw const AppStorageException(
        'Не вдалося зберегти невідому мову інтерфейсу.',
      );
    }
    final file = await _file(_languageCodeFileName);
    await file.writeAsString(languageCode, flush: true);
  }

  Future<ReminderSettings> readReminderSettings() async {
    final file = await _file(_reminderSettingsFileName);
    if (!await file.exists()) return const ReminderSettings();
    final decoded = await _readJson(file, 'Налаштування нагадувань');
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        !ReminderSettings.supportedLeadTimes.contains(
          decoded['leadTimeMinutes'],
        ) ||
        decoded['notifyBeforeOutages'] is! bool ||
        decoded['notifyBeforeRestoration'] is! bool ||
        (decoded['notifyOnScheduleChange'] != null &&
            decoded['notifyOnScheduleChange'] is! bool)) {
      throw const AppStorageException(
        'Збережені налаштування нагадувань мають некоректний формат.',
      );
    }
    return ReminderSettings(
      leadTimeMinutes: decoded['leadTimeMinutes']! as int,
      notifyBeforeOutages: decoded['notifyBeforeOutages']! as bool,
      notifyBeforeRestoration: decoded['notifyBeforeRestoration']! as bool,
      notifyOnScheduleChange:
          (decoded['notifyOnScheduleChange'] as bool?) ?? true,
    );
  }

  Future<void> saveReminderSettings(ReminderSettings settings) async {
    if (!ReminderSettings.supportedLeadTimes.contains(
      settings.leadTimeMinutes,
    )) {
      throw const AppStorageException(
        'Не вдалося зберегти інтервал нагадування.',
      );
    }
    final file = await _file(_reminderSettingsFileName);
    await file.writeAsString(
      jsonEncode({
        'version': 1,
        'leadTimeMinutes': settings.leadTimeMinutes,
        'notifyBeforeOutages': settings.notifyBeforeOutages,
        'notifyBeforeRestoration': settings.notifyBeforeRestoration,
        'notifyOnScheduleChange': settings.notifyOnScheduleChange,
      }),
      flush: true,
    );
  }

  Future<WidgetAppearanceSettings> readWidgetAppearance() async {
    final file = await _file(_widgetAppearanceFileName);
    if (!await file.exists()) return const WidgetAppearanceSettings();
    final decoded = await _readJson(file, 'Налаштування віджета');
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['accent'] is! String ||
        !WidgetAppearanceSettings.supportedAccents.contains(
          decoded['accent'],
        ) ||
        decoded['background'] is! String ||
        !WidgetAppearanceSettings.supportedBackgrounds.contains(
          decoded['background'],
        ) ||
        decoded['showNextChange'] is! bool ||
        decoded['showSource'] is! bool) {
      throw const AppStorageException(
        'Збережені налаштування віджета мають некоректний формат.',
      );
    }
    return WidgetAppearanceSettings(
      accent: decoded['accent']! as String,
      background: decoded['background']! as String,
      showNextChange: decoded['showNextChange']! as bool,
      showSource: decoded['showSource']! as bool,
    );
  }

  Future<void> saveWidgetAppearance(WidgetAppearanceSettings settings) async {
    if (!WidgetAppearanceSettings.supportedAccents.contains(settings.accent) ||
        !WidgetAppearanceSettings.supportedBackgrounds.contains(
          settings.background,
        )) {
      throw const AppStorageException(
        'Не вдалося зберегти невідомий стиль віджета.',
      );
    }
    final file = await _file(_widgetAppearanceFileName);
    await file.writeAsString(
      jsonEncode({
        'version': 1,
        'accent': settings.accent,
        'background': settings.background,
        'showNextChange': settings.showNextChange,
        'showSource': settings.showSource,
      }),
      flush: true,
    );
  }

  Future<List<ScheduleChangeEntry>> readScheduleChangeHistory() async {
    final file = await _file(_scheduleHistoryFileName);
    if (!await file.exists()) return const [];
    final decoded = await _readJson(file, 'Історія змін графіка');
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['entries'] is! List) {
      throw const AppStorageException(
        'Збережена історія змін має некоректний формат.',
      );
    }
    final entries = (decoded['entries']! as List<Object?>)
        .map(ScheduleChangeEntry.fromJson)
        .toList();
    if (entries.length > maxScheduleHistoryEntries) {
      throw const AppStorageException(
        'Збережена історія змін перевищує допустимий розмір.',
      );
    }
    return entries;
  }

  Future<List<ScheduleChangeEntry>> recordScheduleChange(
    ScheduleChangeEntry entry,
  ) async {
    final entries = await readScheduleChangeHistory();
    final updated = [
      entry,
      ...entries,
    ].take(maxScheduleHistoryEntries).toList();
    final file = await _file(_scheduleHistoryFileName);
    await file.writeAsString(
      jsonEncode({
        'version': 1,
        'entries': updated.map((item) => item.toJson()).toList(),
      }),
      flush: true,
    );
    return updated;
  }

  Future<void> clearScheduleChangeHistory() async {
    final file = await _file(_scheduleHistoryFileName);
    if (await file.exists()) await file.delete();
  }

  Future<bool> readIntroGuideCompleted() async {
    final file = await _file(_introGuideFileName);
    if (!await file.exists()) return false;
    final value = (await file.readAsString()).trim();
    if (value != 'true' && value != 'false') {
      throw const AppStorageException(
        'Збережений стан вступного гіда має некоректний формат.',
      );
    }
    return value == 'true';
  }

  Future<void> saveIntroGuideCompleted(bool completed) async {
    final file = await _file(_introGuideFileName);
    await file.writeAsString('$completed', flush: true);
  }

  Future<AddressBook> readAddressBook() async {
    final file = await _file(_addressBookFileName);
    if (!await file.exists()) return const AddressBook();

    final Object? decoded;
    try {
      decoded = jsonDecode(await file.readAsString());
    } on FormatException {
      throw const AppStorageException(
        'Збережені адреси пошкоджені й не можуть бути прочитані.',
      );
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['favorites'] is! List ||
        decoded['recents'] is! List) {
      throw const AppStorageException(
        'Файл збережених адрес має невідомий формат.',
      );
    }

    return AddressBook(
      favorites: _readAddresses(
        decoded['favorites']! as List<Object?>,
        maxCount: maxFavoriteAddresses,
      ),
      recents: _readAddresses(
        decoded['recents']! as List<Object?>,
        maxCount: maxRecentAddresses,
      ),
    );
  }

  Future<AddressBook> recordRecentAddress(SavedAddress address) =>
      _serializeAddressBook(() async {
        final current = await readAddressBook();
        final recents = [
          address,
          ...current.recents.where((saved) => saved.key != address.key),
        ].take(maxRecentAddresses).toList();
        final favorites = current.favorites
            .map((saved) => saved.key == address.key ? address : saved)
            .toList();
        final updated = AddressBook(favorites: favorites, recents: recents);
        await _writeAddressBook(updated);
        return updated;
      });

  Future<AddressBook> setAddressFavorite(
    SavedAddress address, {
    required bool isFavorite,
  }) => _serializeAddressBook(() async {
    final current = await readAddressBook();
    final favorites = current.favorites
        .where((saved) => saved.key != address.key)
        .toList();
    if (isFavorite) {
      if (current.favorites.every((saved) => saved.key != address.key) &&
          favorites.length >= maxFavoriteAddresses) {
        throw const AppStorageException(
          'Можна зберегти не більше 20 улюблених адрес.',
        );
      }
      favorites.insert(0, address);
    }
    final updated = AddressBook(favorites: favorites, recents: current.recents);
    await _writeAddressBook(updated);
    return updated;
  });

  Future<AddressBook> clearRecentAddresses() => _serializeAddressBook(() async {
    final current = await readAddressBook();
    final updated = AddressBook(favorites: current.favorites);
    await _writeAddressBook(updated);
    return updated;
  });

  Future<void> saveSchedule(OfficialScheduleImage schedule) async {
    final file = await _file(_scheduleFileName(schedule.day));
    final contents = jsonEncode({
      'version': 1,
      'day': schedule.day.name,
      'scheduleDate': schedule.scheduleDate?.toIso8601String(),
      'updatedAt': schedule.updatedAt?.toIso8601String(),
      'fetchedAt': schedule.fetchedAt?.toIso8601String(),
      'image': base64Encode(schedule.imageBytes),
    });
    await file.writeAsString(contents, flush: true);
  }

  Future<OfficialScheduleImage?> readCachedSchedule({
    ScheduleDay day = ScheduleDay.today,
    DateTime? now,
  }) async {
    final file = await _file(_scheduleFileName(day));
    if (!await file.exists()) return null;

    final Object? decoded;
    try {
      decoded = jsonDecode(await file.readAsString());
    } on FormatException {
      throw const AppStorageException(
        'Кешований графік пошкоджений і не може бути прочитаний.',
      );
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['image'] is! String) {
      throw const AppStorageException(
        'Файл кешу графіка має невідомий формат.',
      );
    }

    final Uint8List imageBytes;
    try {
      imageBytes = base64Decode(decoded['image']! as String);
    } on FormatException {
      throw const AppStorageException(
        'Кешоване зображення графіка пошкоджене.',
      );
    }
    final cachedAt = (await file.lastModified()).toLocal();
    final dateValue = decoded['updatedAt'];
    final updatedAt = dateValue is String
        ? DateTime.tryParse(dateValue)?.toLocal()
        : null;
    final scheduleDateValue = decoded['scheduleDate'];
    final scheduleDate = scheduleDateValue is String
        ? DateTime.tryParse(scheduleDateValue)?.toLocal()
        : _dateOnly(updatedAt ?? cachedAt);
    if (scheduleDate == null || !_sameDate(scheduleDate, day.dateFor(now))) {
      return null;
    }
    final fetchedAtValue = decoded['fetchedAt'];
    final fetchedAt = fetchedAtValue is String
        ? DateTime.tryParse(fetchedAtValue)?.toLocal()
        : cachedAt;
    return OfficialScheduleImage(
      imageBytes: imageBytes,
      day: day,
      scheduleDate: scheduleDate,
      updatedAt: updatedAt,
      fetchedAt: fetchedAt,
      isFromCache: true,
      cachedAt: cachedAt,
    );
  }

  List<SavedAddress> _readAddresses(
    List<Object?> values, {
    required int maxCount,
  }) {
    if (values.length > maxCount) {
      throw const AppStorageException(
        'Файл збережених адрес містить забагато записів.',
      );
    }
    final addresses = values.map(SavedAddress.fromJson).toList();
    if (addresses.map((address) => address.key).toSet().length !=
        addresses.length) {
      throw const AppStorageException('Файл збережених адрес містить повтори.');
    }
    return List.unmodifiable(addresses);
  }

  Future<void> _writeAddressBook(AddressBook addressBook) async {
    final file = await _file(_addressBookFileName);
    await file.writeAsString(
      jsonEncode({
        'version': 1,
        'favorites': addressBook.favorites
            .map((address) => address.toJson())
            .toList(),
        'recents': addressBook.recents
            .map((address) => address.toJson())
            .toList(),
      }),
      flush: true,
    );
  }

  Future<Object?> _readJson(File file, String description) async {
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      throw AppStorageException(
        '$description пошкоджені й не можуть бути прочитані.',
      );
    }
  }

  Future<AddressBook> _serializeAddressBook(
    Future<AddressBook> Function() operation,
  ) {
    final completer = Completer<AddressBook>();
    _addressBookOperationQueue = _addressBookOperationQueue.then((_) async {
      try {
        completer.complete(await operation());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  String _scheduleFileName(ScheduleDay day) => switch (day) {
    ScheduleDay.today => _todayScheduleFileName,
    ScheduleDay.tomorrow => _tomorrowScheduleFileName,
  };

  Future<File> _file(String name) async {
    final directory = await _directoryProvider();
    await directory.create(recursive: true);
    return File('${directory.path}${Platform.pathSeparator}$name');
  }
}

String _normalizeAddressPart(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

Future<OfficialScheduleImage> fetchScheduleWithCache(
  AppStorageRepository storage, {
  ScheduleDay day = ScheduleDay.today,
  Future<OfficialScheduleImage> Function()? fetchSchedule,
}) async {
  try {
    final freshSchedule =
        await (fetchSchedule ?? (() => fetchOfficialScheduleImage(day: day)))();
    await _saveCacheBestEffort(storage, freshSchedule);
    return freshSchedule;
  } on ScheduleSourceException {
    final cached = await _readCacheBestEffort(storage, day);
    if (cached != null) return cached;
    rethrow;
  } on TimeoutException {
    final cached = await _readCacheBestEffort(storage, day);
    if (cached != null) return cached;
    rethrow;
  } on IOException {
    final cached = await _readCacheBestEffort(storage, day);
    if (cached != null) return cached;
    rethrow;
  } on http.ClientException {
    final cached = await _readCacheBestEffort(storage, day);
    if (cached != null) return cached;
    rethrow;
  }
}

Future<OfficialScheduleImage?> _readCacheBestEffort(
  AppStorageRepository storage,
  ScheduleDay day,
) async {
  try {
    return await storage.readCachedSchedule(day: day);
  } on AppStorageException catch (error) {
    debugPrint('Could not read the cached schedule: ${error.message}');
    return null;
  } on FileSystemException catch (error) {
    debugPrint('Could not read the cached schedule: $error');
    return null;
  } on PlatformException catch (error) {
    debugPrint('Could not access the cached schedule: $error');
    return null;
  }
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool _sameDate(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

Future<void> _saveCacheBestEffort(
  AppStorageRepository storage,
  OfficialScheduleImage schedule,
) async {
  try {
    await storage.saveSchedule(schedule);
  } on AppStorageException catch (error) {
    debugPrint('Could not save the schedule cache: ${error.message}');
  } on FileSystemException catch (error) {
    debugPrint('Could not save the schedule cache: $error');
  } on PlatformException catch (error) {
    debugPrint('Could not access schedule cache storage: $error');
  }
}
