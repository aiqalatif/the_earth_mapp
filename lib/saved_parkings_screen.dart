import 'package:flutter/material.dart';
import 'services/firebase_service.dart';

class SavedParkingsScreen extends StatefulWidget {
  const SavedParkingsScreen({super.key});

  @override
  State<SavedParkingsScreen> createState() => _SavedParkingsScreenState();
}

class _SavedParkingsScreenState extends State<SavedParkingsScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF121212) : Colors.white;
    final textDarkColor = isDark ? Colors.white : Colors.black;
    final searchBg = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);
    final dividerColor = isDark ? Colors.white10 : const Color(0xFFF3F4F6);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: FirebaseService.instance.getParkingSpotStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: scaffoldBg,
            body: const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF1E8278),
              ),
            ),
          );
        }

        final allParkings = snapshot.data ?? [];
        final filteredParkings = allParkings.where((p) {
          final name = (p['name'] ?? '').toString().toLowerCase();
          final loc = (p['location'] ?? '').toString().toLowerCase();
          final query = _searchQuery.toLowerCase();
          return name.contains(query) || loc.contains(query);
        }).toList();

        return Scaffold(
          backgroundColor: scaffoldBg,
          appBar: AppBar(
            backgroundColor: scaffoldBg,
            elevation: 0,
            scrolledUnderElevation: 0,
            leadingWidth: 48,
            leading: Padding(
              padding: const EdgeInsets.only(left: 8.0),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: textDarkColor,
                  size: 22,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            title: _isSearchExpanded
                ? Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: searchBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val;
                        });
                      },
                      style: TextStyle(fontSize: 15, color: textDarkColor),
                      decoration: InputDecoration(
                        hintText: 'Search parkings...',
                        hintStyle: const TextStyle(
                            color: Color(0xFF9CA3AF), fontSize: 14),
                        border: InputBorder.none,
                        prefixIcon: const Icon(Icons.search,
                            size: 18, color: Colors.grey),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.close,
                              size: 16, color: Colors.grey),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                              _isSearchExpanded = false;
                            });
                          },
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  )
                : Text(
                    'Saved Parkings',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textDarkColor,
                      letterSpacing: -0.2,
                    ),
                  ),
            centerTitle: false,
            actions: [
              if (!_isSearchExpanded)
                IconButton(
                  icon: Icon(
                    Icons.search_rounded,
                    color: textDarkColor,
                    size: 26,
                  ),
                  onPressed: () {
                    setState(() {
                      _isSearchExpanded = true;
                    });
                  },
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 12),
                Expanded(
                  child: filteredParkings.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (allParkings.isEmpty) ...[
                                Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 90,
                                      height: 90,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFF1E8278),
                                          width: 4.5,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'P',
                                        style: TextStyle(
                                          fontSize: 48,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF1E8278),
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: -6,
                                      left: -10,
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF121212) : Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.directions_car_filled_rounded,
                                          color: Color(0xFF1E8278),
                                          size: 36,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  'No Parking Location Saved',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: textDarkColor,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ] else ...[
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 64,
                                  color: Color(0xFF9CA3AF),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No results found for "$_searchQuery"',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: filteredParkings.length,
                          separatorBuilder: (context, index) => Divider(
                            color: dividerColor,
                            height: 1,
                            thickness: 1,
                          ),
                          itemBuilder: (context, index) {
                            final parking = filteredParkings[index];
                            return _buildParkingTile(parking);
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildParkingTile(Map<String, dynamic> parking) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textDarkColor = isDark ? Colors.white : const Color(0xFF111111);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF888888);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Red location pin icon on the left
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            child: const Icon(
              Icons.location_on,
              color: Color(0xFFE53935), // Red pin
              size: 28,
            ),
          ),
          const SizedBox(width: 14),

          // Central details column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  parking['name'] ?? 'Parking Spot',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textDarkColor,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  parking['location'] ?? '',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: subtitleColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Trailing three horizontal lines menu icon
          IconButton(
            icon: Icon(
              Icons.menu_rounded,
              color: textDarkColor,
              size: 24,
            ),
            onPressed: () {
              _showOptionsSheet(parking);
            },
          ),
        ],
      ),
    );
  }

  void _showOptionsSheet(Map<String, dynamic> parking) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textDarkColor = isDark ? Colors.white : const Color(0xFF111111);

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    parking['name'] ?? 'Parking Spot',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textDarkColor,
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading:
                      const Icon(Icons.map_outlined, color: Color(0xFF1E8278)),
                  title: Text('Show on Map',
                      style: TextStyle(fontWeight: FontWeight.w600, color: textDarkColor)),
                  onTap: () {
                    Navigator.pop(context);
                    // Pop saved parking screen and optionally return position to map
                    Navigator.pop(context, parking);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.share_outlined,
                      color: Color(0xFF1E8278)),
                  title: Text('Share Location',
                      style: TextStyle(fontWeight: FontWeight.w600, color: textDarkColor)),
                  onTap: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Copied location to clipboard: ${parking['location']}'),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline, color: Colors.redAccent),
                  title: const Text('Delete Parking Spot',
                      style: TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w600)),
                  onTap: () async {
                    final String? docId = parking['id'] as String?;
                    if (docId != null) {
                      try {
                        await FirebaseService.instance.deleteParkingSpot(docId);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to delete: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    }
                    if (context.mounted) Navigator.pop(context);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Parking spot deleted.'),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: Colors.redAccent,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
