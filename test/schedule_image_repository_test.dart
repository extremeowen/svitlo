import 'package:flutter_test/flutter_test.dart';
import 'package:svitlo/schedule_image_repository.dart';

void main() {
  group('parseScheduleImageMetadata', () {
    test('reads the official graph image and update timestamp', () {
      final metadata = parseScheduleImageMetadata({
        'hydra:member': [
          {
            'option_key': 'pw_gpv_image_today',
            'value': '/media/2026/12/gpv.png',
            'date': '2026-12-12T17:05:37+00:00',
          },
        ],
      });

      expect(
        metadata.imageUri,
        Uri.https('api-voe-poweron.inneti.net', '/media/2026/12/gpv.png'),
      );
      expect(
        metadata.updatedAt,
        DateTime.parse('2026-12-12T17:05:37Z').toLocal(),
      );
    });

    test('reports when the official graph has not been published', () {
      expect(
        () => parseScheduleImageMetadata({
          'hydra:member': [
            {'option_key': 'pw_gpv_image_today', 'value': ''},
          ],
        }),
        throwsA(isA<ScheduleSourceException>()),
      );
    });

    test('reads tomorrow graph metadata using its own official option', () {
      final metadata = parseScheduleImageMetadata({
        'hydra:member': [
          {
            'option_key': 'pw_gpv_image_tomorrow',
            'value': '/media/2026/12/gpv-tomorrow.png',
            'date': '2026-12-12T17:05:37+00:00',
          },
        ],
      }, day: ScheduleDay.tomorrow);

      expect(
        metadata.imageUri,
        Uri.https(
          'api-voe-poweron.inneti.net',
          '/media/2026/12/gpv-tomorrow.png',
        ),
      );
    });

    test('explains that tomorrow schedule is not published yet', () {
      expect(
        () => parseScheduleImageMetadata({
          'hydra:member': [
            {'option_key': 'pw_gpv_image_tomorrow', 'value': ''},
          ],
        }, day: ScheduleDay.tomorrow),
        throwsA(
          isA<ScheduleSourceException>().having(
            (error) => error.message,
            'message',
            'Графік на завтра ще не опублікований.',
          ),
        ),
      );
    });

    test('rejects malformed or untrusted image paths', () {
      expect(
        () => parseScheduleImageMetadata({'hydra:member': []}),
        throwsA(isA<ScheduleSourceException>()),
      );
      expect(
        () => parseScheduleImageMetadata({
          'hydra:member': [
            {
              'option_key': 'pw_gpv_image_today',
              'value': 'https://example.com/fake.png',
            },
          ],
        }),
        throwsA(isA<ScheduleSourceException>()),
      );
    });
  });
}
