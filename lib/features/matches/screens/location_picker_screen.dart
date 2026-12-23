// File: lib/features/matches/screens/location_picker_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_places_flutter/google_places_flutter.dart';
import 'package:google_places_flutter/model/prediction.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/config/app_config.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';

class LocationPickerScreen extends StatefulWidget {
  final String apiKey;
  const LocationPickerScreen({super.key, required this.apiKey});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  final TextEditingController _searchController = TextEditingController();

  LatLng _currentPosition =
      const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude);
  String _selectedAddress = 'Searching...';
  bool _isMoving = false;
  bool _hasLocationPermission = false;
  bool _skipNextReverseGeocode = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _determinePosition();
  }

  Future<void> _determinePosition() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location services are disabled. Using default map center.'),
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location permission denied. Drag the pin manually.'),
              ),
            );
          }
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location permission permanently denied. Drag the pin manually.'),
            ),
          );
        }
        return;
      }

      if (mounted) {
        setState(() => _hasLocationPermission = true);
      }
      final Position position = await Geolocator.getCurrentPosition();
      _animateCamera(LatLng(position.latitude, position.longitude));
    } catch (e) {
      debugPrint('Error getting location: $e');
    }
  }

  Future<void> _animateCamera(LatLng pos) async {
    try {
      final GoogleMapController controller = await _controller.future;
      if (!mounted) return;
      controller.animateCamera(
        CameraUpdate.newCameraPosition(CameraPosition(target: pos, zoom: 17)),
      );
    } catch (e) {
      debugPrint('Error moving camera: $e');
    }
  }

  Future<void> _getAddressFromLatLng(LatLng pos) async {
    try {
      final List<Placemark> placemarks =
          await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (placemarks.isNotEmpty) {
        final Placemark place = placemarks[0];
        final parts = [place.name, place.street, place.locality]
            .where((p) => p != null && p.trim().isNotEmpty)
            .toList();
        if (mounted) {
          setState(() {
            _selectedAddress = parts.isNotEmpty
                ? parts.join(', ')
                : 'Pinned (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
          });
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _selectedAddress =
            'Pinned (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
      });
    }
  }

  void _onCameraMove(CameraPosition position) {
    _currentPosition = position.target;
    if (!_isMoving && mounted) {
      setState(() => _isMoving = true);
    }

    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() => _isMoving = false);
        if (_skipNextReverseGeocode) {
          _skipNextReverseGeocode = false;
          return;
        }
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition:
                CameraPosition(target: _currentPosition, zoom: 15),
            onMapCreated: (GoogleMapController controller) {
              if (!_controller.isCompleted) {
                _controller.complete(controller);
              }
            },
            onCameraMove: _onCameraMove,
            myLocationEnabled: _hasLocationPermission,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),

          // Floating Liquid Glass Search Bar + Back Button
          Positioned(
            top: 48,
            left: 16,
            right: 16,
            child: Row(
              children: [
                LiquidGlassCard(
                  borderRadius: 16,
                  enableBlur: true,
                  padding: const EdgeInsets.all(12),
                  onTap: () => Navigator.pop(context),
                  child: Icon(Icons.arrow_back_rounded, color: textColor, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LiquidGlassCard(
                    borderRadius: 18,
                    enableBlur: true,
                    padding: EdgeInsets.zero,
                    child: GooglePlaceAutoCompleteTextField(
                      textEditingController: _searchController,
                      googleAPIKey: widget.apiKey,
                      inputDecoration: InputDecoration(
                        hintText: 'Search location...',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: isDark
                              ? AppTheme.primaryDarkMode
                              : AppTheme.primary,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                      debounceTime: 800,
                      isLatLngRequired: true,
                      getPlaceDetailWithLatLng: (Prediction prediction) {
                        if (prediction.lat != null && prediction.lng != null) {
                          final double? lat = double.tryParse(prediction.lat!);
                          final double? lng = double.tryParse(prediction.lng!);
                          if (lat != null && lng != null) {
                            _skipNextReverseGeocode = true;
                            _animateCamera(LatLng(lat, lng));
                            if (mounted) {
                              setState(
                                () => _selectedAddress =
                                    prediction.description ?? 'Selected Location',
                              );
                            }
                          }
                        }
                      },
                      itemClick: (Prediction prediction) {
                        final String text = prediction.description ?? '';
                        _searchController.text = text;
                        if (text.isNotEmpty) {
                          _searchController.selection = TextSelection.fromPosition(
                            TextPosition(offset: text.length),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Center Pin
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Colors.black26,
                    shape: BoxShape.circle,
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: const Icon(
                    Icons.location_on_rounded,
                    size: 48,
                    color: AppTheme.danger,
                  ),
                ),
              ],
            ),
          ),

          // Floating My Location Glass Button
          Positioned(
            bottom: 205,
            right: 16,
            child: LiquidGlassCard(
              borderRadius: 18,
              enableBlur: true,
              padding: const EdgeInsets.all(14),
              onTap: _determinePosition,
              child: Icon(Icons.my_location_rounded, color: textColor, size: 22),
            ),
          ),

          // Bottom Liquid Glass Confirm Sheet
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: LiquidGlassCard(
              borderRadius: 28,
              enableBlur: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SELECT LOCATION',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppTheme.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _isMoving
                            ? Text(
                                'Locating...',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  fontStyle: FontStyle.italic,
                                  color: textColor,
                                ),
                              )
                            : Text(
                                _selectedAddress,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LiquidGlassButton(
                    label: 'Confirm Location',
                    onPressed: (_isMoving || _selectedAddress == 'Searching...')
                        ? null
                        : () {
                            Navigator.pop(context, {
                              'address': _selectedAddress,
                              'lat': _currentPosition.latitude,
                              'lng': _currentPosition.longitude,
                            });
                          },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
