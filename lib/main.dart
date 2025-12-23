import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GPS Tracker',
      home: MapScreen(),
    );
  }
}

class MapScreen extends StatefulWidget {
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final List<LatLng> _points = [];
  StreamSubscription<Position>? _positionSub;
  Position? _currentPosition;
  DateTime? _startTime;
  double _totalDistanceMeters = 0;

  @override
  void initState() {
    super.initState();
    _initLocationTracking();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _initLocationTracking() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showMessage('Active la localisation sur ton téléphone.');
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showMessage('Permission refusée. Autorise la localisation pour suivre le trajet.');
      return;
    }

    _startListening();
  }

  void _startListening() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // n'ajoute un point que si on a bougé
      ),
    ).listen((position) {
      final newPoint = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentPosition = position;
        _startTime ??= DateTime.now();

        if (_points.isNotEmpty) {
          final last = _points.last;
          _totalDistanceMeters += Geolocator.distanceBetween(
            last.latitude,
            last.longitude,
            newPoint.latitude,
            newPoint.longitude,
          );
        }
        _points.add(newPoint);
      });

      // recentre doucement sur la position actuelle
      final zoom = _mapController.camera.zoom;
      _mapController.move(newPoint, zoom);
    });
  }

  String _formatDistance() {
    if (_totalDistanceMeters < 1000) {
      return '${_totalDistanceMeters.toStringAsFixed(0)} m';
    }
    return '${(_totalDistanceMeters / 1000).toStringAsFixed(2)} km';
  }

  String _formatDuration() {
    if (_startTime == null) return '--:--';
    final duration = DateTime.now().difference(_startTime!);
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  void _resetTrack() {
    setState(() {
      _points.clear();
      _totalDistanceMeters = 0;
      _startTime = DateTime.now();
    });
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fallbackCenter = LatLng(33.5731, -7.5898); // Casablanca
    final currentCenter = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : fallbackCenter;

    return Scaffold(
      appBar: AppBar(
        title: Text('GPS Tracker simple'),
        backgroundColor: Colors.orange,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_currentPosition != null) {
            _mapController.move(currentCenter, _mapController.camera.zoom);
          }
        },
        label: Text('Me centrer'),
        icon: Icon(Icons.my_location),
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: currentCenter,
                initialZoom: 16,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.exercice_map_simple',
                ),
                if (_points.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _points,
                        strokeWidth: 4,
                        color: Colors.orange,
                      ),
                    ],
                  ),
                if (_currentPosition != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: currentCenter,
                        width: 60,
                        height: 60,
                        child: Icon(
                          Icons.location_on,
                          color: Colors.red,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            color: Colors.grey.shade100,
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Distance',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(_formatDistance()),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Temps',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(_formatDuration()),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Points',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text('${_points.length}'),
                  ],
                ),
                TextButton(
                  onPressed: _resetTrack,
                  child: Text('Reset'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}