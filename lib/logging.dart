import 'dart:developer' as developer;

// Errors and warnings go to `dart:developer`, so they show in the debug
// console, `flutter logs` and DevTools. Nothing sensitive is logged: no request
// or response bodies, no names and no ids.
const _name = 'salon';

void logWarning(String message) =>
    developer.log(message, name: _name, level: 900);

void logError(String where, Object error, [StackTrace? stackTrace]) =>
    developer.log(
      '$where failed: ${error.runtimeType}',
      name: _name,
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
