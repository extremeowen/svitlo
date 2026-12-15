import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

// This endpoint serves the graph image used by the official embedded widget.
const String _apiHost = 'api-voe-poweron.inneti.net';

enum ScheduleDay {
  today,
  tomorrow;

  String get optionKey => switch (this) {
    ScheduleDay.today => 'pw_gpv_image_today',
    ScheduleDay.tomorrow => 'pw_gpv_image_tomorrow',
  };

  DateTime dateFor([DateTime? now]) {
    final localNow = (now ?? DateTime.now()).toLocal();
    return DateTime(
      localNow.year,
      localNow.month,
      localNow.day + (this == tomorrow ? 1 : 0),
    );
  }
}

class ScheduleSourceException implements Exception {
  const ScheduleSourceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ScheduleImageMetadata {
  const ScheduleImageMetadata({required this.imageUri, this.updatedAt});

  final Uri imageUri;
  final DateTime? updatedAt;
}

class OfficialScheduleImage {
  const OfficialScheduleImage({
    required this.imageBytes,
    this.day = ScheduleDay.today,
    this.scheduleDate,
    this.updatedAt,
    this.fetchedAt,
    this.isFromCache = false,
    this.cachedAt,
  });

  final Uint8List imageBytes;
  final ScheduleDay day;
  final DateTime? scheduleDate;
  final DateTime? updatedAt;
  final DateTime? fetchedAt;
  final bool isFromCache;
  final DateTime? cachedAt;
}

ScheduleImageMetadata parseScheduleImageMetadata(
  Object? payload, {
  ScheduleDay day = ScheduleDay.today,
}) {
  if (payload is! Map<String, dynamic> ||
      payload['hydra:member'] is! List<Object?>) {
    throw const ScheduleSourceException(
      'Офіційний сервіс надіслав дані графіка у невідомому форматі.',
    );
  }

  final members = payload['hydra:member']! as List<Object?>;
  Map<String, dynamic>? option;
  for (final member in members) {
    if (member is Map<String, dynamic> &&
        member['option_key'] == day.optionKey) {
      option = member;
      break;
    }
  }
  if (option == null) {
    throw const ScheduleSourceException(
      'Офіційний сервіс поки не надав графік на вибраний день.',
    );
  }

  final path = option['value'];
  if (path is! String || path.isEmpty) {
    throw ScheduleSourceException(
      day == ScheduleDay.today
          ? 'Графік на сьогодні ще не опублікований.'
          : 'Графік на завтра ще не опублікований.',
    );
  }
  if (!path.startsWith('/media/')) {
    throw const ScheduleSourceException(
      'Офіційний сервіс надіслав некоректне посилання на графік.',
    );
  }

  final imageUri = Uri.https(_apiHost, path);
  final dateValue = option['date'];
  final updatedAt = dateValue is String
      ? DateTime.tryParse(dateValue)?.toLocal()
      : null;
  return ScheduleImageMetadata(imageUri: imageUri, updatedAt: updatedAt);
}

Future<OfficialScheduleImage> fetchOfficialScheduleImage({
  ScheduleDay day = ScheduleDay.today,
}) async {
  final optionsUri = Uri.https(_apiHost, '/api/options', {
    'option_key': day.optionKey,
  });
  final optionsResponse = await http
      .get(
        optionsUri,
        headers: const {
          'Cache-Control': 'no-cache, no-store, max-age=0',
          'Pragma': 'no-cache',
        },
      )
      .timeout(const Duration(seconds: 20));
  if (optionsResponse.statusCode != 200) {
    throw ScheduleSourceException(
      'Офіційний сервіс повернув помилку HTTP ${optionsResponse.statusCode}.',
    );
  }

  Object? payload;
  try {
    payload = jsonDecode(utf8.decode(optionsResponse.bodyBytes));
  } on FormatException {
    throw const ScheduleSourceException(
      'Не вдалося прочитати відповідь офіційного сервісу.',
    );
  }
  final metadata = parseScheduleImageMetadata(payload, day: day);

  final imageResponse = await http
      .get(
        metadata.imageUri,
        headers: const {
          'Cache-Control': 'no-cache, no-store, max-age=0',
          'Pragma': 'no-cache',
        },
      )
      .timeout(const Duration(seconds: 20));
  if (imageResponse.statusCode != 200) {
    throw ScheduleSourceException(
      'Не вдалося завантажити зображення графіка '
      '(HTTP ${imageResponse.statusCode}).',
    );
  }
  if (imageResponse.bodyBytes.isEmpty ||
      !(imageResponse.headers['content-type']?.startsWith('image/') ?? false)) {
    throw const ScheduleSourceException(
      'Офіційний сервіс не надіслав зображення графіка.',
    );
  }

  return OfficialScheduleImage(
    imageBytes: imageResponse.bodyBytes,
    updatedAt: metadata.updatedAt,
    fetchedAt: DateTime.now(),
    scheduleDate: day.dateFor(),
    day: day,
  );
}
