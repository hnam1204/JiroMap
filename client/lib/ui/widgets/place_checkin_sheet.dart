import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/hangout_checkin_service.dart';
import '../../services/haptic_motion_service.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class _PlacePreset {
  final String label;
  final String category;

  const _PlacePreset({
    required this.label,
    required this.category,
  });
}

class PlaceCheckinSheet extends StatefulWidget {
  final String? sessionToken;
  final HangoutSession? activeHangout;
  final double lat;
  final double lng;
  final double? initialAccuracyMeters;
  final List<SavedPlaceCheckin> savedCheckins;
  final Future<Position?> Function()? onRefreshLocation;
  final Future<List<NearbyPoiItem>> Function(double lat, double lng)?
      onLoadNearbyPoisAt;
  final Future<void> Function(
    String placeName,
    String category,
    double lat,
    double lng,
  ) onSavePlace;

  const PlaceCheckinSheet({
    super.key,
    this.sessionToken,
    required this.activeHangout,
    required this.lat,
    required this.lng,
    this.initialAccuracyMeters,
    required this.savedCheckins,
    this.onRefreshLocation,
    this.onLoadNearbyPoisAt,
    required this.onSavePlace,
  });

  @override
  State<PlaceCheckinSheet> createState() => _PlaceCheckinSheetState();
}

class _PlaceCheckinSheetState extends State<PlaceCheckinSheet> {
  static const List<_PlacePreset> _presets = [
    _PlacePreset(label: 'Quán cà phê', category: 'cafe'),
    _PlacePreset(label: 'Ăn uống', category: 'food'),
    _PlacePreset(label: 'Trường / Lớp học', category: 'campus'),
    _PlacePreset(label: 'Đi chơi / Dạo phố', category: 'hangout'),
  ];

  final TextEditingController _nameController = TextEditingController();
  String _selectedCategory = 'cafe';
  String _selectedLabel = 'Quán cà phê';
  bool _saving = false;
  bool _loadingPois = false;
  bool _refreshingGps = false;
  late double _lat;
  late double _lng;
  double? _accuracyMeters;
  List<NearbyPoiItem> _nearbyPois = const [];

  @override
  void initState() {
    super.initState();
    _lat = widget.lat;
    _lng = widget.lng;
    _accuracyMeters = widget.initialAccuracyMeters;
    _refreshGpsAndPois();
  }

  Future<void> _refreshGpsAndPois() async {
    // Run POI load and fresh GPS fix in parallel so slow network never delays GPS lock.
    final initialPoisFuture = _loadNearbyFor(_lat, _lng);
    final refresher = widget.onRefreshLocation;
    if (refresher == null || !mounted) {
      await initialPoisFuture;
      return;
    }
    setState(() => _refreshingGps = true);
    final prevLat = _lat;
    final prevLng = _lng;
    final fresh = await refresher();
    if (!mounted) return;

    bool shouldReloadPois = false;
    if (fresh != null &&
        fresh.latitude.isFinite &&
        fresh.longitude.isFinite) {
      final hasBetterOrComparableAccuracy = _accuracyMeters == null ||
          !fresh.accuracy.isFinite ||
          fresh.accuracy <= 0 ||
          fresh.accuracy <= _accuracyMeters! + 15.0;
      if (hasBetterOrComparableAccuracy) {
        final moved = Geolocator.distanceBetween(
          prevLat,
          prevLng,
          fresh.latitude,
          fresh.longitude,
        );
        setState(() {
          _lat = fresh.latitude;
          _lng = fresh.longitude;
          if (fresh.accuracy.isFinite && fresh.accuracy > 0) {
            _accuracyMeters = fresh.accuracy;
          }
          _refreshingGps = false;
        });
        shouldReloadPois = moved > 12.0;
      } else {
        setState(() => _refreshingGps = false);
      }
    } else {
      setState(() => _refreshingGps = false);
    }

    await initialPoisFuture;
    if (shouldReloadPois && mounted) {
      await _loadNearbyFor(_lat, _lng);
    }
  }

