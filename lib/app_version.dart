abstract final class AppVersion {
  static const value = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0',
  );
}
