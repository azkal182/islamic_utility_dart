/// UTC boundaries of one civil day at the observation location.
///
/// The interval is inclusive at [start] and exclusive at [end]. Obtain both
/// boundaries from the location's time zone for each civil date; a fixed
/// offset is insufficient when a daylight-saving transition occurs.
class CivilDayWindow {
  CivilDayWindow({required this.start, required this.end}) {
    if (!start.isUtc || !end.isUtc || !end.isAfter(start)) {
      throw ArgumentError(
        'Civil-day boundaries must be UTC and end after start.',
      );
    }
  }

  final DateTime start;
  final DateTime end;
}

/// Maps a UTC-midnight date label to that civil day's UTC boundaries.
typedef CivilDayWindowProvider = CivilDayWindow Function(DateTime civilDate);
