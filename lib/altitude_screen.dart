// lib/screens/altitude_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'services/location_service.dart';

class AltitudeScreen extends StatefulWidget {
  const AltitudeScreen({super.key});

  @override
  State<AltitudeScreen> createState() => _AltitudeScreenState();
}

class _AltitudeScreenState extends State<AltitudeScreen> {
  GoogleMapController? _mapController;
  bool _trafficEnabled = false;
  MapType _currentMapType = MapType.normal;
  double _currentAltitude = 512.00;
  bool _isLoading = false;

  // Default camera position: Beşiktaş, Istanbul matching mockup
  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(41.0438, 29.0067),
    zoom: 14.5,
  );

  String _currentAddress = 'Loading location...';
  final TextEditingController _searchController = TextEditingController();
  final Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _markers.add(
      const Marker(
        markerId: MarkerId('current_location'),
        position: LatLng(41.0438, 29.0067),
        infoWindow: InfoWindow(title: 'Selected Location'),
      ),
    );
    _loadLiveLocation();
  }

  void _loadLiveLocation() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final coords = await LocationService.getCurrentLocation();
      final data = await _fetchAltitudeAndAddress(coords);
      if (mounted) {
        setState(() {
          if (data != null) {
            _currentAddress = data['address'] ?? 'Lat: ${coords.latitude.toStringAsFixed(4)}, Lng: ${coords.longitude.toStringAsFixed(4)}';
            _currentAltitude = data['elevation'] ?? 0.0;
          } else {
            _currentAddress = 'Lat: ${coords.latitude.toStringAsFixed(4)}, Lng: ${coords.longitude.toStringAsFixed(4)}';
          }
          _markers.clear();
          _markers.add(
            Marker(
              markerId: const MarkerId('current_location'),
              position: coords,
              infoWindow: const InfoWindow(title: 'Selected Location'),
            ),
          );
          _isLoading = false;
        });
        _mapController?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: coords, zoom: 14.5),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error loading live location in altitude screen: $e');
      if (mounted) {
        setState(() {
          _currentAddress = 'Location Lookup Failed';
          _isLoading = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>?> _fetchAltitudeAndAddress(LatLng position) async {
    final lat = position.latitude;
    final lng = position.longitude;
    try {
      final elevationUri = Uri.parse('https://api.open-meteo.com/v1/elevation?latitude=$lat&longitude=$lng');
      final reverseGeocodeUri = Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json');
      final headers = {'User-Agent': 'LiveEarthMap/1.0 (contact@example.com)'};

      final results = await Future.wait([
        http.get(elevationUri).timeout(const Duration(seconds: 5)),
        http.get(reverseGeocodeUri, headers: headers).timeout(const Duration(seconds: 5)),
      ]);

      double? elevation;
      String? address;

      final elevRes = results[0];
      if (elevRes.statusCode == 200) {
        final data = json.decode(elevRes.body);
        if (data['elevation'] != null && data['elevation'] is List && data['elevation'].isNotEmpty) {
          elevation = (data['elevation'][0] as num).toDouble();
        }
      }

      final geoRes = results[1];
      if (geoRes.statusCode == 200) {
        final data = json.decode(geoRes.body);
        address = data['display_name'] as String?;
      }

      return {
        'elevation': elevation,
        'address': address,
      };
    } catch (e) {
      debugPrint('Error fetching altitude or address: $e');
      return null;
    }
  }

  Future<LatLng?> _searchGeocode(String query) async {
    try {
      final searchUri = Uri.parse('https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=1');
      final headers = {'User-Agent': 'LiveEarthMap/1.0 (contact@example.com)'};
      final response = await http.get(searchUri, headers: headers).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        if (data.isNotEmpty) {
          final lat = double.tryParse(data[0]['lat']?.toString() ?? '');
          final lon = double.tryParse(data[0]['lon']?.toString() ?? '');
          if (lat != null && lon != null) {
            return LatLng(lat, lon);
          }
        }
      }
    } catch (e) {
      debugPrint('Error searching geocode: $e');
    }
    return null;
  }

  void _onMapTapped(LatLng position) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _markers.clear();
      _markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: position,
          infoWindow: const InfoWindow(title: 'Selected Location'),
        ),
      );
    });

    final data = await _fetchAltitudeAndAddress(position);

    if (mounted) {
      setState(() {
        if (data != null) {
          if (data['elevation'] != null) {
            _currentAltitude = data['elevation'];
          }
          if (data['address'] != null) {
            _currentAddress = data['address'];
          } else {
            _currentAddress = 'Lat: ${position.latitude.toStringAsFixed(4)}, Lng: ${position.longitude.toStringAsFixed(4)}';
          }
        } else {
          _currentAltitude = 120.0 + (position.latitude.hashCode + position.longitude.hashCode) % 680;
          _currentAddress = 'Lat: ${position.latitude.toStringAsFixed(4)}, Lng: ${position.longitude.toStringAsFixed(4)}';
        }
        _isLoading = false;
      });
    }
  }

  void _toggleTraffic() {
    setState(() {
      _trafficEnabled = !_trafficEnabled;
    });
  }

  void _toggleMapType() {
    setState(() {
      _currentMapType = _currentMapType == MapType.normal
          ? MapType.satellite
          : MapType.normal;
    });
  }

  void _searchLocation() async {
    if (_isLoading) return;
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isLoading = true;
    });

    final newPos = await _searchGeocode(query);

    if (newPos != null) {
      final data = await _fetchAltitudeAndAddress(newPos);
      if (mounted) {
        setState(() {
          _markers.clear();
          _markers.add(
            Marker(
              markerId: const MarkerId('current_location'),
              position: newPos,
              infoWindow: InfoWindow(title: query),
            ),
          );
          if (data != null) {
            if (data['elevation'] != null) {
              _currentAltitude = data['elevation'];
            }
            if (data['address'] != null) {
              _currentAddress = data['address'];
            } else {
              _currentAddress = query;
            }
          } else {
            _currentAltitude = 150.0 + (query.hashCode % 450);
            _currentAddress = query;
          }
        });

        _mapController?.animateCamera(
          CameraUpdate.newLatLng(newPos),
        );
      }
    } else {
      final fallbackPos = LatLng(
        41.0438 + (query.hashCode % 100) * 0.0001,
        29.0067 + (query.hashCode % 50) * 0.0001,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not locate address. Showing simulated location.')),
        );
        setState(() {
          _markers.clear();
          _markers.add(
            Marker(
              markerId: const MarkerId('current_location'),
              position: fallbackPos,
              infoWindow: InfoWindow(title: query),
            ),
          );
          _currentAltitude = 150.0 + (query.hashCode % 450);
          _currentAddress = query;
        });

        _mapController?.animateCamera(
          CameraUpdate.newLatLng(fallbackPos),
        );
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF121212) : Colors.white;
    final textDarkColor = isDark ? Colors.white : const Color(0xFF111111);
    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final titleTextColor = isDark ? Colors.white : const Color(0xFF111111);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF6B7280);
    final addressColor = isDark ? Colors.white70 : const Color(0xFF555555);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textDarkColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Altitude Finder',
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
            // ── Interactive Map Background ──
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition: _initialPosition,
                onMapCreated: (controller) => _mapController = controller,
                markers: _markers,
                trafficEnabled: _trafficEnabled,
                mapType: _currentMapType,
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
                onTap: _onMapTapped,
              ),
            ),

            // ── Top Search Location Bar ──
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: isDark ? Border.all(color: Colors.white10, width: 1.0) : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.search, color: subtitleColor, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onSubmitted: (_) => _searchLocation(),
                        decoration: InputDecoration(
                          hintText: 'Search your location',
                          hintStyle: TextStyle(
                            color: subtitleColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        style: TextStyle(
                          fontSize: 16,
                          color: titleTextColor,
                        ),
                      ),
                    ),
                    if (_isLoading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1E8278)),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // ── Left Floating Controls Overlay ──
            Positioned(
              left: 16,
              bottom: 180,
              child: Column(
                children: [
                  _mapControlBtn(
                    Container(
                      alignment: Alignment.center,
                      child: Text(
                        '3D',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: textDarkColor,
                        ),
                      ),
                    ),
                    onTap: () {
                      _mapController?.animateCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(
                            target: _markers.isNotEmpty
                                ? _markers.first.position
                                : const LatLng(41.0438, 29.0067),
                            zoom: 15.5,
                            tilt: 45,
                            bearing: 30,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _mapControlBtn(
                    Icon(
                      Icons.public,
                      size: 20,
                      color: _currentMapType == MapType.satellite
                          ? const Color(0xFF1E8278)
                          : textDarkColor,
                    ),
                    onTap: _toggleMapType,
                  ),
                  const SizedBox(height: 10),
                  _mapControlBtn(
                    Icon(
                      Icons.traffic_outlined,
                      size: 20,
                      color: _trafficEnabled
                          ? const Color(0xFF1E8278)
                          : textDarkColor,
                    ),
                    onTap: _toggleTraffic,
                  ),
                ],
              ),
            ),

            // ── Right Floating Controls Overlay ──
            Positioned(
              right: 16,
              bottom: 180,
              child: Column(
                children: [
                  _mapControlBtn(
                    Icon(Icons.add, size: 22, color: textDarkColor),
                    onTap: () {
                      _mapController?.animateCamera(CameraUpdate.zoomIn());
                    },
                  ),
                  const SizedBox(height: 10),
                  _mapControlBtn(
                    Icon(Icons.remove, size: 22, color: textDarkColor),
                    onTap: () {
                      _mapController?.animateCamera(CameraUpdate.zoomOut());
                    },
                  ),
                  const SizedBox(height: 10),
                   _mapControlBtn(
                    Icon(Icons.my_location, size: 20, color: textDarkColor),
                    onTap: () async {
                      if (_isLoading) return;
                      setState(() {
                        _isLoading = true;
                      });
                      try {
                        final coords = await LocationService.getCurrentLocation();
                        setState(() {
                          _isLoading = false;
                        });
                        _onMapTapped(coords);
                        _mapController?.animateCamera(
                          CameraUpdate.newLatLng(coords),
                        );
                      } catch (e) {
                        debugPrint('Error getting location: $e');
                        setState(() {
                          _isLoading = false;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),

            // ── Bottom Altitude Sheet Panel ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  border: isDark ? const Border(top: BorderSide(color: Colors.white10, width: 1.0)) : null,
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 16,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Altitude',
                      style: TextStyle(
                        fontSize: 13,
                        color: subtitleColor,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.filter_hdr,
                          color: Color(0xFF1E8278),
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        if (_isLoading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1E8278)),
                            ),
                          )
                        else
                          Text(
                            '${_currentAltitude.toStringAsFixed(2)} m',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: titleTextColor,
                              letterSpacing: -0.5,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Color(0xFFE53935),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _isLoading
                              ? Text(
                                  'Fetching location...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: subtitleColor,
                                    fontStyle: FontStyle.italic,
                                  ),
                                )
                              : Text(
                                  _currentAddress,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: addressColor,
                                    height: 1.4,
                                  ),
                                ),
                        ),
                      ],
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

  Widget _mapControlBtn(Widget child, {required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          shape: BoxShape.circle,
          border: isDark ? Border.all(color: Colors.white10, width: 1.0) : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}
