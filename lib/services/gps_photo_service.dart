import 'dart:convert';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GPSPhotoService {
  static const String _storageKey = 'saved_gps_photos_metadata';

  // Singleton
  static final GPSPhotoService instance = GPSPhotoService._internal();
  GPSPhotoService._internal();

  /// Save captured photo locally to persistent storage with its coordinates/telemetry
  Future<void> savePhoto({
    required File tempFile,
    required double latitude,
    required double longitude,
    required double altitude,
    required String address,
  }) async {
    // 1. Get permanent directory
    final Directory appDocDir = await getApplicationDocumentsDirectory();
    final String timeStamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String targetPath = '${appDocDir.path}/gps_photo_$timeStamp.jpg';

    // 2. Copy file to permanent storage
    final File savedFile = await tempFile.copy(targetPath);

    // 3. Retrieve existing metadata list from shared preferences
    final prefs = await SharedPreferences.getInstance();
    final String? metadataStr = prefs.getString(_storageKey);
    List<Map<String, dynamic>> photos = [];

    if (metadataStr != null) {
      try {
        final List<dynamic> decoded = json.decode(metadataStr);
        photos = decoded.cast<Map<String, dynamic>>();
      } catch (_) {}
    }

    // 4. Create new metadata entry
    final String formattedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final String formattedTime = DateFormat('hh:mm:ss a').format(DateTime.now());

    final Map<String, dynamic> entry = {
      'filePath': savedFile.path,
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'address': address,
      'date': formattedDate,
      'time': formattedTime,
      'timestamp': DateTime.now().toIso8601String(),
    };

    photos.add(entry);

    // 5. Save back to preferences
    await prefs.setString(_storageKey, json.encode(photos));
  }

  /// Fetch all saved GPS photos metadata. Filters out files that might have been deleted physically.
  Future<List<Map<String, dynamic>>> getSavedPhotos() async {
    final prefs = await SharedPreferences.getInstance();
    final String? metadataStr = prefs.getString(_storageKey);
    if (metadataStr == null) return [];

    try {
      final List<dynamic> decoded = json.decode(metadataStr);
      final List<Map<String, dynamic>> allEntries = decoded.cast<Map<String, dynamic>>();
      
      // Filter list to keep only existing physical files
      final List<Map<String, dynamic>> existingEntries = [];
      for (final entry in allEntries) {
        final String path = entry['filePath'] as String;
        if (await File(path).exists()) {
          existingEntries.add(entry);
        }
      }

      // Sort with newest photos first
      existingEntries.sort((a, b) {
        final String tsA = a['timestamp'] ?? '';
        final String tsB = b['timestamp'] ?? '';
        return tsB.compareTo(tsA);
      });

      return existingEntries;
    } catch (_) {
      return [];
    }
  }

  /// Permanently delete a saved GPS photo from disk and memory
  Future<void> deletePhoto(String filePath) async {
    // 1. Delete physical file
    try {
      final File file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}

    // 2. Remove metadata entry
    final prefs = await SharedPreferences.getInstance();
    final String? metadataStr = prefs.getString(_storageKey);
    if (metadataStr != null) {
      try {
        final List<dynamic> decoded = json.decode(metadataStr);
        final List<Map<String, dynamic>> photos = decoded.cast<Map<String, dynamic>>();
        photos.removeWhere((p) => p['filePath'] == filePath);
        await prefs.setString(_storageKey, json.encode(photos));
      } catch (_) {}
    }
  }
}
