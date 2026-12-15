const expiryWarningDays = [30, 7];

int expiryDaysLeft(DateTime expiry, DateTime today) =>
    DateTime.utc(expiry.year, expiry.month, expiry.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;

typedef ExpiryReminder = ({int id, DateTime at, int days, int count});

List<ExpiryReminder> planExpiryReminders(
  Iterable<DateTime> expiries,
  DateTime now,
) {
  final groups = <(DateTime, int), int>{};
  for (final expiry in expiries) {
    for (final days in expiryWarningDays) {
      final at = DateTime(expiry.year, expiry.month, expiry.day - days, 9);
      if (!at.isAfter(now)) continue;
      groups.update((at, days), (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final reminders = [
    for (final MapEntry(key: (at, days), value: count) in groups.entries)
      (
        id: (at.year * 10000 + at.month * 100 + at.day) * 10 +
            (days == 7 ? 7 : 3),
        at: at,
        days: days,
        count: count,
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return reminders;
}
