import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ScratchCell {
  final int x;
  final int y;

  const ScratchCell(this.x, this.y);

  String encode() => '$x:$y';

  static ScratchCell? decode(String raw) {
    final parts = raw.split(':');
    if (parts.length != 2) return null;
    final x = int.tryParse(parts[0]);
    final y = int.tryParse(parts[1]);
    if (x == null || y == null) return null;
    return ScratchCell(x, y);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScratchCell && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

class ScratchMapStats {
  final int cellCount;
  final double exploredPercent;
  final double areaKm2;

  const ScratchMapStats({
    required this.cellCount,
    required this.exploredPercent,
    required this.areaKm2,
  });
}

class ScratchMapService {
  static const _prefsKey = 'jiromap.scratch_cells.v1';

  /// ~61m at equator; crisp street-level trail resolution without bloating GeoJSON.
  static const double cellSizeDeg = 0.00055;

  /// Reference local zone (~5.5 km urban sector ≈ 2,400 street-grid cells) for meaningful 0..100% progress.
  static const int referenceZoneCells = 2400;
  static const int maxPersistedCells = 16000;

  final Set<ScratchCell> _visited = <ScratchCell>{};
  ScratchCell? _lastCell;
  Timer? _saveTimer;
  bool _loaded = false;

  Set<ScratchCell> get visitedCells => Set<ScratchCell>.unmodifiable(_visited);
  bool get isLoaded => _loaded;

  Future<void> initialize() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            final cell = ScratchCell.decode(item.toString());
            if (cell != null) _visited.add(cell);
          }
        }
      }
    } catch (_) {}
    _loaded = true;
  }

  ScratchCell cellForLatLng(double lat, double lng) {
    return ScratchCell(
      (lng / cellSizeDeg).floor(),
      (lat / cellSizeDeg).floor(),
    );
  }

  LatLng centerOfCell(ScratchCell cell) {
    return LatLng(
      (cell.y + 0.5) * cellSizeDeg,
      (cell.x + 0.5) * cellSizeDeg,
    );
  }

  /// Records a GPS sample and supercover-fills intermediate cells along the segment.
  /// Returns true if at least one new cell was uncovered.
  bool recordLocation(double lat, double lng) {
    if (!lat.isFinite || !lng.isFinite) return false;
    final target = cellForLatLng(lat, lng);
    final prev = _lastCell;
    _lastCell = target;

    bool changed = false;
    if (prev == null || (prev.x - target.x).abs() + (prev.y - target.y).abs() > 40) {
      // Avoid bridging long offline jumps (> ~2.5km); just unlock around target.
      if (_unlockBrush(target)) changed = true;
    } else {
      for (final step in _supercoverLine(prev, target)) {
        if (_unlockBrush(step)) changed = true;
      }
    }

    if (changed) {
      _trimIfNeeded();
      _schedulePersist();
    }
    return changed;
  }

  bool _unlockBrush(ScratchCell center) {
    var added = _visited.add(center);
    // Unlock immediate 4-neighbors? Keep brush single-cell crisp with 1-cell thickness
    // except diagonal bridge fill so streets stay wide and smooth when cornering.
    return added;
  }

  void _trimIfNeeded() {
    while (_visited.length > maxPersistedCells) {
      _visited.remove(_visited.first);
    }
  }

  void _schedulePersist() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), () {
      unawaited(persistNow());
    });
  }

  Future<void> persistNow() async {
    _saveTimer?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _visited.map((c) => c.encode()).toList(growable: false);
      await prefs.setString(_prefsKey, jsonEncode(list));
    } catch (_) {}
  }

  Future<void> clearAll() async {
    _visited.clear();
    _lastCell = null;
    await persistNow();
  }

  List<String> exportEncodedCells() =>
      _visited.map((c) => c.encode()).toList(growable: false);

  Future<bool> mergeRemoteCells(List<String> encodedCells) async {
    var added = false;
    for (final raw in encodedCells) {
      final cell = ScratchCell.decode(raw);
      if (cell != null && _visited.add(cell)) {
        added = true;
      }
    }
    if (added) {
      _trimIfNeeded();
      await persistNow();
    }
    return added;
  }

  ScratchMapStats computeStats({double? centerLat}) {
    final count = _visited.length;
    if (count == 0) {
      return const ScratchMapStats(
        cellCount: 0,
        exploredPercent: 0.0,
        areaKm2: 0.0,
      );
    }
    final latRad = ((centerLat ?? 10.8) * math.pi) / 180.0;
    final cellHeightKm = cellSizeDeg * 111.32;
    final cellWidthKm = cellSizeDeg * 111.32 * math.cos(latRad).abs();
    final area = count * cellHeightKm * cellWidthKm;
    final pct = ((count / referenceZoneCells) * 100.0).clamp(0.1, 100.0);
    return ScratchMapStats(
      cellCount: count,
      exploredPercent: pct,
      areaKm2: area,
    );
  }

  /// Builds a valid RFC-7946 GeoJSON MultiPolygon fog layer where every visited
  /// cluster is carved cleanly out of the surrounding blue mist.
  Map<String, dynamic> buildFogGeoJson() {
    final outerBox = <List<double>>[
      [-179.5, -84.5],
      [179.5, -84.5],
      [179.5, 84.5],
      [-179.5, 84.5],
      [-179.5, -84.5],
    ];

    if (_visited.isEmpty) {
      return {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {'kind': 'fog'},
            'geometry': {
              'type': 'MultiPolygon',
              'coordinates': [
                [outerBox]
              ],
            },
          }
        ],
      };
    }

    final loops = _extractBeveledBoundaryLoops(_visited);
    final ccwIslands = <_LoopWithArea>[];
    final cwHoles = <_LoopWithArea>[];

    for (final ring in loops) {
      if (ring.length < 4) continue;
      final area = _signedArea(ring);
      if (area.abs() < 1e-12) continue;
      if (area > 0) {
        ccwIslands.add(_LoopWithArea(ring, area));
      } else {
        cwHoles.add(_LoopWithArea(ring, area.abs()));
      }
    }

    // Build parent polygons: root world + each CCW unvisited island.
    ccwIslands.sort((a, b) => b.absArea.compareTo(a.absArea));

    final polygons = <List<List<List<double>>>>[
      [outerBox],
      ...ccwIslands.map((island) => [island.ring]),
    ];

    // Assign each CW hole to its smallest enclosing CCW ring (index 0 = world).
    for (final hole in cwHoles) {
      final probe = hole.ring.first;
      int targetPolyIndex = 0;
      for (int i = ccwIslands.length - 1; i >= 0; i--) {
        if (_pointInRing(probe[0], probe[1], ccwIslands[i].ring)) {
          targetPolyIndex = i + 1;
          break;
        }
      }
      polygons[targetPolyIndex].add(hole.ring);
    }

    return {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': {'kind': 'fog'},
          'geometry': {
            'type': 'MultiPolygon',
            'coordinates': polygons,
          },
        }
      ],
    };
  }

  /// Builds a directional FOV cone polygon pointing along [headingDeg] around [center].
  static Map<String, dynamic> buildHeadingConeGeoJson({
    required LatLng center,
    required double headingDeg,
    required double zoom,
  }) {
    // Keep visual cone length steady on screen across zoom levels.
    final clampedZoom = zoom.clamp(10.0, 20.0);
    final meters = 75.0 * math.pow(2.0, 15.8 - clampedZoom);
    final radiusLat = meters / 111320.0;
    final cosLat = math.cos(center.latitude * math.pi / 180.0).clamp(0.2, 1.0);
    final radiusLng = radiusLat / cosLat;

    const halfSpreadDeg = 27.0;
    const steps = 10;
    final coords = <List<double>>[
      [center.longitude, center.latitude],
    ];

    // Heading 0° = North (+lat), clockwise (+90° = East/+lng).
    for (int i = 0; i <= steps; i++) {
      final deg = headingDeg - halfSpreadDeg + (2 * halfSpreadDeg * i / steps);
      final rad = deg * math.pi / 180.0;
      final dLat = math.cos(rad) * radiusLat;
      final dLng = math.sin(rad) * radiusLng;
      coords.add([center.longitude + dLng, center.latitude + dLat]);
    }
    coords.add([center.longitude, center.latitude]);

    return {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': {'kind': 'heading_cone'},
          'geometry': {
            'type': 'Polygon',
            'coordinates': [coords],
          },
        }
      ],
    };
  }

  static Iterable<ScratchCell> _supercoverLine(
      ScratchCell a, ScratchCell b) sync* {
    var x = a.x;
    var y = a.y;
    final dx = (b.x - a.x).abs();
    final dy = (b.y - a.y).abs();
    final sx = a.x < b.x ? 1 : -1;
    final sy = a.y < b.y ? 1 : -1;
    var err = dx - dy;

    yield ScratchCell(x, y);
    while (x != b.x || y != b.y) {
      final e2 = err * 2;
      final prevY = y;
      bool movedX = false;
      bool movedY = false;
      if (e2 > -dy) {
        err -= dy;
        x += sx;
        movedX = true;
      }
      if (e2 < dx) {
        err += dx;
        y += sy;
        movedY = true;
      }
      if (movedX && movedY) {
        yield ScratchCell(x, prevY);
      }
      yield ScratchCell(x, y);
    }
  }

  static List<List<List<double>>> _extractBeveledBoundaryLoops(
      Set<ScratchCell> visited) {
    // Directed half-edges in grid vertex coordinates where visited cell is on RIGHT.
    // Directions: 0=East(+1,0), 1=South(0,-1), 2=West(-1,0), 3=North(0,+1).
    final outgoing = <int, List<_GridEdge>>{};

    void addEdge(int x0, int y0, int x1, int y1, int dir) {
      final key = _packPoint(x0, y0);
      (outgoing[key] ??= <_GridEdge>[])
          .add(_GridEdge(x0, y0, x1, y1, dir));
    }

    for (final c in visited) {
      final x = c.x;
      final y = c.y;
      if (!visited.contains(ScratchCell(x, y + 1))) {
        addEdge(x, y + 1, x + 1, y + 1, 0);
      }
      if (!visited.contains(ScratchCell(x + 1, y))) {
        addEdge(x + 1, y + 1, x + 1, y, 1);
      }
      if (!visited.contains(ScratchCell(x, y - 1))) {
        addEdge(x + 1, y, x, y, 2);
      }
      if (!visited.contains(ScratchCell(x - 1, y))) {
        addEdge(x, y, x, y + 1, 3);
      }
    }

    final result = <List<List<double>>>[];
    while (outgoing.isNotEmpty) {
      final startKey = outgoing.keys.first;
      final bucket = outgoing[startKey]!;
      var edge = bucket.removeAt(0);
      if (bucket.isEmpty) outgoing.remove(startKey);

      final rawVertices = <_GridPoint>[];
      final startX = edge.x0;
      final startY = edge.y0;
      rawVertices.add(_GridPoint(startX, startY));

      while (true) {
        final nx = edge.x1;
        final ny = edge.y1;
        if (nx == startX && ny == startY) break;
        rawVertices.add(_GridPoint(nx, ny));

        final nextKey = _packPoint(nx, ny);
        final candidates = outgoing[nextKey];
        if (candidates == null || candidates.isEmpty) break;

        // Turn tightest right relative to incoming direction so 4-connected clusters
        // stay separate and never cross at diagonal checkerboards.
        int bestIdx = 0;
        if (candidates.length > 1) {
          final preferredDir = (edge.dir + 1) % 4;
          for (int i = 0; i < candidates.length; i++) {
            if (candidates[i].dir == preferredDir) {
              bestIdx = i;
              break;
            }
          }
        }
        edge = candidates.removeAt(bestIdx);
        if (candidates.isEmpty) outgoing.remove(nextKey);
      }

      if (rawVertices.length < 4) continue;
      final simplified = _simplifyCollinear(rawVertices);
      if (simplified.length < 3) continue;
      final beveled = _bevelAndScale(simplified);
      if (beveled.length >= 4) {
        result.add(beveled);
      }
    }
    return result;
  }

  static int _packPoint(int x, int y) => ((x + 1048576) << 21) ^ (y + 1048576);

  static List<_GridPoint> _simplifyCollinear(List<_GridPoint> pts) {
    final n = pts.length;
    final out = <_GridPoint>[];
    for (int i = 0; i < n; i++) {
      final prev = pts[(i - 1 + n) % n];
      final curr = pts[i];
      final next = pts[(i + 1) % n];
      final dx1 = curr.x - prev.x;
      final dy1 = curr.y - prev.y;
      final dx2 = next.x - curr.x;
      final dy2 = next.y - curr.y;
      // Keep only actual turns (cross product != 0).
      if (dx1 * dy2 - dy1 * dx2 != 0) {
        out.add(curr);
      }
    }
    return out;
  }

  static List<List<double>> _bevelAndScale(List<_GridPoint> pts) {
    const insetFrac = 0.22;
    final n = pts.length;
    final ring = <List<double>>[];
    for (int i = 0; i < n; i++) {
      final prev = pts[(i - 1 + n) % n];
      final curr = pts[i];
      final next = pts[(i + 1) % n];

      final ux1 = (curr.x - prev.x).sign.toDouble();
      final uy1 = (curr.y - prev.y).sign.toDouble();
      final ux2 = (next.x - curr.x).sign.toDouble();
      final uy2 = (next.y - curr.y).sign.toDouble();

      final len1 = (curr.x - prev.x).abs() + (curr.y - prev.y).abs();
      final len2 = (next.x - curr.x).abs() + (next.y - curr.y).abs();
      final b1 = len1 >= 1 ? math.min(insetFrac, len1 * 0.35) : 0.0;
      final b2 = len2 >= 1 ? math.min(insetFrac, len2 * 0.35) : 0.0;

      ring.add([
        (curr.x - ux1 * b1) * cellSizeDeg,
        (curr.y - uy1 * b1) * cellSizeDeg,
      ]);
      ring.add([
        (curr.x + ux2 * b2) * cellSizeDeg,
        (curr.y + uy2 * b2) * cellSizeDeg,
      ]);
    }
    if (ring.isNotEmpty) {
      ring.add(List<double>.from(ring.first));
    }
    return ring;
  }

  static double _signedArea(List<List<double>> ring) {
    double sum = 0.0;
    for (int i = 0; i < ring.length - 1; i++) {
      final a = ring[i];
      final b = ring[i + 1];
      sum += (a[0] * b[1]) - (b[0] * a[1]);
    }
    return sum * 0.5;
  }

  static bool _pointInRing(double x, double y, List<List<double>> ring) {
    bool inside = false;
    for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i][0], yi = ring[i][1];
      final xj = ring[j][0], yj = ring[j][1];
      final intersect = ((yi > y) != (yj > y)) &&
          (x < (xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }
}

class _GridPoint {
  final int x;
  final int y;

  const _GridPoint(this.x, this.y);
}

class _GridEdge {
  final int x0;
  final int y0;
  final int x1;
  final int y1;
  final int dir;

  const _GridEdge(this.x0, this.y0, this.x1, this.y1, this.dir);
}

class _LoopWithArea {
  final List<List<double>> ring;
  final double absArea;

  const _LoopWithArea(this.ring, this.absArea);
}
