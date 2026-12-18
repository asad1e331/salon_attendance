/// Every failure the app can show. [message] is safe to display to staff.
sealed class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class NetworkException extends ApiException {
  const NetworkException()
      : super('Cannot reach the server. Check your connection.');
}

class RequestTimeoutException extends ApiException {
  const RequestTimeoutException()
      : super('The server took too long to answer.');
}

class ServerException extends ApiException {
  const ServerException(this.statusCode)
      : super('The server returned an error ($statusCode).');
  final int statusCode;
}

class BadResponseException extends ApiException {
  const BadResponseException()
      : super('The server sent data the app could not read.');
}

class ConflictException extends ApiException {
  const ConflictException()
      : super('Someone else already decided this request.');
}
