class AppUpdateInfo {
  final String version;
  final String releaseUrl;
  final String? androidApkUrl;
  final String? iosIpaUrl;
  final String title;
  final String notes;

  const AppUpdateInfo({
    required this.version,
    required this.releaseUrl,
    required this.androidApkUrl,
    required this.iosIpaUrl,
    required this.title,
    required this.notes,
  });

  factory AppUpdateInfo.fromGitHubRelease(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    String? findAsset(String suffix) {
      for (final asset in assets) {
        final name = asset['name']?.toString().toLowerCase() ?? '';
        if (name.endsWith(suffix)) {
          return asset['browser_download_url']?.toString();
        }
      }
      return null;
    }

    return AppUpdateInfo(
      version:
          (json['tag_name']?.toString() ?? '').replaceFirst(RegExp(r'^v'), ''),
      releaseUrl: json['html_url']?.toString() ?? '',
      androidApkUrl: findAsset('.apk'),
      iosIpaUrl: findAsset('.ipa'),
      title: json['name']?.toString() ?? 'Jiro Map update',
      notes: json['body']?.toString() ?? '',
    );
  }
}
