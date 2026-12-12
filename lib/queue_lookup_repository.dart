import 'dart:async';
import 'dart:convert';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

const String officialQueueLookupUrl =
    'https://energy.volyn.ua/spozhyvacham/perervy-u-elektropostachanni/cherga/';

class QueueLookupException implements Exception {
  const QueueLookupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QueueAddressRecord {
  const QueueAddressRecord({
    required this.locality,
    required this.street,
    required this.houses,
    required this.gpvQueue,
    required this.gavQueue,
  });

  final String locality;
  final String street;
  final String houses;
  final String gpvQueue;
  final String gavQueue;

  List<String> get houseNumbers => houses
      .split(RegExp(r'[,;]'))
      .map((house) => house.trim())
      .where((house) => house.isNotEmpty)
      .toList();

  bool matchesHouse(String house) {
    final target = normalizeHouseNumber(house);
    if (target.isEmpty) return false;
    return houseNumbers.any((entry) => normalizeHouseNumber(entry) == target);
  }
}

String normalizeHouseNumber(String value) => value
    .replaceAll('\u00a0', ' ')
    .replaceAll(RegExp(r'[\s\-‐‑‒–—−]+'), '')
    .toUpperCase();

typedef OfficialQueueLookup = Future<List<QueueAddressRecord>> Function({
  required String locality,
  required String street,
});

List<QueueAddressRecord> parseQueueLookupResponse(String responseBody) {
  final document = html_parser.parse(responseBody);
  for (final table in document.querySelectorAll('table')) {
    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) continue;

    final headers = rows.first
        .querySelectorAll('th, td')
        .map((cell) => _cellText(cell.text))
        .toList();
    final localityIndex = _headerIndex(headers, 'Нас. пункт');
    final streetIndex = _headerIndex(headers, 'Вулиця');
    final housesIndex = _headerIndex(headers, 'Будинок');
    final gpvIndex = _headerIndex(headers, 'Черга у ГПВ');
    final gavIndex = _headerIndex(headers, 'Черга у ГАВ');
    if ([
      localityIndex,
      streetIndex,
      housesIndex,
      gpvIndex,
      gavIndex,
    ].any((index) => index < 0)) {
      continue;
    }

    final lastRequiredIndex = [
      localityIndex,
      streetIndex,
      housesIndex,
      gpvIndex,
      gavIndex,
    ].reduce((a, b) => a > b ? a : b);
    final records = <QueueAddressRecord>[];
    for (final row in rows.skip(1)) {
      final cells = row
          .querySelectorAll('th, td')
          .map((cell) => _cellText(cell.text))
          .toList();
      if (cells.length <= lastRequiredIndex) continue;
      records.add(
        QueueAddressRecord(
          locality: cells[localityIndex],
          street: cells[streetIndex],
          houses: cells[housesIndex],
          gpvQueue: cells[gpvIndex],
          gavQueue: cells[gavIndex],
        ),
      );
    }
    return records;
  }
  return const [];
}

Future<List<QueueAddressRecord>> searchOfficialQueue({
  required String locality,
  required String street,
}) async {
  final http.Response response;
  try {
    response = await http
        .post(
          Uri.parse(officialQueueLookupUrl),
          body: {'formCity': locality.trim(), 'formStreet': street.trim()},
        )
        .timeout(const Duration(seconds: 20));
  } on TimeoutException {
    throw const QueueLookupException(
      'Сайт Волиньобленерго не відповів вчасно. Спробуйте ще раз.',
    );
  } on http.ClientException {
    throw const QueueLookupException(
      'Не вдалося з’єднатися із сайтом Волиньобленерго.',
    );
  }
  if (response.statusCode != 200) {
    throw QueueLookupException(
      'Сайт Волиньобленерго повернув помилку HTTP ${response.statusCode}.',
    );
  }

  final String body;
  try {
    body = utf8.decode(response.bodyBytes);
  } on FormatException {
    throw const QueueLookupException(
      'Сайт Волиньобленерго повернув сторінку у невідомому форматі.',
    );
  }
  return parseQueueLookupResponse(body);
}

int _headerIndex(List<String> headers, String expected) {
  return headers.indexWhere(
    (header) => header.toLowerCase() == expected.toLowerCase(),
  );
}

String _cellText(String value) =>
    value.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
