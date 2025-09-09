import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/screens/pages/details.dart';
import 'package:redhope/services/auth_service.dart';
import 'package:redhope/tools/nav_helper.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final AuthService _authService = AuthService();

  List<Map<String, dynamic>> _historyRequests = [];
  Position? _currentPosition;

  bool _isLoading = true;
  String? _errorMessage;

  final double _distanceCorrectionFactor = 1.206;

  @override
  void initState() {
    super.initState();
    _initializePage();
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
        await _fetchHistoryRequests();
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
      throw Exception('Location services are disabled.');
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

  Future<void> _fetchHistoryRequests() async {
    if (_currentPosition == null) return;

    final requests = await _authService.getHistoryRequests();

    List<Map<String, dynamic>> processed = requests.map((request) {
      if (request['latitude'] == null || request['longitude'] == null) {
        return {...request, 'distanceInKm': double.infinity};
      }

      final requestLat = (request['latitude'] as num).toDouble();
      final requestLng = (request['longitude'] as num).toDouble();

      double distanceInMeters = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        requestLat,
        requestLng,
      );

      double distanceInKm = (distanceInMeters / 1000.0) * _distanceCorrectionFactor;

      return {...request, 'distanceInKm': distanceInKm};
    }).toList();

    if (mounted) {
      setState(() {
        _historyRequests = processed;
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
          'History',
          style: TextStyle(color: colors.text, fontFamily: "SGR"),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        elevation: 0,
        automaticallyImplyLeading: false, 
      ),
      body: _buildRequestList(s, colors),
    );
  }

  Widget _buildRequestList(S s, AppPalette colors) {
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
                  : _historyRequests.isEmpty
                      ? Center(
                          child: Text(
                            'No completed requests found.',
                            style: TextStyle(
                                fontFamily: 'SGR', color: colors.textMuted),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _initializePage,
                          child: ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
                            itemCount: _historyRequests.length,
                            itemBuilder: (context, index) {
                              final request = _historyRequests[index];
                              return _buildRequestCard(request, s, colors);
                            },
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildRequestCard(
      Map<String, dynamic> request, S s, AppPalette colors) {
    final bool isCritical = request['isCritical'] ?? false;
    final requiredDate = (request['requiredDate'] as Timestamp).toDate();
    final int acceptedUnits = request['acceptedUnits'] ?? 0;
    final String totalUnitsText = request['units'] ?? '0 Units';
    final String progressText = '$acceptedUnits / $totalUnitsText';

    return GestureDetector(
      onTap: () async {
        if (_currentPosition == null) return;
         pushScreen(
          context,
          DetailsPage(
            requestData: request,
            currentUserPosition: _currentPosition!,
            isMine: true,
          ),
        );
        _initializePage();
      },
      child: Container(
        margin: EdgeInsets.only(bottom: s.hp(0.02)),
        padding: EdgeInsets.all(s.pad(0.025)),
        decoration: BoxDecoration(
          color: colors.off.withOpacity(0.7),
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
                    'Completed on: ${DateFormat('dd MMM, yyyy').format(requiredDate)}',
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
              Icons.check_circle,
              color: Colors.green,
              size: s.sp(0.035),
            ),
          ],
        ),
      ),
    );
  }
}