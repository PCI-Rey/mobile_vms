import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:flutter_visitor_app/core/helper/format_date.dart';

void main() {
  group('Period end sentinel & validation helpers', () {
    test('isInvalidPeriodEnd detects null, 9999, pre-2000, and end before start', () {
      final start = DateTime(2026, 12, 11, 11, 48);

      expect(isInvalidPeriodEnd(null), isTrue);
      expect(isInvalidPeriodEnd(DateTime(9999, 1, 1, 7, 0)), isTrue);
      expect(isInvalidPeriodEnd(DateTime(1970, 1, 1)), isTrue);
      expect(
        isInvalidPeriodEnd(DateTime(2026, 12, 11, 10, 0), start: start),
        isTrue,
      );

      expect(isInvalidPeriodEnd(start, start: start), isFalse);
      expect(
        isInvalidPeriodEnd(DateTime(2026, 12, 11, 16, 48), start: start),
        isFalse,
      );
    });

    test('formatPeriodEnd returns "-" for sentinel or invalid dates and formats valid ones', () {
      final start = DateTime(2026, 12, 11, 11, 48);
      final validEnd = DateTime(2026, 12, 11, 16, 48);

      expect(formatPeriodEnd(DateTime(9999, 1, 1, 7, 0), start: start), '-');
      expect(formatPeriodEnd(DateTime(1970, 1, 1), start: start), '-');
      expect(formatPeriodEnd(null, start: start), '-');
      expect(
        formatPeriodEnd(DateTime(2026, 12, 11, 9, 0), start: start),
        '-',
      );

      expect(
        formatPeriodEnd(validEnd, start: start),
        DateFormat('dd MMMM yyyy, HH:mm').format(validEnd),
      );
      expect(
        formatPeriodEnd(validEnd, pattern: 'HH:mm', start: start),
        DateFormat('HH:mm').format(validEnd),
      );
    });

    test('formatPeriodEndString returns "-" for API 9999 sentinel and earlier-than-start strings', () {
      expect(
        formatPeriodEndString(
          '9999-01-01T00:00:00',
          startStr: '2026-12-11T04:48:00',
        ),
        '-',
      );
      expect(
        formatPeriodEndString(
          '9999-01-01T00:00:00Z',
          startStr: '2026-12-11T04:48:00Z',
        ),
        '-',
      );
      expect(formatPeriodEndString(null), '-');
      expect(formatPeriodEndString('null'), '-');
      expect(formatPeriodEndString(''), '-');
      expect(
        formatPeriodEndString(
          '2026-12-11T03:00:00',
          startStr: '2026-12-11T04:48:00',
        ),
        '-',
      );

      final expectedLocal = parseApiUtcToLocal('2026-12-11T09:48:00')!;
      expect(
        formatPeriodEndString(
          '2026-12-11T09:48:00',
          startStr: '2026-12-11T04:48:00',
        ),
        DateFormat('dd MMMM yyyy, HH:mm').format(expectedLocal),
      );
    });
  });
}
