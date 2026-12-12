import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:svitlo/schedule_image_repository.dart';

class AppStorageException implements Exception {
  const AppStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppStorageRepository {
  AppStorageRepository({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static final _queuePattern = RegExp(r'^[1-6]\.[1-2]$');
  static const _queueFileName = 'selected_queue.txt';
  static const _todayScheduleFileName = 'last_schedule.json';
  static const _tomorrowScheduleFileName = 'last_schedule_tomorrow.json';
  static const _notificationsFileName = 'notifications_enabled.txt';

  final Future<Directory> Function() _directoryProvider;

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
