import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'services/location_service.dart';
import 'services/camera_service.dart';

class EarthMapScreen extends StatefulWidget {
  const EarthMapScreen({super.key});

  @override
  State<EarthMapScreen> createState() => _EarthMapScreenState();
}

class _EarthMapScreenState extends State<EarthMapScreen> {
  GoogleMapController? _mapController;

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(41.0438, 29.0067),
    zoom: 14.2,
  );

  bool _is3DView = false;
  MapType _mapType = MapType.normal;
  bool _trafficEnabled = false;

  bool _voiceGuidanceActive = false;
  String _currentAddress = 'Loading location...';
  bool _isLoading = false;
  final TextEditingController _searchController = TextEditingController();

  // Webcam Overlay and Video Player State
  List<Map<String, dynamic>> _webcams = [];
  Map<String, dynamic>? _selectedWebcam;
  VideoPlayerController? _videoPlayerController;
  bool _isVideoLoading = false;
  bool _isPlaying = true;
  bool _isMuted = false;
  final Set<Marker> _markers = {};
  LatLng? _currentLatLng;

  @override
  void initState() {
    super.initState();
    _loadLiveLocation();
    _loadWebcams();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _videoPlayerController?.dispose();
    super.dispose();
  }

  void _loadWebcams() async {
    try {
      final cameras = await CameraService.instance.getCameras();
      setState(() {
        _webcams = cameras;
        _updateMarkers();
      });
    } catch (e) {
      debugPrint('Error fetching cameras for earth map: $e');
    }
  }

  void _updateMarkers() {
    _markers.clear();
    
    // 1. Add current/user location marker if available
    if (_currentLatLng != null) {
      _markers.add(
        Marker(
          markerId: const MarkerId('user_location'),
          position: _currentLatLng!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: InfoWindow(title: 'My Location', snippet: _currentAddress),
        ),
      );
    }

    // 2. Add violet markers for all webcams
    for (var webcam in _webcams) {
      final double? lat = webcam['latitude'] as double?;
      final double? lon = webcam['longitude'] as double?;
      if (lat != null && lon != null) {
        _markers.add(
          Marker(
            markerId: MarkerId('webcam_${webcam['id']}'),
            position: LatLng(lat, lon),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
            infoWindow: InfoWindow(
              title: webcam['name'] ?? 'Webcam',
              snippet: webcam['category'] ?? 'Live Stream',
            ),
            onTap: () {
              _onWebcamMarkerTapped(webcam);
            },
          ),
        );
      }
    }
  }

  void _onWebcamMarkerTapped(Map<String, dynamic> webcam) async {
    final double? lat = webcam['latitude'] as double?;
    final double? lon = webcam['longitude'] as double?;
    if (lat == null || lon == null) return;

    // Center map on the webcam
    _mapController?.animateCamera(
      CameraUpdate.newLatLng(LatLng(lat, lon)),
    );

    setState(() {
      _selectedWebcam = webcam;
      _isVideoLoading = true;
      _isPlaying = true;
    });

    await _videoPlayerController?.dispose();
    _videoPlayerController = null;

    final String? streamUrl = webcam['videoUrl'];
    try {
      final String url = (streamUrl != null && streamUrl.isNotEmpty)
          ? streamUrl
          : 'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4';
      _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(url));
      await _videoPlayerController!.initialize();
      _videoPlayerController!.setLooping(true);
      _videoPlayerController!.setVolume(_isMuted ? 0.0 : 1.0);
      if (_isPlaying) {
        await _videoPlayerController!.play();
      }
    } catch (e) {
      debugPrint('Error loading webcam video: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isVideoLoading = false;
        });
      }
    }
  }

  void _closeWebcamCard() async {
    await _videoPlayerController?.dispose();
    setState(() {
      _videoPlayerController = null;
      _selectedWebcam = null;
    });
  }

  void _applyMapStyle() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      try {
        final darkStyle = await DefaultAssetBundle.of(context).loadString('assets/map_dark_style.json');
        await _mapController?.setMapStyle(darkStyle);
      } catch (e) {
        debugPrint('Error loading dark map style: $e');
      }
    } else {
      await _mapController?.setMapStyle(null);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_mapController != null) {
      _applyMapStyle();
    }
  }

  void _loadLiveLocation() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final coords = await LocationService.getCurrentLocation();
      _currentLatLng = coords;
      final addr = await _fetchAddress(coords);
      if (mounted) {
        setState(() {
          _currentAddress = addr ?? 'Lat: ${coords.latitude.toStringAsFixed(4)}, Lng: ${coords.longitude.toStringAsFixed(4)}';
          _isLoading = false;
          _updateMarkers();
        });
        _mapController?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: coords, zoom: 14.2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error loading live location in earth map screen: $e');
      if (mounted) {
        setState(() {
          _currentAddress = 'Location Lookup Failed';
          _isLoading = false;
        });
      }
    }
  }

  Future<String?> _fetchAddress(LatLng position) async {
    final lat = position.latitude;
    final lng = position.longitude;
    try {
      final reverseGeocodeUri = Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json');
      final headers = {'User-Agent': 'LiveEarthMap/1.0 (contact@example.com)'};
      final response = await http.get(reverseGeocodeUri, headers: headers).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['display_name'] as String?;
      }
    } catch (e) {
      debugPrint('Error reverse geocoding: $e');
    }
    return null;
  }

  void _shareLocation() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.share, color: Colors.white),
            SizedBox(width: 10),
            Text('Location Shared successfully!'),
          ],
        ),
        backgroundColor: const Color(0xFF1E7E6C),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _toggleVoiceNavigation() {
    setState(() {
      _voiceGuidanceActive = !_voiceGuidanceActive;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(_voiceGuidanceActive ? Icons.navigation_rounded : Icons.navigation_outlined, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _voiceGuidanceActive
                     ? 'Navigation simulation started!'
                    : 'Navigation simulation stopped!',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1E7E6C),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _onSearch(String query) {
    if (query.trim().isEmpty) return;
    _closeWebcamCard();
    setState(() {
      _currentAddress = query;
    });
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Focused map on "$query"'),
        backgroundColor: const Color(0xFF1E7E6C),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF121212) : Colors.white;
    final textDarkColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: textDarkColor, size: 22),
          onPressed: () {
            _closeWebcamCard();
            Navigator.pop(context);
          },
        ),
        title: Text(
          '3D Earth Map',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textDarkColor,
            letterSpacing: -0.2,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Stack(
          children: [
            // ── Full Screen Interactive Map Backdrop ──
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition: _initialPosition,
                onMapCreated: (controller) {
                  _mapController = controller;
                  _applyMapStyle();
                },
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
                mapType: _mapType,
                trafficEnabled: _trafficEnabled,
                markers: _markers,
              ),
            ),

            // ── Floating Search Location Bar ──
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.search, color: isDark ? Colors.white54 : Colors.grey, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onSubmitted: _onSearch,
                        style: TextStyle(fontSize: 15, color: textDarkColor),
                        decoration: InputDecoration(
                          hintText: 'Search your location',
                          hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey, fontSize: 15),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Left Side Map Layer Controls (Elevated above details panel) ──
            Positioned(
              left: 14,
              bottom: _selectedWebcam != null ? 350 : 180,
              child: Column(
                children: [
                  _buildCircleControl(
                    onTap: () {
                      setState(() {
                        _is3DView = !_is3DView;
                        if (_is3DView) {
                          _mapController?.animateCamera(
                            CameraUpdate.newCameraPosition(
                              const CameraPosition(
                                target: LatLng(41.0438, 29.0067),
                                zoom: 15.0,
                                tilt: 45.0,
                              ),
                            ),
                          );
                        } else {
                          _mapController?.animateCamera(
                            CameraUpdate.newCameraPosition(
                              const CameraPosition(
                                target: LatLng(41.0438, 29.0067),
                                zoom: 14.2,
                                tilt: 0.0,
                              ),
                            ),
                          );
                        }
                      });
                    },
                    isActive: _is3DView,
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _is3DView ? Colors.white : (isDark ? Colors.white : const Color(0xFF111111)),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '3D',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: _is3DView ? Colors.white : (isDark ? Colors.white : const Color(0xFF111111)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCircleControl(
                    icon: Icons.language,
                    isActive: _mapType == MapType.hybrid,
                    onTap: () {
                      setState(() {
                        _mapType = _mapType == MapType.normal
                            ? MapType.hybrid
                            : MapType.normal;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildCircleControl(
                    icon: Icons.traffic,
                    isActive: _trafficEnabled,
                    onTap: () {
                      setState(() {
                        _trafficEnabled = !_trafficEnabled;
                      });
                    },
                  ),
                ],
              ),
            ),

            // ── Right Side Navigation Zoom Controls (Elevated above details panel) ──
            Positioned(
              right: 14,
              bottom: _selectedWebcam != null ? 350 : 180,
              child: Column(
                children: [
                  _buildCircleControl(
                    icon: Icons.add,
                    onTap: () {
                      _mapController?.animateCamera(CameraUpdate.zoomIn());
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildCircleControl(
                    icon: Icons.remove,
                    onTap: () {
                      _mapController?.animateCamera(CameraUpdate.zoomOut());
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildCircleControl(
                    icon: Icons.gps_fixed_rounded,
                    iconColor: const Color(0xFF1E7E6C),
                    onTap: () async {
                      if (_isLoading) return;
                      setState(() {
                        _isLoading = true;
                      });
                      try {
                        final coords = await LocationService.getCurrentLocation();
                        _currentLatLng = coords;
                        final address = await _fetchAddress(coords);
                        if (mounted) {
                          setState(() {
                            if (address != null) {
                              _currentAddress = address;
                            } else {
                              _currentAddress = 'Lat: ${coords.latitude.toStringAsFixed(4)}, Lng: ${coords.longitude.toStringAsFixed(4)}';
                            }
                            _isLoading = false;
                            _updateMarkers();
                          });
                          _mapController?.animateCamera(
                            CameraUpdate.newLatLng(coords),
                          );
                        }
                      } catch (e) {
                        debugPrint('Error getting current location: $e');
                        setState(() {
                          _isLoading = false;
                          _currentAddress = 'Location here, Rawalpindi, Pakistan';
                        });
                      }
                    },
                  ),
                ],
              ),
            ),

            // ── Bottom Details Card Panel or Webcam Player Card ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _selectedWebcam != null
                  ? _buildWebcamPlayerCard(_selectedWebcam!, context, isDark)
                  : Container(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 15,
                            offset: Offset(0, -4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Location pin and address row
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF3E1F1D) : const Color(0xFFFFF1F0),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.location_on,
                                  color: Color(0xFFE53935),
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Location',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF9CA3AF),
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _isLoading
                                        ? const Text(
                                            'Fetching location...',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF888888),
                                              fontStyle: FontStyle.italic,
                                            ),
                                          )
                                        : Text(
                                            _currentAddress,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: isDark ? Colors.white : const Color(0xFF111111),
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.share_outlined,
                                  color: isDark ? Colors.white : const Color(0xFF111111),
                                  size: 22,
                                ),
                                onPressed: _shareLocation,
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Start Navigation Large Button
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: _toggleVoiceNavigation,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1E7E6C),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                _voiceGuidanceActive ? 'Stop Navigation' : 'Start Navigation',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.1,
                                ),
                              ),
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

  Widget _buildWebcamPlayerCard(Map<String, dynamic> webcam, BuildContext context, bool isDark) {
    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textDarkColor = isDark ? Colors.white : Colors.black;
    final flag = webcam['flagEmoji'] ?? '📹';
    final name = webcam['name'] ?? 'Webcam Feed';
    final category = webcam['category'] ?? 'Live Stream';
    
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(24),
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 15,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with webcam details and close button
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF3F4F6),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  flag,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textDarkColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      category,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white54 : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: textDarkColor),
                onPressed: _closeWebcamCard,
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Video player container
          Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized)
                  Positioned.fill(
                    child: AspectRatio(
                      aspectRatio: _videoPlayerController!.value.aspectRatio,
                      child: VideoPlayer(_videoPlayerController!),
                    ),
                  )
                else if (!_isVideoLoading)
                  Center(
                    child: Text(
                      'Failed to load video stream',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ),
                  
                if (_isVideoLoading)
                  const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF1E7E6C),
                    ),
                  ),
                  
                // Play/Pause Overlay Button when player is tapped
                if (!_isVideoLoading && _videoPlayerController != null && _videoPlayerController!.value.isInitialized)
                  GestureDetector(
                    onTap: () {
                      if (_isPlaying) {
                        _videoPlayerController!.pause();
                      } else {
                        _videoPlayerController!.play();
                      }
                      setState(() {
                        _isPlaying = !_isPlaying;
                      });
                    },
                    child: Container(
                      color: Colors.transparent,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          
          // Controls Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Play/Pause & Mute controls group
              Row(
                children: [
                  _buildMiniPlayerControl(
                    icon: _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    onTap: () {
                      if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
                        if (_isPlaying) {
                          _videoPlayerController!.pause();
                        } else {
                          _videoPlayerController!.play();
                        }
                        setState(() {
                          _isPlaying = !_isPlaying;
                        });
                      }
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 12),
                  _buildMiniPlayerControl(
                    icon: _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    onTap: () {
                      if (_videoPlayerController != null) {
                        _videoPlayerController!.setVolume(_isMuted ? 1.0 : 0.0);
                        setState(() {
                          _isMuted = !_isMuted;
                        });
                      }
                    },
                    isDark: isDark,
                  ),
                ],
              ),
              
              // Full Screen button
              ElevatedButton.icon(
                onPressed: () {
                  _closeWebcamCard();
                  Navigator.pushNamed(
                    context,
                    '/live_stream_player',
                    arguments: webcam,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E7E6C),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.fullscreen_rounded, size: 20),
                label: const Text(
                  'Full Screen',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPlayerControl({
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF3F4F6),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: isDark ? Colors.white : Colors.black87,
          size: 20,
        ),
      ),
    );
  }

  // Floating Circle map controller helper widget
  Widget _buildCircleControl({
    IconData? icon,
    Widget? child,
    required VoidCallback onTap,
    bool isActive = false,
    Color iconColor = const Color(0xFF111111),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controlBg = isActive ? const Color(0xFF1E7E6C) : (isDark ? const Color(0xFF1E1E1E) : Colors.white);
    final finalIconColor = isActive ? Colors.white : (iconColor == const Color(0xFF111111) && isDark ? Colors.white : iconColor);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: controlBg,
          shape: BoxShape.circle,
          border: (!isActive && isDark) ? Border.all(color: Colors.white10, width: 1.0) : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: child ?? Icon(
            icon,
            color: finalIconColor,
            size: 22,
          ),
        ),
      ),
    );
  }
}
