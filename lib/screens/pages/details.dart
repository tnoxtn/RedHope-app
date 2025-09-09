import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/services/auth_service.dart';
import 'package:url_launcher/url_launcher.dart';

class DetailsPage extends StatefulWidget {
  final Map<String, dynamic> requestData;
  final Position currentUserPosition;
  final bool isMine;

  const DetailsPage({
    super.key,
    required this.requestData,
    required this.currentUserPosition,
    required this.isMine,
  });

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  final AuthService _authService = AuthService();
  final MapController _mapController = MapController();

  bool _isAcceptedByMe = false;
  bool _isProcessing = false;
  List<LatLng> _routePoints = [];

  @override
  Widget build(BuildContext context) {
    return widget.isMine ? _buildRequesterView() : _buildDonorView();
  }

  // --- Fetch shortest route from OSRM ---
  Future<List<LatLng>> _getRoute(LatLng start, LatLng end) async {
    final url =
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['routes'] != null &&
            data['routes'].isNotEmpty &&
            data['routes'][0]['geometry'] != null) {
          final coords = data['routes'][0]['geometry']['coordinates'] as List;
          return coords.map((c) => LatLng(c[1], c[0])).toList();
        }
      }
    } catch (e) {
      debugPrint("Route fetch error: $e");
    }
    return [];
  }

  // --- VIEW FOR A POTENTIAL DONOR ---
  Widget _buildDonorView() {
    final s = S.of(context);
    final colors = context.appColors;
    final requiredDate =
        (widget.requestData['requiredDate'] as Timestamp).toDate();

    final LatLng requesterPosition =
        LatLng(widget.requestData['latitude'], widget.requestData['longitude']);
    final LatLng donorPosition = LatLng(widget.currentUserPosition.latitude,
        widget.currentUserPosition.longitude);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text("Donate to ${widget.requestData['patientName']}",
            style: TextStyle(color: colors.text, fontFamily: "SGR")),
        centerTitle: true,
        backgroundColor: colors.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.icon),
      ),
      body: Column(
        children: [
          _buildDetailsSection(s, colors, requiredDate),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(s.rad(0.04)),
                child: FutureBuilder<List<LatLng>>(
                  future: _getRoute(donorPosition, requesterPosition),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                      _routePoints = snapshot.data!;
                    }
                    return FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: requesterPosition,
                        initialZoom: 14.0,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.nirvana.redhope',
                        ),
                        if (_routePoints.isNotEmpty)
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: _routePoints,
                                strokeWidth: 4.0,
                                color: Colors.black, // black polyline
                              ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              width: 80.0,
                              height: 80.0,
                              point: requesterPosition,
                              child: Icon(Icons.location_on,
                                  color: colors.primary, size: 40),
                            ),
                            Marker(
                              width: 80.0,
                              height: 80.0,
                              point: donorPosition,
                              child: Icon(Icons.circle,
                                  color: Colors.black, size: 20),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          _buildDonorActionBar(s, colors),
        ],
      ),
    );
  }

  // --- VIEW FOR REQUEST CREATOR ---
  Widget _buildRequesterView() {
    return Scaffold(
      backgroundColor: context.appColors.bg,
      appBar: AppBar(
        title: Text("Your Request Status",
            style: TextStyle(color: context.appColors.text, fontFamily: "SGR")),
        centerTitle: true,
        backgroundColor: context.appColors.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: context.appColors.icon),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _authService.getAcceptanceStatus(widget.requestData['id']),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return _buildPendingView(S.of(context), context.appColors);
          }

          final acceptanceData =
              snapshot.data!.data() as Map<String, dynamic>;
          return _buildAcceptedView(
              S.of(context), context.appColors, acceptanceData);
        },
      ),
    );
  }

  // --- HELPER WIDGETS ---
  Widget _buildDetailsSection(S s, AppPalette colors, DateTime requiredDate) {
    return Padding(
      padding: EdgeInsets.all(s.pad(0.03)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.requestData['units']} (${widget.requestData['bloodType']})',
              style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.025),
                  color: colors.text)),
          SizedBox(height: s.hp(0.01)),
          Text(
              'Location: ${widget.requestData['distanceInKm'].toStringAsFixed(1)} km away',
              style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.02),
                  color: colors.textMuted)),
          Text('Required: ${DateFormat('dd MMM, yyyy').format(requiredDate)}',
              style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.02),
                  color: colors.textMuted)),
          if (widget.requestData['notes'] != null &&
              widget.requestData['notes'].isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: s.hp(0.01)),
              child: Text('Notes: ${widget.requestData['notes']}',
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.02),
                      color: colors.textMuted)),
            ),
        ],
      ),
    );
  }

  Widget _buildDonorActionBar(S s, AppPalette colors) {
    return Padding(
      padding: EdgeInsets.all(s.pad(0.03)),
      child: ElevatedButton(
        onPressed: _isProcessing ? null : _toggleAcceptance,
        style: ElevatedButton.styleFrom(
          backgroundColor: _isAcceptedByMe ? Colors.redAccent : Colors.green,
          foregroundColor: Colors.white,
          minimumSize: Size(double.infinity, s.hp(0.07)),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(s.rad(0.03))),
        ),
        child: _isProcessing
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(_isAcceptedByMe ? 'Cancel' : 'Accept',
                style: TextStyle(
                    fontFamily: 'SGR',
                    fontSize: s.sp(0.025),
                    fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildPendingView(S s, AppPalette colors) {
    final requiredDate =
        (widget.requestData['requiredDate'] as Timestamp).toDate();
    final LatLng requesterPosition =
        LatLng(widget.requestData['latitude'], widget.requestData['longitude']);

    return Column(
      children: [
        _buildDetailsSection(s, colors, requiredDate),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(s.rad(0.04)),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: requesterPosition,
                  initialZoom: 14.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.nirvana.redhope',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: requesterPosition,
                        child: Icon(Icons.location_on,
                            color: colors.primary, size: 40),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: s.hp(0.025)),
          margin: EdgeInsets.all(s.pad(0.03)),
          decoration: BoxDecoration(
              color: Colors.blueGrey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(s.rad(0.03))),
          child: Text("Request Pending",
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.025),
                  color: colors.textMuted,
                  fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildAcceptedView(
      S s, AppPalette colors, Map<String, dynamic> acceptanceData) {
    final requiredDate =
        (widget.requestData['requiredDate'] as Timestamp).toDate();
    final donorLat = acceptanceData['donorLatitude'];
    final donorLng = acceptanceData['donorLongitude'];
    final reqLat = widget.requestData['latitude'];
    final reqLng = widget.requestData['longitude'];

    double distanceInKm = 0;
    if (donorLat != null &&
        donorLng != null &&
        reqLat != null &&
        reqLng != null) {
      distanceInKm = (Geolocator.distanceBetween(
                  donorLat, donorLng, reqLat, reqLng) /
              1000) *
          1.206;
    }

    return Column(
      children: [
        _buildDetailsSection(s, colors, requiredDate),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(s.rad(0.04)),
              child: FutureBuilder<List<LatLng>>(
                future: _getRoute(
                    LatLng(donorLat, donorLng), LatLng(reqLat, reqLng)),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                    _routePoints = snapshot.data!;
                  }
                  return FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(reqLat, reqLng),
                      initialZoom: 14.0,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.nirvana.redhope',
                      ),
                      if (_routePoints.isNotEmpty)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _routePoints,
                              strokeWidth: 4.0,
                              color: Colors.black, // black polyline
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(reqLat, reqLng),
                            child: Icon(Icons.location_on,
                                color: colors.primary, size: 40),
                          ),
                          Marker(
                            point: LatLng(donorLat, donorLng),
                            child:
                                Icon(Icons.circle, color: Colors.black, size: 20),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.all(s.pad(0.03)),
          margin: EdgeInsets.all(s.pad(0.03)),
          decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(s.rad(0.03))),
          child: Column(
            children: [
              Text("Accepted!",
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.03),
                      color: Colors.green.shade800,
                      fontWeight: FontWeight.bold)),
              SizedBox(height: s.hp(0.01)),
              Text(acceptanceData['donorName'] ?? 'Donor',
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.025),
                      color: colors.text)),
              Text('${distanceInKm.toStringAsFixed(1)} km away',
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.02),
                      color: colors.textMuted)),
              SizedBox(height: s.hp(0.02)),
              ElevatedButton(
                onPressed: () => _makePhoneCall(acceptanceData['donorPhone']),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, s.hp(0.07)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(s.rad(0.03))),
                ),
                child: Text('Call',
                    style: TextStyle(
                        fontFamily: 'SGR',
                        fontSize: s.sp(0.025),
                        fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ],
    );
  }

  // --- LOGIC METHODS ---
  void _toggleAcceptance() async {
    setState(() => _isProcessing = true);
    try {
      if (_isAcceptedByMe) {
        await _authService.cancelAcceptance(widget.requestData['id']);
      } else {
        await _authService.acceptRequest(
            widget.requestData, widget.currentUserPosition);
      }
      setState(() => _isAcceptedByMe = !_isAcceptedByMe);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

 Future<void> _makePhoneCall(String? phoneNumber) async {
  if (phoneNumber == null || phoneNumber.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Contact number is not available.')),
    );
    return;
  }

  final Uri launchUri = Uri(
    scheme: 'tel',
    path: phoneNumber,
  );

  try {
    if (!await launchUrl(launchUri, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch call to $phoneNumber')),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error launching call: $e')),
    );
  }
}

}
