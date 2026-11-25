import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BumpTrackerApp());
}

class BumpTrackerApp extends StatelessWidget {
  const BumpTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bump Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const MapScreen(),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapLibreMapController? _mapController;
  StreamSubscription<Position>? _positionStream;
  WebSocketChannel? _channel;

  // Cấu hình danh tính
  String _myId = 'nam';
  String _targetFriendId = 'friend';
  String _serverUrl = 'ws://10.0.2.2:8080'; // 10.0.2.2 cho Android Emulator, đổi sang IP LAN (vd: ws://192.168.1.5:8080) cho máy thật

  bool _isConnected = false;
  double _mySpeed = 0.0;

  // Dữ liệu bạn bè nhận qua WebSocket
  Map<String, dynamic>? _friendData;
  Circle? _friendCircle;
  Symbol? _friendSymbol;

  @override
  void initState() {
    super.initState();
    _initLocationTracking();
    _connectWebSocket();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  // 1. Kết nối WebSocket Server
  void _connectWebSocket() {
    try {
      _channel?.sink.close();
      _channel = WebSocketChannel.connect(Uri.parse(_serverUrl));

      // Đăng ký ID
      _channel!.sink.add(jsonEncode({
        'type': 'register',
        'userId': _myId,
      }));

      setState(() => _isConnected = true);

      _channel!.stream.listen(
        (message) {
          final data = jsonDecode(message);
          if (data['type'] == 'friend_update') {
            setState(() {
              _friendData = data;
            });
            _updateFriendMarkerOnMap(
              (data['lat'] as num).toDouble(),
              (data['lng'] as num).toDouble(),
              (data['speed'] as num).toDouble(),
              data['userId']?.toString() ?? 'Bạn bè',
            );
          }
        },
        onError: (err) {
          setState(() => _isConnected = false);
          _reconnectLater();
        },
        onDone: () {
          setState(() => _isConnected = false);
          _reconnectLater();
        },
      );
    } catch (_) {
      setState(() => _isConnected = false);
      _reconnectLater();
    }
  }

  void _reconnectLater() {
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && !_isConnected) {
        _connectWebSocket();
      }
    });
  }

  // 2. Thu thập GPS và tính toán tốc độ km/h
  Future<void> _initLocationTracking() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 2, // 2 mét cập nhật một lần
    );

    _positionStream = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      // position.speed (m/s) -> km/h
      final speedKmh = position.speed > 0 ? (position.speed * 3.6) : 0.0;

      setState(() {
        _mySpeed = speedKmh;
      });

      // Bắn tọa độ + vận tốc lên Server qua WebSocket
      if (_isConnected && _channel != null) {
        _channel!.sink.add(jsonEncode({
          'type': 'location',
          'userId': _myId,
          'targetId': _targetFriendId,
          'lat': position.latitude,
          'lng': position.longitude,
          'speed': speedKmh,
          'heading': position.heading,
        }));
      }
    });
  }

  // 3. Cập nhật vị trí và Badge tốc độ bạn bè trên bản đồ MapLibre
  Future<void> _updateFriendMarkerOnMap(double lat, double lng, double speed, String name) async {
    if (_mapController == null) return;

    final targetLatLng = LatLng(lat, lng);
    final speedLabel = "${speed.toInt()} km/h";

    if (_friendCircle != null) await _mapController!.removeCircle(_friendCircle!);
    if (_friendSymbol != null) await _mapController!.removeSymbol(_friendSymbol!);

    // Chấm đỏ vị trí bạn bè
    _friendCircle = await _mapController!.addCircle(
      CircleOptions(
        geometry: targetLatLng,
        circleColor: "#EF4444",
        circleRadius: 10.0,
        circleStrokeWidth: 3.0,
        circleStrokeColor: "#FFFFFF",
      ),
    );

    // Badge tên + vận tốc trên đầu avatar
    _friendSymbol = await _mapController!.addSymbol(
      SymbolOptions(
        geometry: targetLatLng,
        textField: "$name\n⚡ $speedLabel",
        textSize: 13.0,
        textColor: "#111827",
        textHaloColor: "#FFFFFF",
        textHaloWidth: 2.0,
        textOffset: const Offset(0, -2.5),
      ),
    );
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
  }

  void _showSettingsDialog() {
    final myIdController = TextEditingController(text: _myId);
    final friendIdController = TextEditingController(text: _targetFriendId);
    final serverController = TextEditingController(text: _serverUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình kết nối'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: myIdController,
              decoration: const InputDecoration(labelText: 'Tên của tôi (My ID)'),
            ),
            TextField(
              controller: friendIdController,
              decoration: const InputDecoration(labelText: 'Tên bạn bè (Friend ID)'),
            ),
            TextField(
              controller: serverController,
              decoration: const InputDecoration(
                labelText: 'Server WebSocket URL',
                hintText: 'ws://192.168.1.x:8080',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _myId = myIdController.text.trim();
                _targetFriendId = friendIdController.text.trim();
                _serverUrl = serverController.text.trim();
              });
              Navigator.pop(ctx);
              _connectWebSocket();
            },
            child: const Text('Lưu & Kết nối'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Bản đồ OpenFreeMap Positron (Style xám tối giản như Bump)
          MapLibreMap(
            styleString: "https://tiles.openfreemap.org/styles/positron",
            initialCameraPosition: const CameraPosition(
              target: LatLng(10.776889, 106.700806),
              zoom: 14.0,
            ),
            myLocationEnabled: true,
            myLocationTrackingMode: MyLocationTrackingMode.tracking,
            myLocationRenderMode: MyLocationRenderMode.compass,
            onMapCreated: _onMapCreated,
          ),

          // 2. Thanh trạng thái & Cài đặt
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        )
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isConnected ? Colors.green : Colors.red,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isConnected ? "Online ($_myId)" : "Mất kết nối",
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  FloatingActionButton.small(
                    heroTag: 'settings_btn',
                    backgroundColor: Colors.white,
                    onPressed: _showSettingsDialog,
                    child: const Icon(Icons.settings, color: Colors.black87),
                  ),
                ],
              ),
            ),
          ),

          // 3. HUD Đồng hồ hiển thị Tốc độ của tôi (km/h)
          Positioned(
            left: 16,
            bottom: 30,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xD9000000),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "TỐC ĐỘ CỦA BẠN",
                    style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        "${_mySpeed.toInt()}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        "km/h",
                        style: TextStyle(color: Colors.orangeAccent, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 4. Thẻ thông tin bạn bè khi đang di chuyển
          if (_friendData != null)
            Positioned(
              right: 16,
              bottom: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.two_wheeler, size: 18, color: Colors.blueAccent),
                        const SizedBox(width: 6),
                        Text(
                          "${_friendData!['userId']}",
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "⚡ ${(_friendData!['speed'] as num).toInt()} km/h",
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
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
