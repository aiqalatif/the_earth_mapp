// lib/screens/voice_navigation_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'services/location_service.dart';

class VoiceNavigationScreen extends StatefulWidget {
  const VoiceNavigationScreen({super.key});

  @override
  State<VoiceNavigationScreen> createState() => _VoiceNavigationScreenState();
}

class _VoiceNavigationScreenState extends State<VoiceNavigationScreen> {
  GoogleMapController? _mapController;

  // Beşiktaş coordinates matching the screenshot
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

  bool _showLocationCard = false;
  bool _isListening = false;

  // Real Speech Recognition variables
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechEnabled = false;
  String _lastWords = '';

  // Markers and Polylines
  final Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  LatLng? _currentLatLng;

  Future<void> _initSpeech() async {
    try {
      bool available = await _speech.initialize(
        onError: (val) => debugPrint('onError: $val'),
        onStatus: (val) => debugPrint('onStatus: $val'),
      );
      if (mounted) {
        setState(() {
          _speechEnabled = available;
        });
      }
    } catch (e) {
      debugPrint('Speech initialization failed: $e');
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

  void _loadInitialLocation() async {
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
          
          // Add starting marker
          _markers.add(
            Marker(
              markerId: const MarkerId('start'),
              position: coords,
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: const InfoWindow(title: 'Starting Point'),
            ),
          );

          _isLoading = false;
        });
        _mapController?.animateCamera(
          CameraUpdate.newLatLng(coords),
        );
      }
    } catch (e) {
      debugPrint('Error loading initial location: $e');
      if (mounted) {
        setState(() {
          _currentAddress = 'Location here, Rawalpindi, Pakistan';
          _isLoading = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialLocation();
      _initSpeech();
    });
  }

  // Real Speech Recognition Trigger
  void _startListening() async {
    if (_isListening) {
      await _stopListening();
      return;
    }

    if (!_speechEnabled) {
      await _initSpeech();
    }

    if (!_speechEnabled) {
      _showTextInputFallback();
      return;
    }

    setState(() {
      _isListening = true;
      _lastWords = '';
    });

    try {
      await _speech.listen(
        onResult: (result) {
          setState(() {
            _lastWords = result.recognizedWords;
          });
          if (result.finalResult && _lastWords.trim().isNotEmpty) {
            _stopListening();
            _searchAndNavigateTo(_lastWords);
          }
        },
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (e) {
      debugPrint('Error starting speech listen: $e');
      setState(() {
        _isListening = false;
      });
      _showTextInputFallback();
    }
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    setState(() {
      _isListening = false;
    });
  }

  void _showTextInputFallback() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Search Location',
            style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Voice recognition is not supported or permitted on this device. Please type your destination below:',
                style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[700], fontSize: 14),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                autofocus: true,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: InputDecoration(
                  hintText: 'Enter destination (e.g. Paris)',
                  hintStyle: TextStyle(color: isDark ? Colors.grey[600] : Colors.grey[400]),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF2C2C2C) : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (value) {
                  Navigator.pop(context);
                  if (value.trim().isNotEmpty) {
                    _searchAndNavigateTo(value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                final value = textController.text;
                Navigator.pop(context);
                if (value.trim().isNotEmpty) {
                  _searchAndNavigateTo(value);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E7E6C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Search'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _searchAndNavigateTo(String query) async {
    setState(() {
      _isLoading = true;
      _showLocationCard = true;
      _currentAddress = 'Searching for "$query"...';
    });

    try {
      final encodedQuery = Uri.encodeComponent(query);
      final searchUri = Uri.parse('https://nominatim.openstreetmap.org/search?q=$encodedQuery&format=json&limit=1');
      final headers = {'User-Agent': 'LiveEarthMap/1.0 (contact@example.com)'};
      final response = await http.get(searchUri, headers: headers).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        if (data.isNotEmpty) {
          final first = data[0];
          final displayName = first['display_name'] as String;
          final lat = double.parse(first['lat']);
          final lon = double.parse(first['lon']);
          final dest = LatLng(lat, lon);

          setState(() {
            _currentAddress = displayName;
            _isLoading = false;

            // Update Markers
            _markers.clear();
            
            // Add Start Marker if we have it
            if (_currentLatLng != null) {
              _markers.add(
                Marker(
                  markerId: const MarkerId('start'),
                  position: _currentLatLng!,
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                  infoWindow: const InfoWindow(title: 'Starting Point'),
                ),
              );
            }

            // Add Destination Marker
            _markers.add(
              Marker(
                markerId: const MarkerId('destination'),
                position: dest,
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                infoWindow: InfoWindow(title: 'Destination', snippet: displayName),
              ),
            );

            // Draw Polyline Route
            final start = _currentLatLng ?? _initialPosition.target;
            _polylines = {
              Polyline(
                polylineId: const PolylineId('voice_route'),
                points: [start, dest],
                color: const Color(0xFF1E7E6C),
                width: 6,
                geodesic: true,
              ),
            };
          });

          // Move Camera
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(dest, 14.2),
          );

          return;
        }
      }
    } catch (e) {
      debugPrint('Geocoding error: $e');
    }

    // Fallback if not found or error
    setState(() {
      _isLoading = false;
      _currentAddress = 'Could not find "$query". Try again.';
    });
    
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not resolve location for "$query"'),
        backgroundColor: Colors.red[800],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Location share trigger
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  // Voice navigation started speech simulation trigger
  void _toggleVoiceNavigation() {
    setState(() {
      _voiceGuidanceActive = !_voiceGuidanceActive;
    });

    if (_voiceGuidanceActive) {
      final destName = _currentAddress.split(',').first;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.record_voice_over, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Voice guidance started! "Head towards $destName."',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1E7E6C),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF121212) : Colors.white;
    final textDarkColor = isDark ? Colors.white : Colors.black;
    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final titleTextColor = isDark ? Colors.white : const Color(0xFF111111);
    final pinCircleBg = isDark ? const Color(0xFF3E1F1D) : const Color(0xFFFFF1F0);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: textDarkColor, size: 22),
          onPressed: () {
            if (_showLocationCard) {
              setState(() {
                _showLocationCard = false;
                _voiceGuidanceActive = false;
                _markers.clear();
                _polylines.clear();
                if (_currentLatLng != null) {
                  _markers.add(
                    Marker(
                      markerId: const MarkerId('start'),
                      position: _currentLatLng!,
                      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                      infoWindow: const InfoWindow(title: 'Starting Point'),
                    ),
                  );
                }
              });
              if (_currentLatLng != null) {
                _mapController?.animateCamera(
                  CameraUpdate.newLatLng(_currentLatLng!),
                );
              }
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Voice Navigation',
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
                polylines: _polylines,
              ),
            ),

            // ── Left Side Map Layer Controls (Stacked above bottom sheet/mic) ──
            Positioned(
              left: 14,
              bottom: _showLocationCard ? 180 : 100,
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

            // ── Right Side Navigation Zoom Controls (Stacked above bottom sheet/mic) ──
            Positioned(
              right: 14,
              bottom: _showLocationCard ? 180 : 100,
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
                            _showLocationCard = true;

                            _markers.clear();
                            _polylines.clear();
                            _markers.add(
                              Marker(
                                markerId: const MarkerId('start'),
                                position: coords,
                                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                                infoWindow: const InfoWindow(title: 'Starting Point'),
                              ),
                            );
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
                          _showLocationCard = true;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),

            // ── Simulated Voice Guidance Speech Bubble Overlay ──
            if (_voiceGuidanceActive)
              Positioned(
                top: 16,
                left: 20,
                right: 20,
                child: TweenAnimationBuilder(
                  duration: const Duration(milliseconds: 300),
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  builder: (context, double value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.scale(
                        scale: 0.95 + (value * 0.05),
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0E2A).withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.volume_up, color: Color(0xFF2EA690), size: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Voice Guidance Active',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF2EA690),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'In 300 meters, turn right towards ${_currentAddress.split(',').first}.',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ── Microphone Pulse Button (State 1) ──
            if (!_showLocationCard)
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: _startListening,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outermost ripple ring
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: _isListening ? 110 : 96,
                          height: _isListening ? 110 : 96,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E7E6C).withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                        ),
                        // Middle ripple ring
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: _isListening ? 92 : 78,
                          height: _isListening ? 92 : 78,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E7E6C).withValues(alpha: 0.24),
                            shape: BoxShape.circle,
                          ),
                        ),
                        // Inner button
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                            shape: BoxShape.circle,
                            border: isDark ? Border.all(color: Colors.white10, width: 1.0) : null,
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                            color: const Color(0xFF1E7E6C),
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ── Listening text overlay ──
            if (_isListening)
              Positioned(
                bottom: 145,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E7E6C).withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      _lastWords.isEmpty ? 'Listening...' : _lastWords,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),

            // ── Bottom Details Sheet Panel (State 2) ──
            if (_showLocationCard)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    border: isDark ? const Border(top: BorderSide(color: Colors.white10, width: 1.0)) : null,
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
                              color: pinCircleBg,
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
                                          color: titleTextColor,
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
                              color: titleTextColor,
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

  // Floating Circle map controller helper widget
  Widget _buildCircleControl({
    IconData? icon,
    Widget? child,
    required VoidCallback onTap,
    bool isActive = false,
    Color iconColor = const Color(0xFF111111),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultColor = isActive ? Colors.white : (iconColor == const Color(0xFF111111) && isDark ? Colors.white : iconColor);
    final controlBg = isActive ? const Color(0xFF1E7E6C) : (isDark ? const Color(0xFF1E1E1E) : Colors.white);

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
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: child ?? Icon(
            icon,
            color: defaultColor,
            size: 22,
          ),
        ),
      ),
    );
  }
}
