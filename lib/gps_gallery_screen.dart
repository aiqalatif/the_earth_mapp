import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'services/gps_photo_service.dart';
import 'providers/theme_provider.dart';

class GPSGalleryScreen extends ConsumerStatefulWidget {
  const GPSGalleryScreen({super.key});

  @override
  ConsumerState<GPSGalleryScreen> createState() => _GPSGalleryScreenState();
}

class _GPSGalleryScreenState extends ConsumerState<GPSGalleryScreen> {
  final Color _primaryColor = const Color(0xFF1E7E6C);
  List<Map<String, dynamic>> _savedPhotos = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    setState(() => _isLoading = true);
    final photos = await GPSPhotoService.instance.getSavedPhotos();
    setState(() {
      _savedPhotos = photos;
      _isLoading = false;
    });
  }

  Future<void> _deletePhoto(String filePath) async {
    // Show premium confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Photo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to permanently delete this photo from your device?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await GPSPhotoService.instance.deletePhoto(filePath);
      _loadPhotos();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Photo deleted successfully.'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _sharePhoto(String filePath, String address) async {
    try {
      final file = XFile(filePath);
      await Share.shareXFiles([file], text: 'GPS Watermarked Photo taken at $address');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to share: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(themeProvider);
    final scaffoldBg = isDark ? const Color(0xFF121212) : const Color(0xFF1C1C1E);
    final cardBg = isDark ? const Color(0xFF1E1E1E) : const Color(0xFF2C2C2E);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'GPS Snap Album',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E7E6C)))
          : _savedPhotos.isEmpty
              ? _buildEmptyState()
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: _savedPhotos.length,
                    itemBuilder: (context, index) {
                      final item = _savedPhotos[index];
                      return _buildPhotoCard(item, cardBg);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1E7E6C).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.camera_enhance_rounded, color: Color(0xFF1E7E6C), size: 60),
          ),
          const SizedBox(height: 20),
          const Text(
            'No GPS Snaps Yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Photos captured with the GPS Camera tool will appear here with active location watermarks.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard(Map<String, dynamic> item, Color cardBg) {
    final String filePath = item['filePath'] as String;
    final String address = item['address'] ?? 'Unknown Address';
    final double latitude = item['latitude'] ?? 0.0;
    final double longitude = item['longitude'] ?? 0.0;
    final String date = item['date'] ?? '';

    return GestureDetector(
      onTap: () => _openDetailView(item),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 6,
              offset: const Offset(0, 3),
            )
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Captured Image File
            Positioned.fill(
              child: Image.file(
                File(filePath),
                fit: BoxFit.cover,
              ),
            ),

            // Black overlay gradient at the bottom for readability
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withOpacity(0.0),
                      Colors.black.withOpacity(0.3),
                      Colors.black.withOpacity(0.85),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),

            // Text Info Layer
            Positioned(
              bottom: 10,
              left: 10,
              right: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${latitude.toStringAsFixed(4)}°, ${longitude.toStringAsFixed(4)}°',
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        date,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 9.5,
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white70, size: 14),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetailView(Map<String, dynamic> item) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'DetailView',
      barrierColor: const Color(0xF2000000),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, anim1, anim2) {
        final String filePath = item['filePath'] as String;
        final String address = item['address'] ?? 'Unknown Address';
        final double latitude = item['latitude'] ?? 0.0;
        final double longitude = item['longitude'] ?? 0.0;
        final double altitude = item['altitude'] ?? 0.0;
        final String date = item['date'] ?? '';
        final String time = item['time'] ?? '';

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              // Photo Viewer
              Center(
                child: InteractiveViewer(
                  maxScale: 4.0,
                  child: Hero(
                    tag: filePath,
                    child: Image.file(
                      File(filePath),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),

              // Top Nav Bar overlay
              Positioned(
                top: 50,
                left: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.share_rounded, color: Colors.white, size: 24),
                          onPressed: () => _sharePhoto(filePath, address),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 24),
                          onPressed: () {
                            Navigator.pop(context); // Close detail view
                            _deletePhoto(filePath); // trigger delete dialog
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Bottom Telemetry Info overlay
              Positioned(
                bottom: 40,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.location_on, color: Colors.redAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              address,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white24, height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildDetailTelemetryItem('Latitude', '${latitude.toStringAsFixed(6)}° N'),
                          _buildDetailTelemetryItem('Longitude', '${longitude.toStringAsFixed(6)}° E'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildDetailTelemetryItem('Altitude', '${altitude.toStringAsFixed(1)} m'),
                          _buildDetailTelemetryItem('Timestamp', '$date $time'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: anim1,
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildDetailTelemetryItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
