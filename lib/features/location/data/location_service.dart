import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/geo.dart';
import '../domain/gps_filter.dart';

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract interface class LocationService {
  /// [background] keeps updates coming with the screen off (navigation).
  Stream<GpsFix> fixes({bool background = false});
}

class GeolocatorLocationService implements LocationService {
  @override
  Stream<GpsFix> fixes({bool background = false}) async* {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable('Lokasi (GPS) di HP sedang mati.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable('Izin lokasi ditolak.');
    }
    yield* Geolocator.getPositionStream(
      locationSettings: _settings(background),
    ).map((p) => GpsFix(
          point: GeoPoint(p.latitude, p.longitude),
          time: p.timestamp,
          accuracyM: p.accuracy,
          speedMps: p.speed,
          headingDeg: p.heading >= 0 ? p.heading : null,
        ));
  }

  LocationSettings _settings(bool background) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: background
            ? const ForegroundNotificationConfig(
                notificationTitle: 'Offline Navigator',
                notificationText: 'Navigasi sedang berjalan',
                enableWakeLock: true,
              )
            : null,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.automotiveNavigation,
        allowBackgroundLocationUpdates: background,
        showBackgroundLocationIndicator: background,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.best);
  }
}