  Future<void> _loadNearbyFor(double lat, double lng) async {
    final loader = widget.onLoadNearbyPoisAt;
    if (loader == null) return;
    if (mounted) setState(() => _loadingPois = true);
    final items = await loader(lat, lng);
    if (!mounted) return;
    setState(() {
      _loadingPois = false;
      _nearbyPois = items;
      if (items.isNotEmpty &&
          items.first.distanceMeters <= 60 &&
          _nameController.text.isEmpty) {
        _nameController.text = items.first.name;
        _selectedCategory = items.first.category;
        _selectedLabel = items.first.name;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    await HapticMotionService.instance.vibratePing();
    final spotName = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : _selectedLabel;
    await widget.onSavePlace(spotName, _selectedCategory, _lat, _lng);
    if (mounted) Navigator.pop(context);
  }

  Color _colorForCategory(String category) {
    switch (category) {
      case 'cafe':
        return const Color(0xFFF59E0B);
      case 'food':
        return AppColors.roseAlert;
      case 'campus':
        return AppColors.accentBlue;
      case 'hangout':
        return const Color(0xFF8B5CF6);
      default:
        return AppColors.emeraldPulse;
    }
  }

  String _formatDuration(Duration d) {
    if (d.inMinutes < 1) return 'vừa tới';
    if (d.inHours >= 1) {
      return '${d.inHours}g ${d.inMinutes % 60}ph';
    }
    return '${d.inMinutes} phút';
  }

  @override
  Widget build(BuildContext context) {
    final hangout = widget.activeHangout;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.44,
      maxChildSize: 0.92,
      expand: false,
      snap: true,
      snapSizes: const [0.65, 0.92],
      builder: (context, scrollController) {
        return SpatialSheetFrame(
          scrollController: scrollController,
          footer: SpringPressButton(
            pressedScale: 0.96,
            onTap: _saving ? null : _submit,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x400284C7),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_saving)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  else
                    const Icon(Icons.add_location_alt_rounded,
                        color: Colors.white, size: 19),
                  const SizedBox(width: 8),
                  const Text(
                    'Gắn vào bản đồ của tôi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.place_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gắn địa điểm hiện tại',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        Text(
                          hangout != null
                              ? 'Cùng ${hangout.friendName} • ${_formatDuration(hangout.duration)}'
                              : '${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}'
                                  '${_accuracyMeters != null ? ' (±${_accuracyMeters!.round()}m)' : ''}'
                                  '${_refreshingGps ? ' • Đang chốt GPS...' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: 'Tên địa điểm (VD: Trà sữa Đức Hòa, Thư viện...)',
                  hintStyle: const TextStyle(
                      fontSize: 12.5, color: AppColors.textMuted),
                  prefixIcon: const Icon(Icons.edit_location_alt_outlined,
                      size: 18, color: AppColors.accentBlue),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
              if (_loadingPois) ...[
                const SizedBox(height: 12),
                const Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Đang dò quán xá & địa điểm gần bạn...',
                      style:
                          TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ] else if (_nearbyPois.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Địa điểm gợi ý xung quanh',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentBlue,
                  ),
                ),
                const SizedBox(height: 8),
                ..._nearbyPois.map((poi) {
                  final active = _nameController.text.trim() == poi.name;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        HapticMotionService.instance.selection();
                        setState(() {
                          _nameController.text = poi.name;
                          _selectedCategory = poi.category;
                          _selectedLabel = poi.name;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFFEFF6FF)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active
                                ? AppColors.accentBlue
                                : const Color(0xFFE2E8F0),
                            width: active ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _colorForCategory(poi.category)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: JiroCategoryGlyph(
                                  category: poi.category,
                                  color: _colorForCategory(poi.category),
                                  size: 18,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    poi.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  Text(
                                    '${poi.subtitle} • ${poi.distanceMeters}m',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (active)
                              const Icon(Icons.check_circle_rounded,
                                  color: AppColors.accentBlue, size: 19),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
              const SizedBox(height: 12),
              const Text(
                'Chọn nhanh loại địa điểm',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              ..._presets.map((preset) {
                final selected = _selectedCategory == preset.category;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticMotionService.instance.selection();
                      setState(() {
                        _selectedCategory = preset.category;
                        _selectedLabel = preset.label;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFEFF6FF)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? AppColors.accentBlue
                              : const Color(0xFFE2E8F0),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _colorForCategory(preset.category)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: JiroCategoryGlyph(
                                category: preset.category,
                                color: _colorForCategory(preset.category),
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              preset.label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? AppColors.accentBlue
                                    : AppColors.textDark,
                              ),
                            ),
                          ),
                          if (selected)
                            const Icon(Icons.check_circle_rounded,
                                color: AppColors.accentBlue, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (widget.savedCheckins.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Địa điểm đã lưu (${widget.savedCheckins.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                ...widget.savedCheckins.take(6).map((item) {
                  final hh = item.createdAt.hour.toString().padLeft(2, '0');
                  final mm = item.createdAt.minute.toString().padLeft(2, '0');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        JiroCategoryGlyph(
                          category: item.category,
                          color: _colorForCategory(item.category),
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.placeName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                              if (item.withFriendName != null)
                                Text(
                                  'Cùng ${item.withFriendName}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '$hh:$mm',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}
