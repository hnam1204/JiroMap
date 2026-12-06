import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:client/services/scratch_map_service.dart';

void main() {
  group('ScratchMapService', () {
    test('records supercover trails without skipping diagonal steps', () {
      final service = ScratchMapService();
      final changed1 = service.recordLocation(10.8000, 106.6000);
      final changed2 = service.recordLocation(10.8022, 106.6022);
      expect(changed1, isTrue);
      expect(changed2, isTrue);
      expect(service.visitedCells.length, greaterThanOrEqualTo(5));

      final stats = service.computeStats(centerLat: 10.8);
      expect(stats.exploredPercent, greaterThan(0.0));
      expect(stats.areaKm2, greaterThan(0.0));
    });

    test('builds valid GeoJSON MultiPolygon with single hole, island loop, and corner kiss', () {
      final service = ScratchMapService();

      // Walk clockwise/counter-clockwise around the perimeter of (1,1) so (1,1) remains an unvisited island.
      const perimeter = [
        ScratchCell(0, 0),
        ScratchCell(1, 0),
        ScratchCell(2, 0),
        ScratchCell(2, 1),
        ScratchCell(2, 2),
        ScratchCell(1, 2),
        ScratchCell(0, 2),
        ScratchCell(0, 1),
        ScratchCell(0, 0),
      ];
      for (final cell in perimeter) {
        final cellCenter = service.centerOfCell(cell);
        service.recordLocation(cellCenter.latitude, cellCenter.longitude);
      }

      // Add a separate diagonal corner-touch cluster at (50, 50) & (51, 51)
      final p50 = service.centerOfCell(const ScratchCell(50, 50));
      final p51 = service.centerOfCell(const ScratchCell(51, 51));
      service.recordLocation(p50.latitude, p50.longitude);
      service.recordLocation(p51.latitude, p51.longitude);

      final geo = service.buildFogGeoJson();
      expect(geo['type'], 'FeatureCollection');
      final features = geo['features'] as List;
      expect(features, hasLength(1));

      final geometry = (features.first as Map)['geometry'] as Map;
      expect(geometry['type'], 'MultiPolygon');
      final polygons = geometry['coordinates'] as List;

      // Expect root fog polygon (with holes) + inner unvisited fog island at (1,1)!
      expect(polygons.length, greaterThanOrEqualTo(2));

      for (final poly in polygons) {
        final rings = poly as List;
        expect(rings, isNotEmpty);
        for (final ring in rings) {
          final pts = ring as List;
          expect(pts.length, greaterThanOrEqualTo(4));
          expect(pts.first, equals(pts.last));
        }
      }
    });

    test('builds valid closed Heading FOV Cone polygon', () {
      final geo = ScratchMapService.buildHeadingConeGeoJson(
        center: const LatLng(10.84, 106.62),
        headingDeg: 45.0,
        zoom: 16.0,
      );
      final features = geo['features'] as List;
      final geom = (features.first as Map)['geometry'] as Map;
      expect(geom['type'], 'Polygon');
      final ring = (geom['coordinates'] as List).first as List;
      expect(ring.length, greaterThanOrEqualTo(12));
      expect(ring.first, equals(ring.last));
    });
  });
}
