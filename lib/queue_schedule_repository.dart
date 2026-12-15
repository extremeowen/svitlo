import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:svitlo/schedule_image_repository.dart';

const int officialScheduleImageWidth = 1750;
const int officialScheduleImageHeight = 2250;
const int officialScheduleRowHeight = 60;
const int officialScheduleRowFillHeight = 57;
const int officialScheduleLeftInset = 14;
const int officialScheduleFirstSectionTop = 420;
const int officialScheduleSecondSectionTop = 1311;
const int _cellsPerHalfDay = 24;
const int _cellDurationMinutes = 30;

bool supportsQueueScheduleImage(Uint8List bytes) {
  const pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length < 24) return false;
  for (var i = 0; i < pngSignature.length; i++) {
    if (bytes[i] != pngSignature[i]) return false;
  }
  final header = ByteData.sublistView(bytes);
  return header.getUint32(16) == officialScheduleImageWidth &&
      header.getUint32(20) == officialScheduleImageHeight;
}

enum PowerAvailability { available, outage }

class QueuePowerInterval {
  const QueuePowerInterval({
    required this.startMinute,
    required this.endMinute,
    required this.availability,
  });

  final int startMinute;
  final int endMinute;
  final PowerAvailability availability;

  int get durationMinutes => endMinute - startMinute;
}

List<QueuePowerInterval> remainingQueuePowerIntervals(
  List<QueuePowerInterval> intervals,
  int currentMinute,
) => intervals
    .where((interval) => interval.endMinute > currentMinute)
    .toList(growable: false);

Future<List<QueuePowerInterval>> readQueuePowerIntervals(
  Uint8List imageBytes,
  String queue,
) async {
  final codec = await ui.instantiateImageCodec(imageBytes);
  try {
    final frame = await codec.getNextFrame();
    try {
      final image = frame.image;
      final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (pixels == null) {
        throw const ScheduleSourceException(
          'Не вдалося прочитати комірки офіційного графіка.',
        );
      }
      return parseQueuePowerIntervalsFromPixels(
        pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
        width: image.width,
        height: image.height,
        queue: queue,
      );
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

List<QueuePowerInterval> parseQueuePowerIntervalsFromPixels(
  Uint8List pixels, {
  required int width,
  required int height,
  required String queue,
}) {
  if (width != officialScheduleImageWidth ||
      height != officialScheduleImageHeight ||
      pixels.length < width * height * 4) {
    throw const ScheduleSourceException(
      'Формат офіційного графіка змінився; інтервали не вдалося визначити.',
    );
  }

  final match = RegExp(r'^([1-6])\.([1-2])$').firstMatch(queue);
  if (match == null) {
    throw const ScheduleSourceException('Виберіть коректну чергу ГПВ.');
  }
  final group = int.parse(match.group(1)!);
  final subsection = int.parse(match.group(2)!);
  final row = (group - 1) * 2 + subsection - 1;
  final statuses = <PowerAvailability>[];

  for (var index = 0; index < _cellsPerHalfDay * 2; index++) {
    final halfDayIndex = index ~/ _cellsPerHalfDay;
    final cellIndex = index % _cellsPerHalfDay;
    final x = 207 + cellIndex * 65;
    final sectionTop = halfDayIndex == 0
        ? officialScheduleFirstSectionTop
        : officialScheduleSecondSectionTop;
    final y = sectionTop + row * officialScheduleRowHeight + 30;
    final offset = (y * width + x) * 4;
    final red = pixels[offset];
    final green = pixels[offset + 1];
    final blue = pixels[offset + 2];

    if (_matchesColor(red, green, blue, 185, 200, 215)) {
      statuses.add(PowerAvailability.available);
    } else if (_matchesColor(red, green, blue, 68, 110, 155)) {
      statuses.add(PowerAvailability.outage);
    } else {
      throw const ScheduleSourceException(
        'Не вдалося прочитати кольори комірок офіційного графіка.',
      );
    }
  }

  return _mergeStatuses(statuses);
}

bool _matchesColor(
  int red,
  int green,
  int blue,
  int expectedRed,
  int expectedGreen,
  int expectedBlue,
) =>
    (red - expectedRed).abs() <= 16 &&
    (green - expectedGreen).abs() <= 16 &&
    (blue - expectedBlue).abs() <= 16;

List<QueuePowerInterval> _mergeStatuses(List<PowerAvailability> statuses) {
  if (statuses.isEmpty) return const [];

  final intervals = <QueuePowerInterval>[];
  var currentStatus = statuses.first;
  var startMinute = 0;
  for (var i = 1; i <= statuses.length; i++) {
    if (i < statuses.length && statuses[i] == currentStatus) continue;

    final endMinute = i * _cellDurationMinutes;
    intervals.add(
      QueuePowerInterval(
        startMinute: startMinute,
        endMinute: endMinute,
        availability: currentStatus,
      ),
    );
    if (i < statuses.length) {
      currentStatus = statuses[i];
      startMinute = endMinute;
    }
  }
  return intervals;
}
