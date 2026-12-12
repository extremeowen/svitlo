import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/app_localization.dart';

void main() {
  test('translates app text and dynamic schedule values', () {
    expect(
      localizeAppText('Офіційний графік змінився: завтра о 09:00', 'en'),
      'Official schedule changed: tomorrow at 09:00',
    );
    expect(localizeAppText('Черга 4.2', 'en'), 'Queue 4.2');
    expect(
      localizeAppText(
        'Локальне сповіщення за 5 хв до запланованої зміни.',
        'en',
      ),
      'A local alert 5 minutes before a scheduled change.',
    );
  });

  test('keeps Ukrainian text unchanged and translates widget labels', () {
    expect(localizeAppText('Черга 4.2', 'uk'), 'Черга 4.2');
    expect(
      localizeAppText('ГПВ 4.2  ·  ГАВ Не залучено', 'en'),
      'GPV 4.2  ·  GAV Not involved',
    );
  });
}
