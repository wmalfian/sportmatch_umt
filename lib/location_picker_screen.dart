// File: lib/location_picker_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_places_flutter/google_places_flutter.dart';
import 'package:google_places_flutter/model/prediction.dart';

class LocationPickerScreen extends StatefulWidget {
  final String apiKey;
  const LocationPickerScreen({super.key, required this.apiKey});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  final TextEditingController _searchController = TextEditingController();
  
  // Default: UMT Campus Coordinates (Approx)
  LatLng _currentPosition = const LatLng(5.4087, 103.0903); 
  String _selectedAddress = "Searching...";
  bool _isMoving = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _determinePosition();
  }

  // 1. Get User's Current Location
  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition();
      _animateCamera(LatLng(position.latitude, position.longitude));
    } catch (e) {
      print("Error getting location: $e");
    }
  }

  // 2. Move Map Camera
  Future<void> _animateCamera(LatLng pos) async {
    try {
      final GoogleMapController controller = await _controller.future;
      controller.animateCamera(CameraUpdate.newCameraPosition(
        CameraPosition(target: pos, zoom: 17),
      ));
    } catch (e) {
      print("Error moving camera: $e");
    }
  }

  // 3. Reverse Geocoding (Coords -> Address Name)
  Future<void> _getAddressFromLatLng(LatLng pos) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        if (mounted) {
          setState(() {
            _selectedAddress = "${place.name}, ${place.street}, ${place.locality}";
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _selectedAddress = "Unknown Location");
    }
  }

  // 4. Handle "Camera Move" (The Dragging Logic)
  void _onCameraMove(CameraPosition position) {
    _currentPosition = position.target;
    if (!_isMoving) {
      if(mounted) setState(() => _isMoving = true);
    }
    
    // Debounce: Only fetch address when map STOPS moving to save API calls
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() => _isMoving = false);
        _getAddressFromLatLng(_currentPosition);
      }
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // A. THE MAP
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _currentPosition, zoom: 15),
            onMapCreated: (GoogleMapController controller) {
              if (!_controller.isCompleted) {
                _controller.complete(controller);
              }
            },
            onCameraMove: _onCameraMove,
            myLocationEnabled: true,
            myLocationButtonEnabled: false, 
            zoomControlsEnabled: false,
          ),

          // B. THE SEARCH BAR (Floating Top)
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
              ),
              child: GooglePlaceAutoCompleteTextField(
                textEditingController: _searchController,
                googleAPIKey: widget.apiKey,
                inputDecoration: InputDecoration(
                  hintText: "Search location...",
                  border: InputBorder.none,
                  prefixIcon: const Icon(Icons.search, color: Colors.blue),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
                ),
                debounceTime: 800,
                countries: const ["my"],
                isLatLngRequired: true,
                getPlaceDetailWithLatLng: (Prediction prediction) {
                  if (prediction.lat != null && prediction.lng != null) {
                    double? lat = double.tryParse(prediction.lat!);
                    double? lng = double.tryParse(prediction.lng!);
                    if (lat != null && lng != null) {
                      _animateCamera(LatLng(lat, lng));
                      setState(() => _selectedAddress = prediction.description ?? "Selected Location");
                    }
                  }
                },
                itemClick: (Prediction prediction) {
                  String text = prediction.description ?? "";
                  _searchController.text = text;
                  if (text.isNotEmpty) {
                    _searchController.selection = TextSelection.fromPosition(
                        TextPosition(offset: text.length));
                  }
                },
              ),
            ),
          ),

          // C. THE CENTER PIN (Static)
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on, size: 50, color: Colors.red),
                Container(
                  width: 10, height: 10,
                  decoration: const BoxDecoration(color: Colors.black26, shape: BoxShape.circle),
                ),
                const SizedBox(height: 50), 
              ],
            ),
          ),

          // E. CONFIRM PANEL (Bottom) - Painted BEFORE FAB
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, -5))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Select Location", style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _isMoving 
                          ? const Text("Locating...", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic))
                          : Text(_selectedAddress, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  // Confirm Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isMoving ? null : () {
                        Navigator.pop(context, {
                          'address': _selectedAddress,
                          'lat': _currentPosition.latitude,
                          'lng': _currentPosition.longitude,
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00509D),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("Confirm Location", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // D. "MY LOCATION" BUTTON - Placed LAST to be on top, BOTTOM margin increased to 220
          Positioned(
            bottom: 220, 
            right: 20,
            child: FloatingActionButton(
              backgroundColor: Colors.white,
              onPressed: _determinePosition,
              child: const Icon(Icons.my_location, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}
