import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/queue_lookup_repository.dart';

void main() {
  const response = '''
    <table>
      <tr>
        <td>Район</td><td>Нас. пункт</td><td>Вулиця</td><td>Будинок</td>
        <td>Черга у ГПВ</td><td>Черга у ГАВ</td>
      </tr>
      <tr>
        <td>Луцький</td><td>Великий Омеляник</td><td>Лесі Українки</td>
        <td>1, 1-А, 2, 26</td><td>6.1</td><td>Не залучено</td>
      </tr>
    </table>
  ''';

  test('parses GPV queue and house list from official results', () {
    final records = parseQueueLookupResponse(response);

    expect(records, hasLength(1));
    expect(records.single.locality, 'Великий Омеляник');
    expect(records.single.gpvQueue, '6.1');
    expect(records.single.gavQueue, 'Не залучено');
  });

  test('matches the entered house against the official house list', () {
    final record = parseQueueLookupResponse(response).single;

    expect(record.houseNumbers, ['1', '1-А', '2', '26']);
    expect(record.matchesHouse('1'), isTrue);
    expect(record.matchesHouse('1‑А'), isTrue);
    expect(record.matchesHouse('26'), isTrue);
    expect(record.matchesHouse('3'), isFalse);
  });

  test('ignores empty entries when building house choices', () {
    const record = QueueAddressRecord(
      locality: 'Луцьк',
      street: 'Лесі Українки',
      houses: '1, ; 2, , 3;',
      gpvQueue: '1.1',
      gavQueue: 'Не залучено',
    );

    expect(record.houseNumbers, ['1', '2', '3']);
  });

  test('returns no records when the response has no queue table', () {
    expect(
      parseQueueLookupResponse('<html><body>Нічого не знайдено</body></html>'),
      isEmpty,
    );
  });
}
