/// Build-time settings, passed with `--dart-define`.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.useMockData});

  /// Reads the build's settings and refuses to start on an unsafe one.
  factory AppConfig.fromEnvironment() {
    const config = AppConfig(
      apiBaseUrl: String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://10.0.2.2:8000',
      ),
      useMockData: bool.fromEnvironment('USE_MOCK_DATA'),
    );
    config.validate(isRelease: const bool.fromEnvironment('dart.vm.product'));
    return config;
  }

  /// Origin of the API, without the `/api/v1` prefix. The default reaches a
  /// server on the host machine from the Android emulator.
  final String apiBaseUrl;

  /// Runs the app on an in-memory copy of the API, with no server.
  final bool useMockData;

  /// Dart's HTTP client does not follow the platform cleartext rules, so the
  /// HTTPS requirement for release builds has to be enforced here.
  void validate({required bool isRelease}) {
    if (useMockData) return;
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.hasAuthority) {
      throw StateError('API_BASE_URL is not a valid URL: $apiBaseUrl');
    }
    if (isRelease && uri.scheme != 'https') {
      throw StateError('Release builds require an https API_BASE_URL.');
    }
  }
}
