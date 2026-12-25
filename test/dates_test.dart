import 'package:flutter_test/flutter_test.dart';
import 'package:serverforge_app/src/dates.dart';
import 'package:serverforge_app/src/screens/container_screen.dart';

void main() {
  final today = DateTime(2026, 12, 25);
  test('upcoming: not out yet, not here, soonest first', () {
    final list = upcoming([
      {'title': 'B', 'released': '2028-07-27', 'status': 'added'},
      {'title': 'A', 'released': '2027-12-15', 'status': 'added'},
      {'title': 'Out', 'released': '2026-12-25', 'status': 'added'},
      {'title': 'Here', 'released': '2027-01-01', 'status': 'have'},
      {'title': 'Undated', 'released': null, 'status': 'added'},
    ], today: today);
    expect(list.map((x) => x['title']), ['A', 'B']);
  });
  test('when, in words', () {
    expect(outOn(DateTime(2026, 12, 26), today: today), 'out tomorrow');
    expect(outOn(DateTime(2027, 1, 1), today: today), 'out in 7 days');
    expect(outOn(DateTime(2027, 12, 15), today: today), 'out 15 Dec 2027');
  });
  test("log lines: docker's timestamp shortened to the time", () {
    expect(shortTime('2026-12-25T09:32:52.625354222Z GET / 200'), '09:32:52 GET / 200');
    expect(shortTime('no timestamp here'), 'no timestamp here');
  });
}
