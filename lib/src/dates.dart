/// Release dates from the catalog ("2027-12-15").
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime? releaseDate(Map x) {
  final r = x['released'];
  return r is String ? DateTime.tryParse(r) : null;
}

/// Not out yet (and not already here): the "Upcoming" list.
bool isUpcoming(Map x, {DateTime? today}) {
  final d = releaseDate(x);
  final now = today ?? DateTime.now();
  return d != null && d.isAfter(DateTime(now.year, now.month, now.day)) && (x['status'] ?? x['shown']) != 'have';
}

/// "out 15 Dec 2027"; "out tomorrow"; "out in 5 days"
String outOn(DateTime d, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 1) return 'out tomorrow';
  if (days > 1 && days < 14) return 'out in $days days';
  return 'out ${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// soonest first
List<Map> upcoming(List<Map> titles, {DateTime? today}) =>
    titles.where((x) => isUpcoming(x, today: today)).toList()..sort((a, b) => releaseDate(a)!.compareTo(releaseDate(b)!));
