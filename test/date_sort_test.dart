import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/utils/date_sort.dart';

void main() {
  test(
    'sorts dated records in both directions and keeps missing dates last',
    () {
      final records = [
        (code: 'older', date: DateTime(2026, 12, 4)),
        (code: 'newer', date: DateTime(2026, 12, 6)),
        (code: 'undated', date: null),
      ];

      expect(
        sortByDate(
          records,
          dateOf: (record) => record.date,
          newestFirst: true,
        ).map((record) => record.code),
        ['newer', 'older', 'undated'],
      );
      expect(
        sortByDate(
          records,
          dateOf: (record) => record.date,
          newestFirst: false,
        ).map((record) => record.code),
        ['older', 'newer', 'undated'],
      );
    },
  );
}
