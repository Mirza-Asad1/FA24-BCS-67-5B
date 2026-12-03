class Weather {
  final String city;
  final String country;
  final String condition;
  final String description;
  final String icon;
  final int conditionId;
  final double temp; // °C
  final double feelsLike;
  final double tempMin;
  final double tempMax;
  final double windSpeed; // m/s
  final int humidity;
  final int pressure;
  final int visibility; // metres
  final int clouds;
  final int timezone; // seconds from UTC
  final double lat;
  final double lon;
  final DateTime time; // city-local wall clock
  final DateTime sunrise;
  final DateTime sunset;

  const Weather({
    required this.city,
    required this.country,
    required this.condition,
    required this.description,
    required this.icon,
    required this.conditionId,
    required this.temp,
    required this.feelsLike,
    required this.tempMin,
    required this.tempMax,
    required this.windSpeed,
    required this.humidity,
    required this.pressure,
    required this.visibility,
    required this.clouds,
    required this.timezone,
    required this.lat,
    required this.lon,
    required this.time,
    required this.sunrise,
    required this.sunset,
  });

  bool get isNight => icon.endsWith('n');
  String get iconUrl => 'https://openweathermap.org/img/wn/$icon@4x.png';

  static DateTime _local(int unix, int tz) =>
      DateTime.fromMillisecondsSinceEpoch(unix * 1000, isUtc: true)
          .add(Duration(seconds: tz));

  factory Weather.fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => (v as num?)?.toDouble() ?? 0;
    int i(dynamic v) => (v as num?)?.toInt() ?? 0;

    final w = (j['weather'] as List).first as Map<String, dynamic>;
    final m = (j['main'] as Map<String, dynamic>?) ?? {};
    final wind = (j['wind'] as Map<String, dynamic>?) ?? {};
    final sys = (j['sys'] as Map<String, dynamic>?) ?? {};
    final coord = (j['coord'] as Map<String, dynamic>?) ?? {};
    final clouds = (j['clouds'] as Map<String, dynamic>?) ?? {};
    final tz = i(j['timezone']);

    return Weather(
      city: (j['name'] as String?) ?? 'Unknown',
      country: (sys['country'] as String?) ?? '',
      condition: (w['main'] as String?) ?? '',
      description: (w['description'] as String?) ?? '',
      icon: (w['icon'] as String?) ?? '01d',
      conditionId: i(w['id']),
      temp: d(m['temp']),
      feelsLike: d(m['feels_like']),
      tempMin: d(m['temp_min']),
      tempMax: d(m['temp_max']),
      windSpeed: d(wind['speed']),
      humidity: i(m['humidity']),
      pressure: i(m['pressure']),
      visibility: i(j['visibility']),
      clouds: i(clouds['all']),
      timezone: tz,
      lat: d(coord['lat']),
      lon: d(coord['lon']),
      time: _local(i(j['dt']), tz),
      sunrise: _local(i(sys['sunrise']), tz),
      sunset: _local(i(sys['sunset']), tz),
    );
  }
}

class ForecastEntry {
  final DateTime time; // city-local wall clock
  final double temp;
  final double tempMin;
  final double tempMax;
  final String icon;
  final String condition;
  final double pop; // probability of precipitation 0..1

  const ForecastEntry({
    required this.time,
    required this.temp,
    required this.tempMin,
    required this.tempMax,
    required this.icon,
    required this.condition,
    required this.pop,
  });

  String get iconUrl => 'https://openweathermap.org/img/wn/$icon@2x.png';

  factory ForecastEntry.fromJson(Map<String, dynamic> j, int tz) {
    double d(dynamic v) => (v as num?)?.toDouble() ?? 0;
    final w = (j['weather'] as List).first as Map<String, dynamic>;
    final m = (j['main'] as Map<String, dynamic>?) ?? {};
    final unix = (j['dt'] as num).toInt();
    return ForecastEntry(
      time: DateTime.fromMillisecondsSinceEpoch(unix * 1000, isUtc: true)
          .add(Duration(seconds: tz)),
      temp: d(m['temp']),
      tempMin: d(m['temp_min']),
      tempMax: d(m['temp_max']),
      icon: (w['icon'] as String?) ?? '01d',
      condition: (w['main'] as String?) ?? '',
      pop: d(j['pop']),
    );
  }
}
