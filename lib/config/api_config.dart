class ApiConfig {
  const ApiConfig._();

  static const bool useMockApi = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  /// Public web address encoded in organizer activity QR codes.
  ///
  /// Leave this empty to use the address currently open in the browser. During
  /// local mobile testing, set it to the computer's LAN address, for example
  /// `http://192.168.1.100:8081`.
  static const String qrBaseUrl = String.fromEnvironment(
    'QR_BASE_URL',
    defaultValue: '',
  );

  static Uri endpoint(String path) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$normalizedBase$normalizedPath');
  }
}
