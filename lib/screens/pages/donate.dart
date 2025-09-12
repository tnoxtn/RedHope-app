import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/screens/pages/details.dart';
import 'package:redhope/services/auth_service.dart';
import 'package:redhope/tools/nav_helper.dart';

// ---------------- MAIN SCREEN ----------------
class DonatePage extends StatefulWidget {
  const DonatePage({super.key});

  @override
  State<DonatePage> createState() => _DonatePageState();
}

class _DonatePageState extends State<DonatePage>
    with SingleTickerProviderStateMixin {
  // --- Services ---
  final AuthService _authService = AuthService();

  // --- Data storage ---
  List<Map<String, dynamic>> _allRequests = [];           // all requests from Firestore
  List<Map<String, dynamic>> _filteredRequests = [];      // filtered/sorted requests

  // --- Location & User ---
  Position? _currentPosition;                             // user’s current GPS
  String? _currentUid;                                    // current user ID

  // --- UI controls ---
  late TabController _tabController;                      // controls tabs: Donate / Check     
  // late means the variable will be initialized later, not immediately at declaration., Also TabController requires vsync

  // --- Loading/Error flags ---
  bool _isLoading = true;
  String? _errorMessage;

  // Correction factor to make distance calculation more accurate
  final double _distanceCorrectionFactor = 1.206;

  // --- Lifecycle methods ---
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);    // 2 tabs
    _initializePage();
  }

  @override
  void dispose() {
    _tabController.dispose();                                  // clean up controller
    super.dispose();
  }

  // ---------------- INITIALIZE PAGE ----------------
  Future<void> _initializePage() async {
    if (!mounted) return;                              // check widget still active
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _getCurrentLocation();                     // step 1: get GPS
      if (_currentPosition != null) {
        await _fetchBloodRequests();                   // step 2: fetch & process data
      }
    } catch (e) {                                      // Handle error
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  // ---------------- GET CURRENT LOCATION ----------------
  Future<void> _getCurrentLocation() async {
    // 1. Check if location services are enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable them.');
    }

    // 2. Check permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied.');
    }

    // 3. Get current position
    final position = await Geolocator.getCurrentPosition();
    if (mounted) {
      setState(() {
        _currentPosition = position;
      });
    }
  }

  // ---------------- FETCH BLOOD REQUESTS ----------------
  Future<void> _fetchBloodRequests() async {
    if (_currentPosition == null) return;

    // 1. Get requests + current user
    final requests = await _authService.getAllBloodRequests();
    final currentUser = _authService.getCurrentUser();
    _currentUid = currentUser?.uid;

    // 2. Process each request
    List<Map<String, dynamic>> processed = requests.map((request) {
      if (request['latitude'] == null || request['longitude'] == null) {
        return {
          ...request,
          'distanceInKm': double.infinity,
          'isMine': _currentUid != null && request['userId'] == _currentUid,
        };
      }

      // Calculate distance
      final requestLat = (request['latitude'] as num).toDouble();
      final requestLng = (request['longitude'] as num).toDouble();

      double distanceInMeters = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        requestLat,
        requestLng,
      );

      double distanceInKm =
          (distanceInMeters / 1000.0) * _distanceCorrectionFactor;

      return {
        ...request,
        'distanceInKm': distanceInKm,
        'isMine': _currentUid != null && request['userId'] == _currentUid,
      };
    }).toList();

    // 3. Filter requests (mine OR within 20 km)
    processed = processed.where((r) {
      final d = r['distanceInKm'] as double?;
      final isMine = r['isMine'] ?? false;
      return isMine || (d != null && d != double.infinity && d <= 20.0);
    }).toList();

    // 4. Sort requests → Critical first → Then nearest
    processed.sort((a, b) {
      final bool aCritical = a['isCritical'] ?? false;
      final bool bCritical = b['isCritical'] ?? false;

      if (aCritical != bCritical) {
        return bCritical ? 1 : -1;
      }

      final double aDist = a['distanceInKm'] ?? double.infinity;
      final double bDist = b['distanceInKm'] ?? double.infinity;
      return aDist.compareTo(bDist);
    });

    // 5. Save in state
    if (mounted) {  // if (mounted) checks if the widget is still alive before updating state.
      setState(() {
        _allRequests = requests;
        _filteredRequests = processed;
        _isLoading = false;
      });
    }
  }

  // ---------------- BUILD MAIN UI ----------------
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);                  // custom size helper
    final colors = context.appColors;         // custom theme

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Donate Blood',
          style: TextStyle(color: colors.text, fontFamily: "SGR"),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.icon),
        bottom: TabBar(
          controller: _tabController,
          labelColor: colors.primary,
          unselectedLabelColor: colors.textMuted,
          indicatorColor: colors.primary,
          labelStyle: const TextStyle(
              fontFamily: "SGR", fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: "Donate"),
            Tab(text: "Check Request"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRequestList(s, colors, mode: "donate"),
          _buildRequestList(s, colors, mode: "check"),
        ],
      ),
    );
  }

  // ---------------- BUILD REQUEST LIST ----------------
  Widget _buildRequestList(S s, AppPalette colors, {required String mode}) {
    List<Map<String, dynamic>> list = _filteredRequests;

    // Filter by mode
    if (mode == "donate") {
      list = list.where((r) => r['isMine'] != true).toList();
    } else if (mode == "check") {
      list = list.where((r) => r['isMine'] == true).toList();
    }

    return Column(
      children: [
        SizedBox(height: s.h * 0.022),
        Expanded(
          child: _isLoading
          // Case 1: Loading spinner
              ? Center(child: CircularProgressIndicator(color: colors.primary))
          // Case 2: Error message
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.primary,
                            fontFamily: 'SGR',
                            fontSize: s.sp(0.02),
                          ),
                        ),
                      ),
                    )
          // Case 3: Empty list
                  : list.isEmpty
                      ? Center(
                          child: Text(
                            mode == "check"
                                ? 'You have not created any active requests.'
                                : 'No requests found within 20 km.',
                            style: TextStyle(
                                fontFamily: 'SGR', color: colors.textMuted),
                          ),
                        )
          // Case 4: Show request list
                      : RefreshIndicator(
                          onRefresh: _initializePage,   // pull to refresh
                          child: ListView.builder(
                            padding:
                                EdgeInsets.symmetric(horizontal: s.wp(0.05)),
                            itemCount: list.length,
                            itemBuilder: (context, index) {
                              final request = list[index];
                              return _buildRequestCard(request, s, colors);
                            },
                          ),
                        ),
        ),

        // Show current location coordinates
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Text(
            _currentPosition != null
                ? "📍 Lat: ${_currentPosition!.latitude.toStringAsFixed(3)}, Lng: ${_currentPosition!.longitude.toStringAsFixed(3)}"
                : "Location not available",
            style: TextStyle(
              fontFamily: "SGR",
              fontSize: s.sp(0.018),
              color: colors.textMuted,
            ),
          ),
        )
      ],
    );
  }

  // ---------------- REQUEST CARD WIDGET ----------------
  Widget _buildRequestCard(
      Map<String, dynamic> request, S s, AppPalette colors) {
    // Check if the request is marked as critical (urgent case)
    final bool isCritical = request['isCritical'] ?? false;

    // Convert Firestore Timestamp into a normal DateTime
    final requiredDate = (request['requiredDate'] as Timestamp).toDate();

    // Flag to check if this request was created by the current user
    final bool isMine = request['isMine'] ?? false;

    // ---- Donation Progress ----
    // Number of units already accepted (confirmed donors)
    final int acceptedUnits = request['acceptedUnits'] ?? 0;

    // Total units required (string stored in Firestore, e.g., "2 Units")
    final String totalUnitsText = request['units'] ?? '0 Units';

    // Build a progress text like "1 / 3 Units"
    final String progressText = '$acceptedUnits / $totalUnitsText';

    // ---- Distance Text ----
    // Default if location not available
    String distanceText = 'Location unavailable';

    // Distance from current user in km (calculated earlier)
    final distanceInKm = request['distanceInKm'] as double?;

    // If distance is valid, build a human-readable text
    if (distanceInKm != null && distanceInKm != double.infinity) {
      if (distanceInKm < 0.1) {
        distanceText = 'Very close by';
      } else if (distanceInKm < 1) {
        distanceText = '${(distanceInKm * 1000).toStringAsFixed(0)} m away';
      } else {
        distanceText = '${distanceInKm.toStringAsFixed(1)} km away';
      }
    }

    return GestureDetector(
      onTap: () async {
        pushScreen(
          context,
          DetailsPage(
            requestData: request,
            currentUserPosition: _currentPosition!,
            isMine: isMine,
          ),
        );
        _initializePage();  // refresh after returning
      },
      child: Container(
        margin: EdgeInsets.only(bottom: s.hp(0.02)),
        padding: EdgeInsets.all(s.pad(0.025)),
        decoration: BoxDecoration(
          color: isCritical ? colors.textFieldBG.withOpacity(0.5) : colors.off,
          borderRadius: BorderRadius.circular(s.rad(0.04)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request['patientName'] ?? 'N/A',
                    style: TextStyle(
                      fontFamily: 'SGR',
                      fontWeight: FontWeight.bold,
                      fontSize: s.sp(0.028),
                      color: colors.text,
                    ),
                  ),
                  SizedBox(height: s.hp(0.003)),
                  // ---- MODIFIED TEXT: Display progress ----
                  Text(
                    '$progressText of ${request['bloodGroup']} (${request['bloodType']})',
                    style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.023),
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: s.hp(0.008)),
                  Text(
                    distanceText,
                    style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.02),
                      color: isCritical ? colors.text : colors.textMuted,
                    ),
                  ),
                  SizedBox(height: s.hp(0.003)),
                  Text(
                    'Required: ${DateFormat('dd MMM, yyyy').format(requiredDate)}',
                    style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.02),
                      color: isCritical ? colors.text : colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: colors.textMuted,
              size: s.sp(0.025),
            ),
          ],
        ),
      ),
    );
  }
}