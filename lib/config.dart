/// Checks the server address given with `--dart-define=API_URL=...` and returns
/// it without a trailing slash. Throws [FormatException] with a clear message
/// instead of failing later with a confusing network error.
String validateApiUrl(String raw) {
  final value = raw.trim();
  final uri = Uri.tryParse(value);
  final valid = uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      !uri.hasFragment;
  if (!valid) {
    throw FormatException(
      'API_URL must look like https://host or http://host:8080 '
      '(no password, query or fragment). Got "$value".',
    );
  }
  return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
}
