import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Converts wall-clock dates using an IANA company timezone, not device time.
abstract final class CompanyClock {
  static bool _initialized = false;

  static void initialize() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static String dateAt(DateTime instant, String timeZone) {
    return DateFormat('yyyy-MM-dd').format(dateTimeAt(instant, timeZone));
  }

  static tz.TZDateTime dateTimeAt(DateTime instant, String timeZone) {
    initialize();
    final location = tz.getLocation(timeZone);
    return tz.TZDateTime.from(instant, location);
  }

  static String monthAt(DateTime instant, String timeZone) =>
      dateAt(instant, timeZone).substring(0, 7);
}
