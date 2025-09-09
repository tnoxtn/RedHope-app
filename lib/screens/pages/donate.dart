import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/screens/pages/details.dart';
import 'package:redhope/services/auth_service.dart';
import 'package:redhope/tools/nav_helper.dart';

class DonatePage extends StatefulWidget {
  const DonatePage({super.key});

  @override
  State<DonatePage> createState() => _DonatePageState();
}

class _DonatePageState extends State<DonatePage>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();

  List<Map<String, dynamic>> _allRequests = [];
  List<Map<String, dynamic>> _filteredRequests = [];

  Position? _currentPosition;
  String? _currentUid;

  late TabController _tabController;

  bool _isLoading = true;
  String? _errorMessage;

  // Correction factor to adjust distance
  final double _distanceCorrectionFactor = 1.206;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initializePage();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initializePage() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _getCurrentLocation();
      if (_currentPosition != null) {
        await _fetchBloodRequests();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable them.');
    }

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

    final position = await Geolocator.getCurrentPosition();
    if (mounted) {
      setState(() {
        _currentPosition = position;
      });
    }
  }

  Future<void> _fetchBloodRequests() async {
    if (_currentPosition == null) return;

    final requests = await _authService.getAllBloodRequests();
    final currentUser = _authService.getCurrentUser();
    _currentUid = currentUser?.uid;

    List<Map<String, dynamic>> processed = requests.map((request) {
      if (request['latitude'] == null || request['longitude'] == null) {
        return {
          ...request,
          'distanceInKm': double.infinity,
          'isMine': _currentUid != null && request['userId'] == _currentUid,
        };
      }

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

    processed = processed.where((r) {
      final d = r['distanceInKm'] as double?;
      final isMine = r['isMine'] ?? false;
      return isMine || (d != null && d != double.infinity && d <= 20.0);
    }).toList();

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

    if (mounted) {
      setState(() {
        _allRequests = requests;
        _filteredRequests = processed;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = context.appColors;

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

  Widget _buildRequestList(S s, AppPalette colors, {required String mode}) {
    List<Map<String, dynamic>> list = _filteredRequests;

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
              ? Center(child: CircularProgressIndicator(color: colors.primary))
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
                      : RefreshIndicator(
                          onRefresh: _initializePage,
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

  // ---- WIDGET MODIFIED to show progress ----
  Widget _buildRequestCard(
      Map<String, dynamic> request, S s, AppPalette colors) {
    final bool isCritical = request['isCritical'] ?? false;
    final requiredDate = (request['requiredDate'] as Timestamp).toDate();
    final bool isMine = request['isMine'] ?? false;

    // ---- NEW LOGIC: Get accepted vs total units ----
    final int acceptedUnits = request['acceptedUnits'] ?? 0;
    final String totalUnitsText = request['units'] ?? '0 Units';
    final String progressText = '$acceptedUnits / $totalUnitsText';

    String distanceText = 'Location unavailable';
    final distanceInKm = request['distanceInKm'] as double?;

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
        _initializePage();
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