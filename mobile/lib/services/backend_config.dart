/// Build-time configurable local development endpoint.
///
/// Use `--dart-define=SMARTSOL_BACKEND_URL=<URL>` when the backend changes.
/// The default is for a USB-connected Android device using `adb reverse`.
class BackendConfig {
  const BackendConfig({
    this.baseUrl = const String.fromEnvironment(
      'SMARTSOL_BACKEND_URL',
      defaultValue: 'http://127.0.0.1:8000',
    ),
    this.hosted = const bool.fromEnvironment('SMARTSOL_HOSTED'),
    this.timeout = const Duration(seconds: 15),
    this.aiTimeout = const Duration(seconds: 150),
  });

  final String baseUrl;
  final bool hosted;
  final Duration timeout;
  final Duration aiTimeout;

  Uri endpoint(String path) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path');
}
