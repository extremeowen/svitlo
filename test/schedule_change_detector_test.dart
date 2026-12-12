import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/schedule_change_detector.dart';
import 'package:svitlo/schedule_image_repository.dart';

void main() {
  final date = DateTime(2026, 12, 12);

  test('detects changed bytes for successive fresh schedules of same day', () {
    final previous = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([1, 2]),
      scheduleDate: date,
    );
    final current = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([1, 3]),
      scheduleDate: date,
    );

    expect(didOfficialScheduleChange(previous, current), isTrue);
  });

  test('ignores cache, first load, and different schedule days', () {
    final fresh = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([1]),
      scheduleDate: date,
    );
    final cached = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([2]),
      scheduleDate: date,
      isFromCache: true,
    );
    final tomorrow = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([2]),
      day: ScheduleDay.tomorrow,
      scheduleDate: date.add(const Duration(days: 1)),
    );

    expect(didOfficialScheduleChange(null, fresh), isFalse);
    expect(didOfficialScheduleChange(fresh, cached), isFalse);
    expect(didOfficialScheduleChange(cached, fresh), isFalse);
    expect(didOfficialScheduleChange(fresh, tomorrow), isFalse);
  });

  test('ignores unchanged image bytes', () {
    final previous = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([1, 2, 3]),
      scheduleDate: date,
    );
    final current = OfficialScheduleImage(
      imageBytes: Uint8List.fromList([1, 2, 3]),
      scheduleDate: date,
    );

    expect(didOfficialScheduleChange(previous, current), isFalse);
  });
}
