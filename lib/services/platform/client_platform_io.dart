import 'dart:ffi';
import 'dart:io';

String? currentClientPlatform() {
  if (Platform.isWindows) return 'windows';
  if (Platform.isLinux) return 'linux';
  if (!Platform.isMacOS) return null;

  return switch (Abi.current()) {
    Abi.macosArm64 => 'macos-arm64',
    _ => 'macos-amd64',
  };
}
