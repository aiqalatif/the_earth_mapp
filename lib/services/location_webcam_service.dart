import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'google_maps_service.dart';

class LocationWebcamService {
  // Master Camera Database with coordinates, working stream URLs, and fallback Unsplash images
  static final List<Map<String, dynamic>> _masterCameras = [
    {
      'id': '1',
      'name': 'Tokyo Shibuya Crossing Live',
      'latitude': 35.6595,
      'longitude': 139.7004,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: 35.6595, longitude: 139.7004, heading: 210),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1542051841857-5f90071e7989?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 35.6595, longitude: 139.7004),
      'videoUrl': 'https://media.w3.org/2010/05/sintel/trailer_hd.mp4',
      'countryCode': 'JP',
      'countryName': 'Japan',
      'flagEmoji': '🇯🇵',
      'isFavorite': false,
      'category': 'City View',
    },
    {
      'id': '2',
      'name': 'Paris Eiffel Tower View',
      'latitude': 48.8584,
      'longitude': 2.2945,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: 48.8584, longitude: 2.2945, heading: 320),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1502602898657-3e91760cbb34?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 48.8584, longitude: 2.2945),
      'videoUrl': 'https://media.w3.org/2010/05/bunny/trailer.mp4',
      'countryCode': 'FR',
      'countryName': 'France',
      'flagEmoji': '🇫🇷',
      'isFavorite': true,
      'category': 'City View',
    },
    {
      'id': '3',
      'name': 'New York Times Square Live',
      'latitude': 40.7580,
      'longitude': -73.9855,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: 40.7580, longitude: -73.9855, heading: 180),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1534430480872-3498386e7856?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 40.7580, longitude: -73.9855),
      'videoUrl': 'https://www.w3schools.com/html/mov_bbb.mp4',
      'countryCode': 'US',
      'countryName': 'United States',
      'flagEmoji': '🇺🇸',
      'isFavorite': false,
      'category': 'Traffic',
    },
    {
      'id': '4',
      'name': 'Cape Town Table Mountain',
      'latitude': -33.9249,
      'longitude': 18.4241,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: -33.9249, longitude: 18.4241, heading: 150),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1580618672591-eb180b1a973f?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: -33.9249, longitude: 18.4241),
      'videoUrl': 'https://www.w3schools.com/html/movie.mp4',
      'countryCode': 'ZA',
      'countryName': 'South Africa',
      'flagEmoji': '🇿🇦',
      'isFavorite': true,
      'category': 'Beaches',
    },
    {
      'id': '5',
      'name': 'Copenhagen Nyhavn Harbour',
      'latitude': 55.6799,
      'longitude': 12.5913,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: 55.6799, longitude: 12.5913, heading: 110),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1513622470522-26c3c8a854bc?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 55.6799, longitude: 12.5913),
      'videoUrl': 'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4',
      'countryCode': 'DK',
      'countryName': 'Denmark',
      'flagEmoji': '🇩🇰',
      'isFavorite': false,
      'category': 'European Street',
    },
    {
      'id': '6',
      'name': 'Berlin Brandenburg Gate',
      'latitude': 52.5163,
      'longitude': 13.3777,
      'imageUrl': GoogleMapsService.getStreetViewUrl(latitude: 52.5163, longitude: 13.3777, heading: 270),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1599946347371-68eb71b16afc?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 52.5163, longitude: 13.3777),
      'videoUrl': 'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
      'countryCode': 'DE',
      'countryName': 'Germany',
      'flagEmoji': '🇩🇪',
      'isFavorite': true,
      'category': 'European Street',
    },
    {
      'id': '7',
      'name': 'Earth Orbit Satellite Stream',
      'latitude': 0.0,
      'longitude': 0.0,
      'imageUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 0.0, longitude: 0.0, zoom: 2),
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1614728894747-a83421e2b9c9?w=800&auto=format&fit=crop&q=80',
      'satelliteUrl': GoogleMapsService.getSatelliteMapUrl(latitude: 0.0, longitude: 0.0, zoom: 2),
      'videoUrl': 'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4',
      'countryCode': 'US',
      'countryName': 'NASA / Space',
      'flagEmoji': '🌐',
      'isFavorite': true,
      'category': 'Space',
    },
  ];

  /// Calculate distance between two coordinates in kilometers using Haversine formula
  static double _calculateDistance(LatLng point1, LatLng point2) {
    const double p = 0.017453292519943295; // Pi / 180
    const double r = 6371; // Earth's radius in km

    final double latDiff = (point2.latitude - point1.latitude) * p;
    final double lngDiff = (point2.longitude - point1.longitude) * p;

    final double a = 0.5 -
        cos(latDiff) / 2 +
        cos(point1.latitude * p) *
            cos(point2.latitude * p) *
            (1 - cos(lngDiff)) /
            2;

    return 2 * r * asin(sqrt(a));
  }

  /// Returns the master camera list sorted by proximity to the given userLocation.
  /// Each camera map returned will contain a 'distance' key (double, representing km).
  static List<Map<String, dynamic>> getNearbyCameras(LatLng userLocation, [List<Map<String, dynamic>>? customList]) {
    final listToUse = customList ?? _masterCameras;
    final List<Map<String, dynamic>> camerasWithDistance = listToUse.map((camera) {
      final double lat = (camera['latitude'] as num?)?.toDouble() ?? 0.0;
      final double lng = (camera['longitude'] as num?)?.toDouble() ?? 0.0;
      
      // Calculate distance (for Earth Orbit ID 7, we skip or set arbitrary since it's space)
      double distance = 0.0;
      if (camera['id'] != '7') {
        distance = _calculateDistance(userLocation, LatLng(lat, lng));
      } else {
        distance = 384400.0; // Proximity to space
      }

      return {
        ...camera,
        'distance': distance,
      };
    }).toList();

    // Sort by distance ascending (closest first)
    camerasWithDistance.sort((a, b) {
      final double distA = a['distance'] as double;
      final double distB = b['distance'] as double;
      return distA.compareTo(distB);
    });

    return camerasWithDistance;
  }
}
