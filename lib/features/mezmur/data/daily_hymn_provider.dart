import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/content_models.dart';
import '../providers/content_all_hymns_provider.dart';
import 'daily_hymn_reminder_state_provider.dart';

class DailyHymns {
  final HymnItem morningHymn;
  final HymnItem eveningHymn;
  final DateTime date;

  const DailyHymns({
    required this.morningHymn,
    required this.eveningHymn,
    required this.date,
  });

  HymnItem hymnForSlot(DailyHymnSlot slot) {
    return slot == DailyHymnSlot.morning ? morningHymn : eveningHymn;
  }
}

final dailyHymnsProvider = FutureProvider<DailyHymns?>((ref) async {
  final hymns = await ref.watch(contentAllHymnsProvider.future);

  // No daily selection is possible without at least two live hymns.
  if (hymns.length < 2) {
    return null;
  }

  DailyHymnSchedule.ensureTimeZoneInitialized();
  final selectedDate = DailyHymnSchedule.currentLocalCalendarDate();

  final dayNumber = DailyHymnSchedule.dayNumberFor(selectedDate);

  final morningIndex = dayNumber % hymns.length;
  final eveningIndex = (morningIndex + 1) % hymns.length;

  return DailyHymns(
    morningHymn: hymns[morningIndex],
    eveningHymn: hymns[eveningIndex],
    date: selectedDate,
  );
});

DailyHymnSlot? dailyHymnSlotForId(DailyHymns? dailyHymns, String hymnId) {
  if (dailyHymns == null) return null;
  if (dailyHymns.morningHymn.id == hymnId) return DailyHymnSlot.morning;
  if (dailyHymns.eveningHymn.id == hymnId) return DailyHymnSlot.evening;
  return null;
}
