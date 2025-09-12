import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';  // flutter_map package (a Leaflet-like map widget for Flutter).
import 'package:geolocator/geolocator.dart';  // Geolocation utilities (e.g., Position, Geolocator.distanceBetween).
import 'package:http/http.dart' as http;  //  http client for making HTTP requests (used for routing/OSRM call).
import 'package:intl/intl.dart';       // Internationalization utilities — used here to format dates.
import 'package:latlong2/latlong.dart';   // LatLng type used by flutter_map.
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/services/auth_service.dart';
import 'package:url_launcher/url_launcher.dart';  // Launching phone calls (tel:) and other external URIs.

class DetailsPage extends StatefulWidget {
  final Map<String, dynamic> requestData;         // Blood request info from Firestore
  final Position currentUserPosition;             // Current GPS of user
  final bool isMine;                              // If request belongs to me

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
  final AuthService _authService = AuthService();                 // Handles Firebase auth & acceptances
  final PageController _pageController = PageController();        // For donor list paging

  bool _isAcceptedByMe = false;                                   // Did I accept this request?
  bool _isProcessing = false;                                     // Show loading when API is being called

  @override
  void initState() {
    super.initState();
    if (!widget.isMine) {
      _checkIfAcceptedByMe();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _checkIfAcceptedByMe() async {
    setState(() => _isProcessing = true);
    final accepted = await _authService.isRequestAcceptedByCurrentUser(widget.requestData['id']);
    if (mounted) {
      setState(() {
        _isAcceptedByMe = accepted;
        _isProcessing = false;
      });
    }
  }

// _getRoute (OSRM), Builds an OSRM HTTP GET URL. OSRM expects longitude,latitude pairs
  Future<List<LatLng>> _getRoute(LatLng start, LatLng end) async {
    // OSRM API endpoint with start/end coordinates
    final url =
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['routes'] != null &&
            data['routes'].isNotEmpty &&
            data['routes'][0]['geometry'] != null) {
           // Extract route geometry → convert [lon,lat] → LatLng(lat, lon)
          final coords = data['routes'][0]['geometry']['coordinates'] as List;
          return coords.map((c) => LatLng(c[1], c[0])).toList();
        }
      }
    } catch (e) {
      debugPrint("Route fetch error: $e");
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    return widget.isMine ? _buildRequesterView() : _buildDonorView();
  }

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
                child: _buildMapWithRoute(
                    start: donorPosition,
                    end: requesterPosition,
                    startIcon: Icons.circle,
                    startIconColor: Colors.black,
                ),
              ),
            ),
          ),
          _buildDonorActionBar(s, colors),
        ],
      ),
    );
  }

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
      body: StreamBuilder<QuerySnapshot>(
        stream: _authService.getAcceptancesStream(widget.requestData['id']),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildPendingView(S.of(context), context.appColors);
          }

          final donors = snapshot.data!.docs;
          return _buildAcceptedView(
              S.of(context), context.appColors, donors);
        },
      ),
    );
  }

  Widget _buildDetailsSection(S s, AppPalette colors, DateTime requiredDate) {
    return Padding(
      padding: EdgeInsets.all(s.pad(0.03)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.requestData['units']} of ${widget.requestData['bloodGroup']} (${widget.requestData['bloodType']})',
              style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.025),
                  fontWeight: FontWeight.bold,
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
            : Text(_isAcceptedByMe ? 'Cancel Acceptance' : 'Accept (1 Unit)',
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
                  // OSM (Map Rendering), This uses OpenStreetMap tiles to render the background map
                   TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.nirvana.redhope',
                  ),
                  MarkerLayer(
                    markers: [
                       Marker(
                        point: requesterPosition,    // From OSRM API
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
          child: Text("Waiting for Donors...",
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
  
  Widget _buildAcceptedView(S s, AppPalette colors, List<QueryDocumentSnapshot> donors) {
    final requiredDate = (widget.requestData['requiredDate'] as Timestamp).toDate();
    
    final displayDonors = donors.take(5).toList();

    return Column(
      children: [
        _buildDetailsSection(s, colors, requiredDate),
        Padding(
          padding: EdgeInsets.symmetric(vertical: s.hp(0.01)),
          child: Text(
            "${donors.length} / ${widget.requestData['units'].split(' ')[0]} units confirmed",
             style: TextStyle(
                  fontFamily: 'SGR',
                  fontSize: s.sp(0.025),
                  color: Colors.green.shade800,
                  fontWeight: FontWeight.bold)),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: displayDonors.length,
            itemBuilder: (context, index) {
              final donorData = displayDonors[index].data() as Map<String, dynamic>;
              return _buildDonorInfoCard(s, colors, donorData);
            },
          ),
        ),
      ],
    );
  }
  
  Widget _buildDonorInfoCard(S s, AppPalette colors, Map<String, dynamic> donorData) {
    // --- Step 1: Extract donor’s latitude & longitude from Firestore document
    final donorLat = donorData['donorLatitude'];
    final donorLng = donorData['donorLongitude'];
    // --- Step 2: Extract requester’s latitude & longitude from request data
    final reqLat = widget.requestData['latitude'];
    final reqLng = widget.requestData['longitude'];
    // --- Step 3: Convert raw numbers into LatLng objects (for maps)
    final donorPosition = LatLng(donorLat, donorLng);
    final requesterPosition = LatLng(reqLat, reqLng);
    // --- Step 4: Initialize distance
    double distanceInKm = 0;
    // --- Step 5: If both donor & requester have valid coordinates
    if (donorLat != null && donorLng != null && reqLat != null && reqLng != null) {
      // Geolocator.distanceBetween > gives distance in METERS
      // Divide by 1000 > convert to kilometers
      // Multiply by 1.206 > applying an extra scaling factor
      distanceInKm = (Geolocator.distanceBetween(donorLat, donorLng, reqLat, reqLng) / 1000) * 1.206;
    }

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.wp(0.05)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(s.rad(0.04)),
              child: _buildMapWithRoute(
                start: donorPosition,
                end: requesterPosition,
                startIcon: Icons.circle,
                startIconColor: Colors.black,
              ),
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.all(s.pad(0.03)),
          margin: EdgeInsets.all(s.pad(0.03)),
          decoration: BoxDecoration(
            color: colors.off,
            borderRadius: BorderRadius.circular(s.rad(0.03)),
          ),
          child: Column(
            children: [
              Text(donorData['donorName'] ?? 'Donor',
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.025),
                      color: colors.text,
                      fontWeight: FontWeight.bold,
                  )),
              Text('${distanceInKm.toStringAsFixed(1)} km away',
                  style: TextStyle(
                      fontFamily: 'SGR',
                      fontSize: s.sp(0.02),
                      color: colors.textMuted)),
              SizedBox(height: s.hp(0.02)),
              ElevatedButton.icon(
                icon: const Icon(Icons.call_outlined),
                onPressed: () => _makePhoneCall(donorData['donorPhone']),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, s.hp(0.07)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(s.rad(0.03))),
                ),
                label: Text('Call ${donorData['donorName'] ?? 'Donor'}',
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
  
  Widget _buildMapWithRoute({
    required LatLng start,
    required LatLng end,
    required IconData startIcon,
    required Color startIconColor,
  }) {
    return FutureBuilder<List<LatLng>>(
      // --- Step 1: Call the OSRM API to get the driving route
      future: _getRoute(start, end),

      // --- Step 2: Build UI depending on API result
      builder: (context, snapshot) {
        List<LatLng> routePoints = [];
        // If API returned route data → assign it
        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          // While route is loading, show a spinner
          routePoints = snapshot.data!;
        }
        // --- Step 3: Map widget
        return FlutterMap(
          options: MapOptions(
            // Instead of fixed zoom, we fit the camera so both start & end are visible on screen with some padding.
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints([start, end]),
              padding: const EdgeInsets.all(50.0),
            ),
          ),
          children: [
            // --- Step 4: Background tiles (OpenStreetMap)
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.nirvana.redhope',
            ),
            // --- Step 5: Draw the polyline route if available
            if (routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,   // Path from OSRM API
                    strokeWidth: 4.0,      // Line thickness
                    color: Colors.black, // Changed from Colors.blueAccent
                  ),
                ],
              ),
            // --- Step 6: Add markers for start & end points
            MarkerLayer(
              markers: [
                // End marker (destination → patient location)
                Marker(
                  width: 80.0, height: 80.0,
                  point: end,
                  child: Icon(Icons.location_on, color: Theme.of(context).primaryColor, size: 40), 
                ),
                // Start marker (donor/user location, customizable)
                Marker(
                  width: 80.0, height: 80.0,
                  point: start,
                  child: Icon(startIcon, color: startIconColor, size: 20),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _toggleAcceptance() async {
    setState(() => _isProcessing = true);
    try {
      if (_isAcceptedByMe) {
        await _authService.cancelAcceptance(widget.requestData['id']);
      } else {
        await _authService.acceptRequest(
            widget.requestData, widget.currentUserPosition);
      }
      if (mounted) {
         setState(() => _isAcceptedByMe = !_isAcceptedByMe);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: ${e.toString().replaceFirst("Exception: ", "")}'), backgroundColor: Colors.red,));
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