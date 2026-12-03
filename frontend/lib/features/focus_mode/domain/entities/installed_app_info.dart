import 'dart:typed_data';

class InstalledAppInfo {
  final String packageName;
  final String appName;
  final bool isSystemApp;
  final bool isEssential;
  final Uint8List? iconBytes;

  const InstalledAppInfo({
    required this.packageName,
    required this.appName,
    this.isSystemApp = false,
    this.isEssential = false,
    this.iconBytes,
  });

  factory InstalledAppInfo.fromMap(Map<dynamic, dynamic> map) {
    final pkg = map['packageName']?.toString() ?? '';
    return InstalledAppInfo(
      packageName: pkg,
      appName: map['appName']?.toString() ?? pkg,
      isSystemApp: map['isSystemApp'] as bool? ?? false,
      isEssential: (map['isEssential'] as bool? ?? false) ||
          EssentialAppGuard.isEssentialPackage(pkg),
      iconBytes: map['iconBytes'] is Uint8List
          ? map['iconBytes'] as Uint8List
          : null,
    );
  }
}

class EssentialAppGuard {
  static const String motPackageName = 'com.wovzo.mind_on_track';

  static const Set<String> _essentialPrefixesAndPackages = {
    motPackageName,
    'com.android.dialer',
    'com.google.android.dialer',
    'com.samsung.android.dialer',
    'com.android.emergency',
    'com.android.phone',
    'com.android.settings',
    'com.android.systemui',
    'com.android.contacts',
    'com.google.android.contacts',
    'com.android.server.telecom',
    'com.google.android.apps.safetyhub',
  };

  static bool isEssentialPackage(String packageName) {
    final lower = packageName.trim().toLowerCase();
    if (lower.isEmpty) return true;
    if (_essentialPrefixesAndPackages.contains(lower)) return true;
    return lower.contains('dialer') ||
        lower.contains('emergency') ||
        lower.contains('telecom');
  }
}
