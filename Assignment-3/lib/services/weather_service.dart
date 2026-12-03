import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/weather.dart';

enum WeatherErrorKind { network, notFound, location, api, other }

class WeatherException implements Exception {
  final String message;
  final WeatherErrorKind kind;
  const WeatherException(this.message, this.kind);

  @override
  String toString() => message;
}

class WeatherService {
  final http.Client _client;
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, dynamic>> _get(
      String endpoint, Map<String, String> params) async {
    if (AppConfig.apiKey.isEmpty) {
      throw const WeatherException(
          'Set OPENWEATHER_API_KEY with --dart-define to load live weather.',
          WeatherErrorKind.api);
    }

    final uri = Uri.parse('${AppConfig.baseUrl}/$endpoint').replace(
      queryParameters: {
        ...params,
        'appid': AppConfig.apiKey,
        'units': 'metric',
      },
    );

    http.Response res;
    try {
      res = await _client.get(uri).timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw const WeatherException(
          'The request timed out. Check your internet connection and try again.',
          WeatherErrorKind.network);
    } on http.ClientException {
      throw const WeatherException(
          'No internet connection. Please check your network and try again.',
          WeatherErrorKind.network);
    } catch (_) {
      throw const WeatherException(
          'No internet connection. Please check your network and try again.',
          WeatherErrorKind.network);
    }

    switch (res.statusCode) {
      case 200:
        return jsonDecode(res.body) as Map<String, dynamic>;
      case 404:
        throw const WeatherException(
            'City not found. Please check the spelling and try again.',
            WeatherErrorKind.notFound);
      case 401:
        throw const WeatherException(
            'Invalid API key. New keys can take up to 2 hours to activate.',
            WeatherErrorKind.api);
      case 429:
        throw const WeatherException(
            'Too many requests. Please wait a moment and try again.',
            WeatherErrorKind.api);
      default:
        throw WeatherException(
            'Something went wrong (error ${res.statusCode}). Please try again.',
            WeatherErrorKind.other);
    }
  }

  Future<Weather> byCity(String city) async {
    final json = await _get('weather', {'q': city.trim()});
    return Weather.fromJson(json);
  }

  Future<Weather> byCoords(double lat, double lon) async {
    final json = await _get('weather', {'lat': '$lat', 'lon': '$lon'});
    return Weather.fromJson(json);
  }

  Future<List<ForecastEntry>> forecast(double lat, double lon) async {
    final json = await _get('forecast', {'lat': '$lat', 'lon': '$lon'});
    final tz = ((json['city'] as Map<String, dynamic>?)?['timezone'] as num?)
            ?.toInt() ??
        0;
    final list = (json['list'] as List).cast<Map<String, dynamic>>();
    return list.map((e) => ForecastEntry.fromJson(e, tz)).toList();
  }
}

class LocationService {
  Future<Position> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const WeatherException(
          'Location services are turned off. Showing a saved city instead.',
          WeatherErrorKind.location);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const WeatherException(
          'Location permission denied. Search for a city instead.',
          WeatherErrorKind.location);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const WeatherException(
          'Location permission is permanently denied. Enable it in settings.',
          WeatherErrorKind.location);
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      throw const WeatherException(
          'Could not determine your location. Search for a city instead.',
          WeatherErrorKind.location);
    }
  }
}
