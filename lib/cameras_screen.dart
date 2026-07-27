// lib/cameras_screen.dart

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'services/google_maps_service.dart';
import 'services/location_service.dart';
import 'services/location_webcam_service.dart';
import 'services/camera_service.dart';

class CamerasScreen extends StatefulWidget {
  const CamerasScreen({super.key});

  @override
  State<CamerasScreen> createState() => _CamerasScreenState();
}

class _CamerasScreenState extends State<CamerasScreen> {
  int _currentIndex = 0;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // Selection mode variables for the History tab
  bool _isSelectMode = false;
  final Set<String> _selectedHistoryIds = {};

  // Custom height for the bottom navigation bar
  final double _bottomNavBarHeight = 76.0;

  bool _isLoadingLocation = true;
  LatLng? _userLocation;
  List<Map<String, dynamic>> _camerasList = [];

  // List of categories for category tab
  final List<Map<String, dynamic>> _categories = [
    {
      'name': 'Space',
      'count': 1,
      'imageUrl': 'https://images.unsplash.com/photo-1614728894747-a83421e2b9c9?w=500&auto=format&fit=crop&q=80',
    },
    {
      'name': 'City View',
      'count': 2,
      'imageUrl': 'https://images.unsplash.com/photo-1477959858617-67f85cf4f1df?w=500&auto=format&fit=crop&q=80',
    },
    {
      'name': 'Beaches',
      'count': 1,
      'imageUrl': 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=500&auto=format&fit=crop&q=80',
    },
    {
      'name': 'Animals',
      'count': 2,
      'imageUrl': 'https://images.unsplash.com/photo-1484406566174-9da000fda645?w=500&auto=format&fit=crop&q=80',
    },
    {
      'name': 'Nature',
      'count': 3,
      'imageUrl': 'https://images.unsplash.com/photo-1441974231531-c6227db76b6e?w=500&auto=format&fit=crop&q=80',
    },
    {
      'name': 'Concerts',
      'count': 1,
      'imageUrl': 'https://images.unsplash.com/photo-1506157786151-b8491531f063?w=500&auto=format&fit=crop&q=80',
    },
  ];

  // History list
  final List<Map<String, dynamic>> _historyCameras = [];

  @override
  void initState() {
    super.initState();
    _initLocationAndCameras();
  }

  Future<void> _initLocationAndCameras() async {
    if (!mounted) return;
    setState(() {
      _isLoadingLocation = true;
    });
    try {
      final rawCameras = await CameraService.instance.getCameras();
      final location = await LocationService.getCurrentLocation();
      if (mounted) {
        setState(() {
          _userLocation = location;
          _camerasList = LocationWebcamService.getNearbyCameras(location, rawCameras);
          
          // Populate history from dynamic items
          _historyCameras.clear();
          if (_camerasList.isNotEmpty) {
            final int maxHistory = _camerasList.length > 4 ? 4 : _camerasList.length;
            for (int i = 0; i < maxHistory; i++) {
              _historyCameras.add(_camerasList[i]);
            }
          }
          _isLoadingLocation = false;
        });
      }
    } catch (e) {
      debugPrint('Failed to load location-aware cameras: $e');
      try {
        final rawCameras = await CameraService.instance.getCameras();
        if (mounted) {
          setState(() {
            _camerasList = rawCameras;
            _isLoadingLocation = false;
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _isLoadingLocation = false;
          });
        }
      }
    }
  }

  void _toggleFavorite(String id) async {
    await CameraService.instance.toggleFavorite(id);
    // Refresh the list from the service to correctly sync state across variables
    final refreshedList = await CameraService.instance.getCameras();
    setState(() {
      if (_userLocation != null) {
        _camerasList = LocationWebcamService.getNearbyCameras(_userLocation!, refreshedList);
      } else {
        _camerasList = refreshedList;
      }
      
      // Sync history item favorite status
      for (var cam in _historyCameras) {
        if (cam['id'] == id) {
          cam['isFavorite'] = !cam['isFavorite'];
        }
      }
    });
  }

