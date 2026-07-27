import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CameraService {
  static const String _remoteUrl = 'https://raw.githubusercontent.com/AyeshaLatif05/the_earth_mapp/main/assets/cameras_data.json';
  static const String _cacheKey = 'cached_cameras_list';
  static const String _customCamerasKey = 'custom_user_cameras';
  static const String _favoritesKey = 'favorited_camera_ids';

  // Singleton
  static final CameraService instance = CameraService._internal();
  CameraService._internal();

  /// Fetch all active cameras (remote + cache + custom user cameras)
  Future<List<Map<String, dynamic>>> getCameras() async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> remoteAndCachedCameras = [];

    // 1. Try fetching from remote URL
    try {
      final response = await http.get(Uri.parse(_remoteUrl)).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        remoteAndCachedCameras = data.cast<Map<String, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
        // Update cache
        await prefs.setString(_cacheKey, response.body);
      }
    } catch (e) {
      // 2. Network fails, load from cached copy
      final String? cachedData = prefs.getString(_cacheKey);
      if (cachedData != null) {
        try {
          final List<dynamic> data = json.decode(cachedData);
          remoteAndCachedCameras = data.cast<Map<String, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
        } catch (_) {}
      }
    }

    // 3. If remote and cache are both empty, load from local asset fallback
    if (remoteAndCachedCameras.isEmpty) {
      try {
        final String assetData = await rootBundle.loadString('assets/cameras_data.json');
        final List<dynamic> data = json.decode(assetData);
        remoteAndCachedCameras = data.cast<Map<String, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (e) {
        // Ultimate hardcoded fallback if asset fails
        remoteAndCachedCameras = _getStaticFallbackCameras().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    }

    // 4. Retrieve custom cameras added locally by the user
    final List<Map<String, dynamic>> customCameras = await getCustomCameras();

    // 5. Apply favorited states from SharedPreferences
    final List<String> favoriteIds = await getFavoriteIds();
    for (var cam in remoteAndCachedCameras) {
      cam['isFavorite'] = favoriteIds.contains(cam['id']);
    }
    for (var cam in customCameras) {
      cam['isFavorite'] = favoriteIds.contains(cam['id']);
    }

    // 6. Return merged list (custom cameras first, then remote/cached)
    return [...customCameras, ...remoteAndCachedCameras];
  }

  /// Get list of favorited camera IDs
  Future<List<String>> getFavoriteIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritesKey) ?? [];
  }

  /// Toggle favorite status of a camera ID
  Future<void> toggleFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> current = prefs.getStringList(_favoritesKey) ?? [];
    if (current.contains(id)) {
      current.remove(id);
    } else {
      current.add(id);
    }
    await prefs.setStringList(_favoritesKey, current);
  }

  /// Get custom user-added webcams
  Future<List<Map<String, dynamic>>> getCustomCameras() async {
    final prefs = await SharedPreferences.getInstance();
    final String? customJson = prefs.getString(_customCamerasKey);
    if (customJson == null) return [];
    try {
      final List<dynamic> decoded = json.decode(customJson);
      return decoded.cast<Map<String, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Add a custom user webcam
  Future<void> addCustomCamera({
    required String name,
    required double latitude,
    required double longitude,
    required String videoUrl,
    String? category,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> current = await getCustomCameras();

    final String uniqueId = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final Map<String, dynamic> newCamera = {
      'id': uniqueId,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'fallbackImageUrl': 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=800', // Earth/Space default
      'videoUrl': videoUrl,
      'countryCode': 'USER',
      'countryName': 'My Feed',
      'flagEmoji': '📹',
      'category': category ?? 'Custom',
      'isFavorite': false,
      'isCustom': true, // Identifier for custom cams
    };

    current.insert(0, newCamera);
    await prefs.setString(_customCamerasKey, json.encode(current));
  }

  /// Delete a custom webcam by ID
  Future<void> deleteCustomCamera(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> current = await getCustomCameras();
    current.removeWhere((cam) => cam['id'] == id);
    await prefs.setString(_customCamerasKey, json.encode(current));
    
    // Also remove from favorites if it was favorited
    final List<String> favorites = prefs.getStringList(_favoritesKey) ?? [];
    if (favorites.contains(id)) {
      favorites.remove(id);
      await prefs.setStringList(_favoritesKey, favorites);
    }
  }

  /// Hardcoded fallback for backup
  List<Map<String, dynamic>> _getStaticFallbackCameras() {
    return [
      {
        'id': '1',
        'name': 'Tokyo Shibuya Crossing Live',
        'latitude': 35.6595,
        'longitude': 139.7004,
        'fallbackImageUrl': 'https://images.unsplash.com/photo-1542051841857-5f90071e7989?w=800',
        'videoUrl': 'https://media.w3.org/2010/05/sintel/trailer_hd.mp4',
        'countryCode': 'JP',
        'countryName': 'Japan',
        'flagEmoji': '🇯🇵',
        'category': 'City View'
      }
    ];
  }
}
