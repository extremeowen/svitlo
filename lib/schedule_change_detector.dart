import 'package:flutter/foundation.dart';
import 'package:svitlo/schedule_image_repository.dart';

bool didOfficialScheduleChange(
  OfficialScheduleImage? previous,
  OfficialScheduleImage current,
) {
  if (previous == null ||
      previous.isFromCache ||
      current.isFromCache ||
      previous.day != current.day) {
    return false;
  }

  final previousDate = previous.scheduleDate ?? previous.day.dateFor();
  final currentDate = current.scheduleDate ?? current.day.dateFor();
  if (!_sameDate(previousDate, currentDate)) return false;

  return !listEquals(previous.imageBytes, current.imageBytes);
}

bool _sameDate(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;