  List<Map<String, dynamic>> _getFilteredCameras() {
    if (_searchQuery.isEmpty) {
      return _camerasList;
    }
    return _camerasList
        .where((cam) =>
            cam['name'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
            cam['countryName'].toString().toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF121212) : Colors.white;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ── Dynamic Header ──
            _buildHeader(),

            // ── Main Body Switcher ──
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  _buildCamerasTab(),
                  _buildCategoriesTab(),
                  _buildFavoritesTab(),
                  _buildHistoryTab(),
                ],
                ),
            ),

            // ── Custom Bottom Navigation Bar ──
            _buildCustomBottomNavBar(),
          ],
        ),
      ),
    );
  }

  // ── Dynamic Header Widget ──────────────────────────────────────────────────
  Widget _buildHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textDarkColor = isDark ? Colors.white : const Color(0xFF1F1F1F);
    final inputBg = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF3F4F6);

    if (_currentIndex == 0) {
      // 1. Cameras Tab: Search Bar Header Matching Mockup 1 + Custom Stream Adder Button
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(
                Icons.chevron_left_rounded,
                size: 36,
                color: textDarkColor,
              ),
              splashRadius: 24,
            ),
            Expanded(
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                  style: TextStyle(
                    fontSize: 16,
                    color: textDarkColor,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search here',
                    hintStyle: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF9CA3AF),
                      fontWeight: FontWeight.w400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF9CA3AF),
                      size: 22,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Color(0xFF9CA3AF), size: 18),
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _searchQuery = '';
                              });
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF1E7E6C), size: 28),
              onPressed: _showAddCustomCameraDialog,
              splashRadius: 24,
              tooltip: 'Add Custom Stream',
            ),
          ],
        ),
      );
    } else if (_currentIndex == 3 && _isSelectMode) {
      // 2. Selection Mode Header (Specifically for History Tab as shown in Figma)
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      _isSelectMode = false;
                      _selectedHistoryIds.clear();
                    });
                  },
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    size: 36,
                    color: textDarkColor,
                  ),
                  splashRadius: 24,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_selectedHistoryIds.length} Selected',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: textDarkColor,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            IconButton(
              onPressed: _selectedHistoryIds.isEmpty
                  ? null
                  : () {
                      // Delete selected items from history
                      setState(() {
                        _historyCameras.removeWhere(
                          (cam) => _selectedHistoryIds.contains(cam['id']),
                        );
                        _selectedHistoryIds.clear();
                        _isSelectMode = false;
                      });
                      ScaffoldMessenger.of(context).clearSnackBars();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Selected items deleted from History.'),
                          backgroundColor: const Color(0xFF1E7E6C),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      );
                    },
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 28,
                color: _selectedHistoryIds.isEmpty ? const Color(0xFF9CA3AF) : Colors.redAccent,
              ),
              splashRadius: 24,
            ),
          ],
        ),
      );
    } else {
      // 3. Categories, Favorites, and Standard History Header (Mockup 2 & Figma Dropdown)
      String title = '';
      if (_currentIndex == 1) title = 'Categories';
      if (_currentIndex == 2) title = 'Favorites';
      if (_currentIndex == 3) title = 'History';

      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      _currentIndex = 0;
                    });
                  },
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    size: 36,
                    color: textDarkColor,
                  ),
                  splashRadius: 24,
                ),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: textDarkColor,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            // PopupMenuButton on right to exactly mirror the Figma menu overlay dropdown!
            _currentIndex == 3
                ? PopupMenuButton<String>(
                    elevation: 8,
                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    icon: Image.asset(
                      'assets/menu.png',
                      width: 24,
                      height: 24,
                      color: textDarkColor,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.menu_rounded,
                          size: 28,
                          color: textDarkColor,
                        );
                      },
                    ),
                    onSelected: (value) {
                      if (value == 'select') {
                        setState(() {
                          _isSelectMode = true;
                          _selectedHistoryIds.clear();
                        });
                      } else if (value == 'delete_all') {
                        // Delete all logic
                        setState(() {
                          _historyCameras.clear();
                          _isSelectMode = false;
                          _selectedHistoryIds.clear();
                        });
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('All viewing history cleared.'),
                            backgroundColor: Colors.redAccent,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        );
                      }
                    },
                    itemBuilder: (BuildContext context) => [
                      PopupMenuItem<String>(
                        value: 'select',
                        child: Row(
                          children: [
                            Icon(Icons.check_box_outlined, color: isDark ? Colors.white70 : Colors.grey[700], size: 20),
                            const SizedBox(width: 12),
                            Text(
                              'Select',
                              style: TextStyle(
                                fontSize: 15,
                                color: isDark ? Colors.white : Colors.grey[800],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete_all',
                        child: Row(
                          children: [
                            const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                            const SizedBox(width: 12),
                            const Text(
                              'Delete All',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : IconButton(
                    onPressed: () => _showTabMenuOptions(title),
                    icon: Image.asset(
                      'assets/menu.png',
                      width: 24,
                      height: 24,
                      color: textDarkColor,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.menu_rounded,
                          size: 28,
                          color: textDarkColor,
                        );
                      },
                    ),
                    splashRadius: 24,
                  ),
          ],
        ),
      );
    }
  }

  // ── Show Standard Tab Options Sheet (For Categories/Favorites) ────────────────
  void _showTabMenuOptions(String title) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title Actions',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
                const SizedBox(height: 18),
                if (title == 'Favorites') ...[
                  ListTile(
                    leading: const Icon(Icons.heart_broken_outlined, color: Colors.redAccent),
                    title: const Text('Reset All Favorites', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600)),
                    onTap: () {
                      setState(() {
                        for (var cam in _camerasList) {
                          cam['isFavorite'] = false;
                        }
                      });
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Favorites reset successfully.'),
                          backgroundColor: Colors.redAccent,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      );
                    },
                  ),
                ],
                ListTile(
                  leading: const Icon(Icons.sort_by_alpha_rounded, color: Color(0xFF1E7E6C)),
                  title: const Text('Sort Alphabetically'),
                  onTap: () {
                    setState(() {
                      if (title == 'Favorites') {
                        // Custom sort can be processed
                      }
                    });
                    Navigator.pop(context);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.close_rounded, color: Color(0xFF6B7280)),
                  title: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Tab 1: Cameras Grid ────────────────────────────────────────────────────
  Widget _buildCamerasTab() {
    if (_isLoadingLocation && _searchQuery.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF1E7E6C)),
            const SizedBox(height: 16),
            Text(
              'Detecting nearby cameras...',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      );
    }

    final filteredList = _getFilteredCameras();

    if (filteredList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No cameras found for "$_searchQuery"',
              style: TextStyle(fontSize: 16, color: Colors.grey[500], fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.82,
      ),
      itemCount: filteredList.length,
      itemBuilder: (context, index) {
        final camera = filteredList[index];
        return _buildCameraCard(camera, isHistoryTab: false);
      },
    );
  }

  Widget _buildCategoriesTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 18,
        childAspectRatio: 0.84,
      ),
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final cat = _categories[index];
        return GestureDetector(
          onTap: () {
            setState(() {
              _searchQuery = cat['name'] == 'City View' ? 'South Africa' : cat['name'];
              _searchController.text = _searchQuery;
              _currentIndex = 0; // jump back to camera tab with filtered results
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(20),
              border: isDark ? Border.all(color: Colors.white10, width: 1.0) : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.015),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image.network(
                            cat['imageUrl'],
                            fit: BoxFit.cover,
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 26,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                  ),
                  child: Text(
                    cat['name'],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF1F2937),
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Tab 3: Favorites ───────────────────────────────────────────────────────
  Widget _buildFavoritesTab() {
    final favoritesList = _camerasList.where((cam) => cam['isFavorite'] == true).toList();

    if (favoritesList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.favorite_border_rounded, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No favorites added yet',
              style: TextStyle(fontSize: 16, color: Colors.grey[500], fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.82,
      ),
      itemCount: favoritesList.length,
      itemBuilder: (context, index) {
        final camera = favoritesList[index];
        return _buildCameraCard(camera, isHistoryTab: false);
      },
    );
  }

  // ── Tab 4: History Grid (Supports Selection checkboxes from Figma) ─────────
  Widget _buildHistoryTab() {
    if (_historyCameras.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_rounded, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No history recorded yet',
              style: TextStyle(fontSize: 16, color: Colors.grey[500], fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.82,
      ),
      itemCount: _historyCameras.length,
      itemBuilder: (context, index) {
        final camera = _historyCameras[index];
        return _buildCameraCard(camera, isHistoryTab: true);
      },
    );
  }

  // ── Reusable Grid Stream Card Widget ─────────────────────────────────────────
  Widget _buildCameraCard(Map<String, dynamic> camera, {required bool isHistoryTab}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFav = camera['isFavorite'] as bool;
    final id = camera['id'] as String;
    final isSelected = _selectedHistoryIds.contains(id);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(20),
        border: isDark ? Border.all(color: Colors.white10, width: 1.0) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image View with Play Overlay
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.network(
                          camera['imageUrl'] ?? camera['fallbackImageUrl'] ?? 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=800',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Image.network(
                              camera['fallbackImageUrl'] ?? 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=800',
                              fit: BoxFit.cover,
                              errorBuilder: (context, e, s) => Container(
                                color: Colors.grey[200],
                                child: const Icon(Icons.broken_image_rounded, color: Colors.grey),
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              color: Colors.grey[100],
                              child: const Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1E7E6C)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      // Play overlay button (Hidden/Disabled in selection mode)
                      if (!(_isSelectMode && isHistoryTab))
                        Center(
                          child: GestureDetector(
                            onTap: () {
                              if (!_historyCameras.any((element) => element['id'] == id)) {
                                setState(() {
                                  _historyCameras.insert(0, camera);
                                });
                              }
                              Navigator.pushNamed(
                                context,
                                '/live_stream_player',
                                arguments: camera,
                              );
                            },
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.55),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white24, width: 1.5),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Details & Meta info bottom section
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Flags & Heart row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // circular flag emoji wrapper
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.08),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: ClipOval(
                              child: Text(
                                camera['flagEmoji'] ?? '📹',
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                          // action buttons (Heart and delete custom)
                          if (!(_isSelectMode && isHistoryTab))
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (camera['isCustom'] == true)
                                  GestureDetector(
                                    onTap: () => _deleteCustomCamera(id),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 4),
                                      child: Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.redAccent,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                GestureDetector(
                                  onTap: () => _toggleFavorite(id),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                      color: isFav ? const Color(0xFFFF2D55) : const Color(0xFF9CA3AF),
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            const SizedBox(width: 28, height: 28),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Camera Stream Title
                      Text(
                        camera['name'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : const Color(0xFF1F2937),
                        ),
                      ),
                      if (camera['distance'] != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.near_me_outlined,
                              size: 11,
                              color: Color(0xFF1E7E6C),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              camera['id'] == '7'
                                  ? 'In Orbit'
                                  : '${(camera['distance'] as double).toStringAsFixed(1)} km away',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF1E7E6C),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            // Checkbox Selection Overlay (renders over the top left image area in select mode, matching Figma)
            if (_isSelectMode && isHistoryTab)
              Positioned.fill(
                child: Material(
                  color: isSelected ? const Color(0xFF1E7E6C).withOpacity(0.08) : Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedHistoryIds.remove(id);
                        } else {
                          _selectedHistoryIds.add(id);
                        }
                      });
                    },
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? const Color(0xFF1E7E6C) : Colors.black26,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 14,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Custom Height Bottom Navigation Bar Widget ─────────────────────────────
  Widget _buildCustomBottomNavBar() {
    final double safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final activeColor = const Color(0xFF1E7E6C); // Premium green/teal
    final inactiveColor = const Color(0xFF9CA3AF); // Slate/Grey

    return Container(
      width: double.infinity,
      height: _bottomNavBarHeight + safeAreaBottom,
      padding: EdgeInsets.only(bottom: safeAreaBottom),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavBarItem(
            index: 0,
            label: 'Cameras',
            assetName: 'assets/cam.png',
            fallbackIcon: Icons.videocam_outlined,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
          ),
          _buildNavBarItem(
            index: 1,
            label: 'Categories',
            assetName: 'assets/categories.png',
            fallbackIcon: Icons.grid_view_rounded,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
          ),
          _buildNavBarItem(
            index: 2,
            label: 'Favorites',
            assetName: 'assets/heart.png',
            fallbackIcon: Icons.favorite_border_rounded,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
          ),
          _buildNavBarItem(
            index: 3,
            label: 'History',
            assetName: 'assets/clock.png',
            fallbackIcon: Icons.history_rounded,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
          ),
        ],
      ),
    );
  }

  Widget _buildNavBarItem({
    required int index,
    required String label,
    required String assetName,
    required IconData fallbackIcon,
    required Color activeColor,
    required Color inactiveColor,
  }) {
    final bool isActive = _currentIndex == index;
    final color = isActive ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _currentIndex = index;
            // Exit selection mode automatically when leaving history tab
            if (_currentIndex != 3) {
              _isSelectMode = false;
              _selectedHistoryIds.clear();
            }
            // Clear search query unless it's the Cameras view to let users view categories cleanly
            if (_currentIndex != 0) {
              _searchQuery = '';
              _searchController.clear();
            }
          });
        },
        splashColor: activeColor.withOpacity(0.05),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              assetName,
              width: 24,
              height: 24,
              color: color,
              errorBuilder: (context, error, stackTrace) {
                return Icon(
                  fallbackIcon,
                  size: 24,
                  color: color,
                );
              },
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteCustomCamera(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Custom Stream', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to delete this custom video stream?'),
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
      await CameraService.instance.deleteCustomCamera(id);
      _initLocationAndCameras(); // reload
    }
  }

  void _showAddCustomCameraDialog() {
    final formKey = GlobalKey<FormState>();
    String name = '';
    String videoUrl = '';
    double latitude = 0.0;
    double longitude = 0.0;
    String category = 'Custom';

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Add Live Webcam Feed',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Color(0xFF111111)),
          ),
          content: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Stream Name',
                      hintText: 'e.g. London Traffic Cam',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a name' : null,
                    onSaved: (v) => name = v!.trim(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Video Stream URL (MP4/M3U8)',
                      hintText: 'https://...',
                    ),
                    keyboardType: TextInputType.url,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Please enter a URL';
                      if (!v.trim().startsWith('http://') && !v.trim().startsWith('https://')) {
                        return 'Must start with http:// or https://';
                      }
                      return null;
                    },
                    onSaved: (v) => videoUrl = v!.trim(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                            hintText: 'e.g. 51.5074',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter Lat';
                            final n = double.tryParse(v);
                            if (n == null || n < -90 || n > 90) return 'Invalid lat';
                            return null;
                          },
                          onSaved: (v) => latitude = double.parse(v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                            hintText: 'e.g. -0.1278',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter Lng';
                            final n = double.tryParse(v);
                            if (n == null || n < -180 || n > 180) return 'Invalid lng';
                            return null;
                          },
                          onSaved: (v) => longitude = double.parse(v!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: ['City View', 'Traffic', 'Beaches', 'European Street', 'Space', 'Custom']
                        .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) category = v;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  formKey.currentState!.save();
                  Navigator.pop(context);
                  await CameraService.instance.addCustomCamera(
                    name: name,
                    latitude: latitude,
                    longitude: longitude,
                    videoUrl: videoUrl,
                    category: category,
                  );
                  _initLocationAndCameras(); // reload
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Custom stream "$name" added successfully!'),
                      backgroundColor: const Color(0xFF1E7E6C),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E7E6C),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Add Stream', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
