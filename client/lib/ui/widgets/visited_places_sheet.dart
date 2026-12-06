import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../services/hangout_checkin_service.dart';
import '../../services/haptic_motion_service.dart';
import 'jiro_icons.dart';
import 'tactile_motion.dart';

class VisitedPlacesSheet extends StatefulWidget {
  final List<SavedPlaceCheckin> places;
  final bool darkMode;
  final VoidCallback onAddPlace;
  final ValueChanged<SavedPlaceCheckin> onSelectPlace;
  final Future<bool> Function(String id, String newName) onRenamePlace;
  final Future<bool> Function(String id) onDeletePlace;
  final Future<void> Function()? onClearAll;

  const VisitedPlacesSheet({
    super.key,
    required this.places,
    this.darkMode = false,
    required this.onAddPlace,
    required this.onSelectPlace,
    required this.onRenamePlace,
    required this.onDeletePlace,
    this.onClearAll,
  });

  @override
  State<VisitedPlacesSheet> createState() => _VisitedPlacesSheetState();
}

class _VisitedPlacesSheetState extends State<VisitedPlacesSheet> {
  String _filter = 'all';

  static const _filters = [
    ('all', 'Tất cả'),
    ('today', 'Hôm nay'),
    ('friends', 'Cùng bạn'),
    ('cafe', 'Cà phê'),
    ('food', 'Ăn uống'),
    ('campus', 'Trường học'),
    ('hangout', 'Tụ tập'),
  ];

  late List<SavedPlaceCheckin> _items;

  @override
  void initState() {
    super.initState();
    _items = List<SavedPlaceCheckin>.from(widget.places);
  }

  List<SavedPlaceCheckin> get _filteredItems {
    final now = DateTime.now();
    return _items.where((p) {
      switch (_filter) {
        case 'today':
          return p.lastVisitedAt.year == now.year &&
              p.lastVisitedAt.month == now.month &&
              p.lastVisitedAt.day == now.day;
        case 'friends':
          return p.withFriendName != null && p.withFriendName!.isNotEmpty;
        case 'cafe':
        case 'food':
        case 'campus':
        case 'hangout':
          return p.category == _filter;
        default:
          return true;
      }
    }).toList();
  }

  Color _colorFor(String category) {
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

  String _formatStamp(SavedPlaceCheckin item) {
    final d = item.lastVisitedAt;
    final now = DateTime.now();
    final sameDay =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    final datePart = sameDay
        ? 'Hôm nay $hh:$mm'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $hh:$mm';
    final parts = <String>[datePart];
    if (item.durationMinutes > 0) {
      parts.add('Ở lại ${item.durationMinutes} ph');
    }
    if (item.isAutoCaptured) {
      parts.add('Tự động');
    }
    return parts.join(' • ');
  }

  Future<void> _promptRename(SavedPlaceCheckin item) async {
    final controller = TextEditingController(text: item.placeName);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi tên địa điểm'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 48,
          decoration: const InputDecoration(
            hintText: 'Nhập tên quán hoặc khu vực...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName == null || nextName.isEmpty) return;
    final ok = await widget.onRenamePlace(item.id, nextName);
    if (!mounted || !ok) return;
    setState(() {
      final idx = _items.indexWhere((e) => e.id == item.id);
      if (idx >= 0) {
        _items[idx] = _items[idx].copyWith(placeName: nextName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final textPrimary = dark ? AppColors.textWhite : AppColors.textDark;
    final textSecondary = dark ? const Color(0xFF94A3B8) : AppColors.textMuted;
    final cardFill = dark ? const Color(0x14FFFFFF) : const Color(0xFFF8FAFC);
    final cardBorder = dark ? const Color(0x26FFFFFF) : const Color(0xFFE2E8F0);
    final filtered = _filteredItems;
    final totalVisits =
        _items.fold<int>(0, (sum, item) => sum + item.visitCount);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      snap: true,
      snapSizes: const [0.72, 0.94],
      builder: (context, scrollController) {
        return SpatialSheetFrame(
          darkMode: dark,
          scrollController: scrollController,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Địa điểm đã đi qua',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_items.length} địa điểm • $totalVisits lượt ghé • Tự lưu khi dừng ≥ 3 phút',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onAddPlace();
                    },
                    icon: const Icon(Icons.add_location_alt_rounded, size: 17),
                    label: const Text(
                      'Ghim',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accentBlue,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded,
                        size: 20, color: textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _filters.map((entry) {
                    final key = entry.$1;
                    final label = entry.$2;
                    final active = _filter == key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(label),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : textPrimary,
                        ),
                        selected: active,
                        selectedColor: AppColors.accentBlue,
                        backgroundColor:
                            dark ? const Color(0x18FFFFFF) : Colors.white,
                        side: BorderSide(
                          color: active ? AppColors.accentBlue : cardBorder,
                        ),
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          HapticMotionService.instance.selection();
                          setState(() => _filter = key);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),

              if (filtered.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardFill,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.place_rounded,
                          size: 32, color: AppColors.skyGlow),
                      const SizedBox(height: 8),
                      Text(
                        _items.isEmpty
                            ? 'Chưa có địa điểm nào được lưu.'
                            : 'Không có địa điểm phù hợp bộ lọc này.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Khi bạn dừng chân tại quán hoặc khu vực từ 3 phút trở lên, Jiro Map sẽ tự động ghi lại — hoặc bấm "Ghim" để lưu ngay.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((item) {
                  final catColor = _colorFor(item.category);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () {
                        HapticMotionService.instance.selection();
                        Navigator.pop(context);
                        widget.onSelectPlace(item);
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: cardFill,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: cardBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: catColor.withValues(
                                    alpha: dark ? 0.22 : 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: JiroCategoryGlyph(
                                  category: item.category,
                                  color: catColor,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.placeName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (item.visitCount > 1)
                                        Container(
                                          margin:
                                              const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.emeraldPulse
                                                .withValues(
                                                    alpha: dark ? 0.24 : 0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${item.visitCount}×',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.emeraldPulse,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatStamp(item),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                  if (item.withFriendName != null &&
                                      item.withFriendName!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        'Cùng ${item.withFriendName}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.skyGlow,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Đổi tên',
                              icon: Icon(Icons.edit_location_alt_outlined,
                                  size: 17, color: textSecondary),
                              onPressed: () => _promptRename(item),
                            ),
                            IconButton(
                              tooltip: 'Xóa',
                              icon: Icon(Icons.close_rounded,
                                  size: 17, color: textSecondary),
                              onPressed: () async {
                                HapticMotionService.instance.selection();
                                final ok = await widget.onDeletePlace(item.id);
                                if (mounted && ok) {
                                  setState(() => _items
                                      .removeWhere((e) => e.id == item.id));
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

              if (_items.isNotEmpty && widget.onClearAll != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () async {
                      await widget.onClearAll!();
                      if (mounted) setState(() => _items.clear());
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.roseAlert,
                    ),
                    child: const Text(
                      'Xóa toàn bộ lịch sử',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
