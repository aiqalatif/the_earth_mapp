// lib/services/google_maps_service.dart

class GoogleMapsService {
  static const String apiKey = 'AIzaSyCA09xceGyxg2PFDnJZrmbgbDdbgVzxoWM';

  /// Returns a Google Street View Static API image URL for given coordinates
  static String getStreetViewUrl({
    required double latitude,
    required double longitude,
    int width = 800,
    int height = 500,
    int heading = 90,
    int pitch = 0,
    int fov = 90,
  }) {
    return 'https://maps.googleapis.com/maps/api/streetview'
        '?size=${width}x$height'
        '&location=$latitude,$longitude'
        '&heading=$heading'
        '&pitch=$pitch'
        '&fov=$fov'
        '&key=$apiKey';
  }

  /// Returns a Google Street View Static API image URL by location name
  static String getStreetViewByLocation({
    required String locationName,
    int width = 800,
    int height = 500,
    int heading = 90,
    int pitch = 0,
    int fov = 90,
  }) {
    final encoded = Uri.encodeComponent(locationName);
    return 'https://maps.googleapis.com/maps/api/streetview'
        '?size=${width}x$height'
        '&location=$encoded'
        '&heading=$heading'
        '&pitch=$pitch'
        '&fov=$fov'
        '&key=$apiKey';
  }

  /// Returns a Google Maps Static Satellite image URL
  static String getSatelliteMapUrl({
    required double latitude,
    required double longitude,
    int zoom = 15,
    int width = 800,
    int height = 500,
  }) {
    return 'https://maps.googleapis.com/maps/api/staticmap'
        '?center=$latitude,$longitude'
        '&zoom=$zoom'
        '&size=${width}x$height'
        '&maptype=satellite'
        '&key=$apiKey';
  }
}
