/// Build-time configuration (`--dart-define`).
///
/// - `API_BASE_URL`: the backend. Default is the host machine as seen from the Android emulator.
///   On a physical phone use `http://<your-PC-LAN-IP>:8000/api/v1`.
/// - `USE_MOCK=true`: run every feature against its MockRepository (no backend needed).
class AppConfig {
  const AppConfig._();

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const useMock = bool.fromEnvironment('USE_MOCK');
}
