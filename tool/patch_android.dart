import 'dart:io';

/// Adds what `flutter create` leaves out: network access in release builds
/// and the app's display name. Safe to run more than once.
void main() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) {
    stderr.writeln('android/ not found; run flutter create first.');
    exit(1);
  }
  var s = f.readAsStringSync();
  if (!s.contains('android.permission.INTERNET')) {
    s = s.replaceFirstMapped(
      RegExp(r'<manifest[^>]*>'),
      (m) => '${m[0]}\n    <uses-permission android:name="android.permission.INTERNET"/>',
    );
  }
  s = s.replaceFirst(RegExp('android:label="[^"]*"'), 'android:label="Boardgames"');
  f.writeAsStringSync(s);
  stdout.writeln('Android manifest is ready.');
}
