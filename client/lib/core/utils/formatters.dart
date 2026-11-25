class Formatters {
  // Đổi m/s sang km/h
  static double toKmh(double metersPerSecond) {
    if (metersPerSecond <= 0) return 0.0;
    return metersPerSecond * 3.6;
  }

  // Format text km/h
  static String formatSpeed(double speedKmh) {
    return '${speedKmh.toInt()} km/h';
  }
}
