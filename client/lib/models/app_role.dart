enum AppRole {
  guest,
  huflit;

  bool get isHuflit => this == AppRole.huflit;
  bool get isGuest => this == AppRole.guest;

  String get wireName => isHuflit ? 'huflit' : 'guest';
  String get label => isHuflit ? 'Sinh viên HUFLIT' : 'Vào thẳng (Khách)';
  String get shortBadge => isHuflit ? 'HUFLIT' : 'KHÁCH';

  static AppRole fromWire(dynamic raw, {bool fallbackIsHuflit = false}) {
    final text = raw?.toString().trim().toLowerCase();
    if (text == 'huflit') return AppRole.huflit;
    if (text == 'guest') return AppRole.guest;
    return fallbackIsHuflit ? AppRole.huflit : AppRole.guest;
  }
}
