import 'dart:io';

import 'package:path/path.dart' as p;

/// Builds isolated temporary Flutter project trees for unit and CLI tests.
class TestProjectBuilder {
  TestProjectBuilder()
      : rootDir =
            Directory.systemTemp.createTempSync('flutter_preflight_test_');

  final Directory rootDir;

  String get path => rootDir.path;

  /// Writes a UTF-8 file at [relativePosixPath], creating parent directories.
  File writeFile(String relativePosixPath, String content) {
    final file = File(
      p.joinAll(<String>[rootDir.path, ...relativePosixPath.split('/')]),
    );
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
    return file;
  }

  /// Writes a binary file of [byteCount] zero bytes at [relativePosixPath].
  File writeBytes(String relativePosixPath, int byteCount) {
    final file = File(
      p.joinAll(<String>[rootDir.path, ...relativePosixPath.split('/')]),
    );
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(List<int>.filled(byteCount, 0));
    return file;
  }

  /// Creates a valid baseline Flutter project with iOS, Android, and lib files.
  void seedValidFlutterApp({
    String version = '1.0.0+1',
    String extraDeps = '',
    String assetsYaml = '',
    String extraPlistKeys = '',
    String privacyManifest = _validPrivacyManifest,
    String podfileTarget = "platform :ios, '13.0'",
    String pbxprojTarget = 'IPHONEOS_DEPLOYMENT_TARGET = 13.0;',
    String applicationId = 'com.acme.sampleapp',
    String androidMinSdk = '24',
    String manifestAttrs = '',
  }) {
    writeFile('pubspec.yaml', '''
name: sample_app
description: Sample Flutter app for tests
publish_to: none
version: $version

environment:
  sdk: ^3.5.0

dependencies:
  flutter:
    sdk: flutter
$extraDeps

$assetsYaml
''');

    writeFile('lib/main.dart', '''
void main() {
  // Sample app entrypoint
}
''');

    writeFile('ios/Runner/Info.plist', '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>sample_app</string>
$extraPlistKeys
</dict>
</plist>
''');

    writeFile('ios/Runner/PrivacyInfo.xcprivacy', privacyManifest);
    writeFile('ios/Podfile', '''
$podfileTarget
use_frameworks!
''');
    writeFile('ios/Runner.xcodeproj/project.pbxproj', '''
// !\$*UTF8*\$!
{
  buildSettings = {
    $pbxprojTarget
  };
}
''');

    writeFile('android/app/src/main/AndroidManifest.xml', '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application android:label="sample_app" $manifestAttrs>
  </application>
</manifest>
''');

    writeFile('android/app/build.gradle.kts', '''
android {
  defaultConfig {
    applicationId = "$applicationId"
    minSdk = $androidMinSdk
  }
}
''');
  }

  void dispose() {
    if (rootDir.existsSync()) {
      rootDir.deleteSync(recursive: true);
    }
  }
}

const String _validPrivacyManifest = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>NSPrivacyTracking</key>
  <false/>
  <key>NSPrivacyCollectedDataTypes</key>
  <array/>
  <key>NSPrivacyAccessedAPITypes</key>
  <array>
    <dict>
      <key>NSPrivacyAccessedAPIType</key>
      <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
      <key>NSPrivacyAccessedAPITypeReasons</key>
      <array>
        <string>CA92.1</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
''';
