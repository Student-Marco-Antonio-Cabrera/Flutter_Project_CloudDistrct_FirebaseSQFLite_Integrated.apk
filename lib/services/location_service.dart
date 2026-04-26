import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  /// Forward-geocodes an address string to lat/lng.
  /// Returns null if the address cannot be resolved.
  Future<({double lat, double lng})?> forwardGeocodeAddress(String address) async {
    try {
      final locations = await locationFromAddress(address);
      if (locations.isEmpty) return null;
      return (lat: locations.first.latitude, lng: locations.first.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<String?> getCurrentAddress() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null; // 'Location permission denied';
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null; // 'Location permissions permanently denied';
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isEmpty) return null;

      Placemark place = placemarks.first;
      return [
        if (place.street?.isNotEmpty == true) place.street,
        if (place.subLocality?.isNotEmpty == true) place.subLocality, // Barangay
        place.locality, // City
        if (place.administrativeArea?.isNotEmpty == true) place.administrativeArea, // Province
      ].where((part) => part != null && part.isNotEmpty).join(', ');
    } catch (e) {
      return null;
    }
  }
}
 