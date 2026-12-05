/// Konfigurasi URL FastAPI ML Service, dibaca lewat --dart-define.
///
/// Contoh di env.json:
///   "ML_API_URL": "http://localhost:8000"
/// (Untuk emulator Android gunakan "http://10.0.2.2:8000", atau URL cloud
/// saat sudah di-deploy.)
abstract final class MlApiConfig {
  static const baseUrl = String.fromEnvironment('ML_API_URL');

  static bool get isConfigured => baseUrl.trim().isNotEmpty;

  static String get normalizedBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
