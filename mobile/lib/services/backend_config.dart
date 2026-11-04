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
    this.timeout = const Duration(seconds: 10),
  });

  final String baseUrl;
  final Duration timeout;

  Uri endpoint(String path) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path');
}
