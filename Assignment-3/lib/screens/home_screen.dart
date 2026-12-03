import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/weather.dart';
import '../services/weather_service.dart';
import '../widgets/glass_card.dart';

enum ViewState { loading, loaded, error }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _service = WeatherService();
  final _location = LocationService();
  final _controller = TextEditingController();
  final _focus = FocusNode();

  SharedPreferences? _prefs;
  ViewState _state = ViewState.loading;
  Weather? _weather;
  List<ForecastEntry> _forecast = [];
  WeatherException? _error;
  bool _fahrenheit = false;
  bool _usingLocation = false;
  Future<void> Function()? _retry;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    _fahrenheit = _prefs?.getBool('fahrenheit') ?? false;
    await _loadByLocation();
  }

  // ───────────────────────── data loading ─────────────────────────

  Future<void> _load(Future<Weather> Function() fetch,
      {bool silent = false}) async {
    if (!silent) setState(() => _state = ViewState.loading);
    try {
      final w = await fetch();
      var f = <ForecastEntry>[];
      try {
        f = await _service.forecast(w.lat, w.lon);
      } catch (_) {
        // Forecast is optional; still show current weather.
      }
      if (!mounted) return;
      setState(() {
        _weather = w;
        _forecast = f;
        _state = ViewState.loaded;
      });
      _prefs?.setString('city', w.city);
    } on WeatherException catch (e) {
      if (!mounted) return;
      if (silent && _weather != null) {
        _snack(e.message);
        return;
      }
      setState(() {
        _error = e;
        _state = ViewState.error;
      });
    }
  }

  Future<void> _loadByLocation({bool silent = false}) async {
    _retry = () => _loadByLocation();
    if (!silent) setState(() => _state = ViewState.loading);
    try {
      final pos = await _location.currentPosition();
      _usingLocation = true;
      await _load(() => _service.byCoords(pos.latitude, pos.longitude),
          silent: true);
    } on WeatherException catch (e) {
      if (!mounted) return;
      _usingLocation = false;
      _snack(e.message);
      if (_weather == null) {
        final saved = _prefs?.getString('city') ?? 'London';
        await _load(() => _service.byCity(saved), silent: true);
      } else {
        setState(() => _state = ViewState.loaded);
      }
    }
  }

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    _usingLocation = false;
    _retry = () => _search(q);
    await _load(() => _service.byCity(q));
  }

  Future<void> _refresh() async {
    if (_usingLocation || _weather == null) {
      return _loadByLocation(silent: _weather != null);
    }
    return _load(() => _service.byCity(_weather!.city), silent: true);
  }

  void _toggleUnit() {
    setState(() => _fahrenheit = !_fahrenheit);
    _prefs?.setBool('fahrenheit', _fahrenheit);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ));
  }

  // ───────────────────────── helpers ─────────────────────────

  String _t(double c) => '${(_fahrenheit ? c * 9 / 5 + 32 : c).round()}°';

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  TextStyle _ts(double size,
          {FontWeight weight = FontWeight.w400, int alpha = 255}) =>
      GoogleFonts.poppins(
        fontSize: size,
        fontWeight: weight,
        color: Colors.white.withAlpha(alpha),
      );

  List<Color> _gradient(Weather? w) {
    if (w == null) {
      return const [Color(0xFF2193B0), Color(0xFF3A7BD5), Color(0xFF6DD5ED)];
    }
    if (w.isNight) {
      return const [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)];
    }
    final id = w.conditionId;
    if (id >= 200 && id < 300) {
      return const [Color(0xFF2B1055), Color(0xFF4B4E8F), Color(0xFF7597DE)];
    }
    if (id >= 300 && id < 600) {
      return const [Color(0xFF373B44), Color(0xFF3A6FA8), Color(0xFF4286F4)];
    }
    if (id >= 600 && id < 700) {
      return const [Color(0xFF6A85B6), Color(0xFF83A4D4), Color(0xFFB6FBFF)];
    }
    if (id >= 700 && id < 800) {
      return const [Color(0xFF485563), Color(0xFF606C88), Color(0xFF8E9EAB)];
    }
    if (id == 800) {
      return const [Color(0xFF1E88E5), Color(0xFF42A5F5), Color(0xFFFFB74D)];
    }
    return const [Color(0xFF304F8F), Color(0xFF4B6CB7), Color(0xFF8FA9D8)];
  }

  List<_Day> _daily() {
    final map = <String, List<ForecastEntry>>{};
    for (final e in _forecast) {
      map.putIfAbsent(DateFormat('yyyy-MM-dd').format(e.time), () => []).add(e);
    }
    final days = <_Day>[];
    var index = 0;
    for (final entry in map.entries.take(5)) {
      final list = entry.value;
      final noon = list.reduce((a, b) =>
          (a.time.hour - 12).abs() <= (b.time.hour - 12).abs() ? a : b);
      days.add(_Day(
        label:
            index == 0 ? 'Today' : DateFormat('EEEE').format(list.first.time),
        icon: noon.icon.replaceAll('n', 'd'),
        condition: noon.condition,
        min: list.map((e) => e.tempMin).reduce(math.min),
        max: list.map((e) => e.tempMax).reduce(math.max),
      ));
      index++;
    }
    return days;
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = _gradient(_weather);
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 900),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -90, right: -70, child: _blob(300, Colors.white)),
            Positioned(
                bottom: 100, left: -100, child: _blob(320, Colors.cyanAccent)),
            SafeArea(
              child: RefreshIndicator(
                onRefresh: _refresh,
                color: colors.last,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _header(),
                    const SizedBox(height: 16),
                    _searchBar(),
                    const SizedBox(height: 20),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      child: KeyedSubtree(
                        key: ValueKey('${_state.name}-${_weather?.city}'),
                        child: _content(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color c) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [c.withAlpha(110), c.withAlpha(0)],
            ),
          ),
        ),
      );

  Widget _header() {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(
            'assets/branding/app_icon.png',
            width: 30,
            height: 30,
          ),
        ),
        const SizedBox(width: 10),
        Text('Nova Weather', style: _ts(22, weight: FontWeight.w600)),
        const Spacer(),
        GestureDetector(
          onTap: _toggleUnit,
          child: GlassCard(
            radius: 20,
            blur: 12,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(_fahrenheit ? '°F' : '°C',
                style: _ts(15, weight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _searchBar() {
    return GlassCard(
      radius: 30,
      padding: const EdgeInsets.fromLTRB(20, 2, 6, 2),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              cursorColor: Colors.white,
              style: _ts(15),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Search city...',
                hintStyle: _ts(15, alpha: 150),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded, color: Colors.white),
            onPressed: () => _search(_controller.text),
          ),
          IconButton(
            tooltip: 'Use my location',
            icon: const Icon(Icons.my_location_rounded, color: Colors.white),
            onPressed: () {
              _focus.unfocus();
              _controller.clear();
              _loadByLocation();
            },
          ),
        ],
      ),
    );
  }

  Widget _content() {
    switch (_state) {
      case ViewState.loading:
        return _loadingCard();
      case ViewState.error:
        return _errorCard();
      case ViewState.loaded:
        return _weatherView(_weather!);
    }
  }

  Widget _loadingCard() => GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/branding/splash_logo.png',
                  width: 170,
                  height: 295,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 20),
              Text('Fetching the latest weather...',
                  style: _ts(15, alpha: 200)),
            ],
          ),
        ),
      );

  Widget _errorCard() {
    final e = _error;
    IconData icon;
    switch (e?.kind) {
      case WeatherErrorKind.network:
        icon = Icons.wifi_off_rounded;
        break;
      case WeatherErrorKind.notFound:
        icon = Icons.search_off_rounded;
        break;
      case WeatherErrorKind.location:
        icon = Icons.location_off_rounded;
        break;
      default:
        icon = Icons.error_outline_rounded;
    }
    return GlassCard(
      padding: const EdgeInsets.all(28),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Icon(icon, size: 64, color: Colors.white),
            const SizedBox(height: 16),
            Text(e?.message ?? 'Something went wrong.',
                textAlign: TextAlign.center, style: _ts(16)),
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: () => _retry?.call(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weatherView(Weather w) {
    final wind = _fahrenheit
        ? '${(w.windSpeed * 2.237).round()} mph'
        : '${(w.windSpeed * 3.6).round()} km/h';
    final tiles = <_Tile>[
      _Tile(Icons.thermostat_rounded, 'Feels like', _t(w.feelsLike)),
      _Tile(Icons.water_drop_rounded, 'Humidity', '${w.humidity}%'),
      _Tile(Icons.air_rounded, 'Wind', wind),
      _Tile(Icons.speed_rounded, 'Pressure', '${w.pressure} hPa'),
      _Tile(Icons.visibility_rounded, 'Visibility',
          '${(w.visibility / 1000).toStringAsFixed(1)} km'),
      _Tile(Icons.cloud_rounded, 'Cloudiness', '${w.clouds}%'),
      _Tile(Icons.wb_sunny_rounded, 'Sunrise',
          DateFormat('h:mm a').format(w.sunrise)),
      _Tile(Icons.nights_stay_rounded, 'Sunset',
          DateFormat('h:mm a').format(w.sunset)),
    ];
    final days = _daily();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _usingLocation
                          ? Icons.my_location_rounded
                          : Icons.location_on_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        w.country.isEmpty ? w.city : '${w.city}, ${w.country}',
                        overflow: TextOverflow.ellipsis,
                        style: _ts(22, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(DateFormat('EEEE, d MMM • h:mm a').format(w.time),
                    style: _ts(13, alpha: 190)),
                const SizedBox(height: 8),
                Image.network(
                  w.iconUrl,
                  width: 150,
                  height: 150,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 150,
                    height: 150,
                    child: Icon(Icons.cloud_rounded,
                        size: 100, color: Colors.white),
                  ),
                ),
                Text(_t(w.temp), style: _ts(84, weight: FontWeight.w200)),
                Text(_cap(w.description),
                    style: _ts(20, weight: FontWeight.w500)),
                const SizedBox(height: 8),
                Text('H: ${_t(w.tempMax)}    L: ${_t(w.tempMin)}',
                    style: _ts(15, alpha: 210)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.75,
          children: tiles.map(_tileCard).toList(),
        ),
        if (_forecast.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Hourly forecast', style: _ts(17, weight: FontWeight.w600)),
          const SizedBox(height: 10),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: math.min(8, _forecast.length),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _hourCard(_forecast[i]),
            ),
          ),
          const SizedBox(height: 24),
          Text('5-day forecast', style: _ts(17, weight: FontWeight.w600)),
          const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(children: days.map(_dayRow).toList()),
          ),
        ],
        const SizedBox(height: 24),
        Center(
          child: Text('Data by OpenWeatherMap • Pull down to refresh',
              style: _ts(12, alpha: 150)),
        ),
      ],
    );
  }

  Widget _tileCard(_Tile t) => GlassCard(
        padding: const EdgeInsets.all(14),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(t.icon, size: 18, color: Colors.white.withAlpha(210)),
                const SizedBox(width: 6),
                Text(t.label, style: _ts(13, alpha: 200)),
              ],
            ),
            Text(t.value, style: _ts(22, weight: FontWeight.w600)),
          ],
        ),
      );

  Widget _hourCard(ForecastEntry e) => SizedBox(
        width: 78,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 10),
          radius: 20,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DateFormat('h a').format(e.time),
                  style: _ts(12, alpha: 210)),
              Image.network(
                e.iconUrl,
                width: 42,
                height: 42,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.cloud_rounded, color: Colors.white),
              ),
              Text(_t(e.temp), style: _ts(16, weight: FontWeight.w600)),
            ],
          ),
        ),
      );

  Widget _dayRow(_Day d) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 95,
              child: Text(d.label, style: _ts(14, weight: FontWeight.w500)),
            ),
            Image.network(
              'https://openweathermap.org/img/wn/${d.icon}.png',
              width: 40,
              height: 40,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.cloud_rounded, color: Colors.white),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(d.condition,
                  overflow: TextOverflow.ellipsis, style: _ts(13, alpha: 190)),
            ),
            Text(_t(d.min), style: _ts(14, alpha: 170)),
            const SizedBox(width: 12),
            Text(_t(d.max), style: _ts(14, weight: FontWeight.w600)),
          ],
        ),
      );
}

class _Tile {
  final IconData icon;
  final String label;
  final String value;
  const _Tile(this.icon, this.label, this.value);
}

class _Day {
  final String label;
  final String icon;
  final String condition;
  final double min;
  final double max;
  const _Day({
    required this.label,
    required this.icon,
    required this.condition,
    required this.min,
    required this.max,
  });
}
