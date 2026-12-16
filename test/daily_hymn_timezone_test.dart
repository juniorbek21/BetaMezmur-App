import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('EAT timezone is available after initialization', () {
    tz_data.initializeTimeZones();

    final locationName = tz.timeZoneDatabase.locations.containsKey('Africa/Addis_Ababa')
        ? 'Africa/Addis_Ababa'
        : 'Africa/Nairobi';
    final location = tz.getLocation(locationName);
    tz.setLocalLocation(location);

    final now = tz.TZDateTime.now(tz.local);

    expect(location.name, locationName);
    expect(now.location.name, locationName);
  });
}
