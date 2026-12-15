import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/queue_schedule_repository.dart';
import 'package:svitlo/schedule_image_repository.dart';

void main() {
  test('merges half-hour cells into outage intervals', () {
    const width = 1750;
    const height = 2250;
    final pixels = Uint8List(width * height * 4);

    for (var index = 0; index < 48; index++) {
      final isOutage = index >= 35 && index < 40;
      final color = isOutage ? [68, 110, 155] : [185, 200, 215];
      final halfDayIndex = index ~/ 24;
      final cellIndex = index % 24;
      final x = 207 + cellIndex * 65;
      final y = (halfDayIndex == 0 ? 420 : 1311) + 30;
      final offset = (y * width + x) * 4;
      pixels.setRange(offset, offset + 3, color);
      pixels[offset + 3] = 255;
    }

    final intervals = parseQueuePowerIntervalsFromPixels(
      pixels,
      width: width,
      height: height,
      queue: '1.1',
    );

    expect(intervals, hasLength(3));
    expect(intervals[0].startMinute, 0);
    expect(intervals[0].endMinute, 1050);
    expect(intervals[0].availability, PowerAvailability.available);
    expect(intervals[1].startMinute, 1050);
    expect(intervals[1].endMinute, 1200);
    expect(intervals[1].availability, PowerAvailability.outage);
    expect(intervals[2].startMinute, 1200);
    expect(intervals[2].endMinute, 1440);
    expect(intervals[2].availability, PowerAvailability.available);
  });

  test('rejects unknown cell colors instead of guessing', () {
    final pixels = Uint8List(1750 * 2250 * 4);

    expect(
      () => parseQueuePowerIntervalsFromPixels(
        pixels,
        width: 1750,
        height: 2250,
        queue: '1.1',
      ),
      throwsA(isA<ScheduleSourceException>()),
    );
  });

  test(
    'removes completed intervals while keeping the current and upcoming ones',
    () {
      const intervals = [
        QueuePowerInterval(
          startMinute: 0,
          endMinute: 420,
          availability: PowerAvailability.available,
        ),
        QueuePowerInterval(
          startMinute: 420,
          endMinute: 600,
          availability: PowerAvailability.outage,
        ),
        QueuePowerInterval(
          startMinute: 600,
          endMinute: 1440,
          availability: PowerAvailability.available,
        ),
      ];

      final visible = remainingQueuePowerIntervals(intervals, 500);

      expect(visible, hasLength(2));
      expect(visible.first.startMinute, 420);
      expect(visible.last.startMinute, 600);
      expect(remainingQueuePowerIntervals(intervals, 1440), isEmpty);
    },
  );
}
