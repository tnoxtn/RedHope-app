import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:redhope/core/theme.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with TickerProviderStateMixin {
  // Changed from LocationData to Position, which is the type used by geolocator
  Position? _currentLocation;
  bool _isLoading = true;
  String? _errorMessage;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  /// Determines the current position of the device.
  ///
  /// When the location services are not enabled or permissions
  /// are denied the `Future` will return an error.
  Future<void> _getCurrentLocation() async {
    try {
      // 1. Check if location services are enabled.
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Location services are not enabled, don't continue
        // accessing the position and request users of the
        // App to enable the location services.
        throw Exception('Location services are disabled.');
      }

      // 2. Check and request location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          // Permissions are denied, next time you could try
          // requesting permissions again (this is also where
          // Android's shouldShowRequestPermissionRationale
          // returned true. According to Android guidelines
          // your App should show an explanatory UI now.
          throw Exception('Location permissions are denied.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        // Permissions are denied forever, handle appropriately.
        throw Exception(
            'Location permissions are permanently denied, we cannot request permissions.');
      }

      // 3. When we reach here, permissions are granted and we can
      //    continue accessing the position of the device.
      final position = await Geolocator.getCurrentPosition();

      if (mounted) {
        // 4. Update the state. This will trigger a rebuild where the
        //    FlutterMap widget is created for the first time with the correct location.
        setState(() {
          _currentLocation = position;
          _isLoading = false;
        });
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

  // Method to handle the animated movement of the map.
  void _animatedMapMove(LatLng destLocation, double destZoom) {
    // Create tweens for latitude, longitude, and zoom.
    final latTween = Tween<double>(
        begin: _mapController.camera.center.latitude, end: destLocation.latitude);
    final lngTween = Tween<double>(
        begin: _mapController.camera.center.longitude, end: destLocation.longitude);
    final zoomTween = Tween<double>(begin: _mapController.camera.zoom, end: destZoom);

    // Create an animation controller.
    final controller = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    // Create the animation with a curve.
    final Animation<double> animation =
        CurvedAnimation(parent: controller, curve: Curves.fastOutSlowIn);

    // Add a listener to update the map's position on each animation frame.
    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    // Dispose the controller when the animation is complete.
    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controller.dispose();
      } else if (status == AnimationStatus.dismissed) {
        controller.dispose();
      }
    });

    // Start the animation.
    controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Scaffold(
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: colors.primary))
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      'Error: $_errorMessage',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.primary, fontSize: 16),
                    ),
                  ),
                )
              : FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    // When the map is built for the first time,
                    // it will use the _currentLocation that was fetched in initState.
                    // This removes the need to programmatically move the map on load.
                    initialCenter: _currentLocation != null
                        // Position's latitude and longitude are not nullable
                        ? LatLng(_currentLocation!.latitude,
                            _currentLocation!.longitude)
                        : const LatLng(
                            20.2961, 85.8245), // Fallback to a default location
                    initialZoom: 15.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.nirvana.redhope', // Use your app's package name
                    ),
                    if (_currentLocation != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            width: 80.0,
                            height: 80.0,
                            point: LatLng(_currentLocation!.latitude,
                                _currentLocation!.longitude),
                            child: Icon(
                              Icons.location_history_rounded,
                              color: colors.primary,
                              size: 40.0,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        // shape: const CircleBorder(),
        onPressed: () {
          if (_currentLocation != null) {
            // Use the new animated move function.
            _animatedMapMove(
              LatLng(_currentLocation!.latitude, _currentLocation!.longitude),
              15.0, // Reset to a standard zoom level
            );
          }
        },
        backgroundColor: colors.bg,
        child:  Icon(Icons.center_focus_strong, color: colors.primary),
      ),
    );
  }
}