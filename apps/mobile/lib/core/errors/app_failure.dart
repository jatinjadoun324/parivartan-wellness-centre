/// Centralized application error types for predictable UI error states
/// without leaking raw backend stack traces or SQL details.
sealed class AppFailure {
  const AppFailure(this.message, {this.code});

  final String message;
  final String? code;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Unable to connect. Please check your internet connection.',
  ]) : super(code: 'NETWORK_ERROR');
}

class AuthFailure extends AppFailure {
  const AuthFailure([
    super.message = 'Your session has expired. Please sign in again.',
  ]) : super(code: 'AUTH_ERROR');
}

class PermissionFailure extends AppFailure {
  const PermissionFailure([
    super.message = 'You do not have permission to perform this action.',
  ]) : super(code: 'FORBIDDEN');
}

class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message) : super(code: 'VALIDATION_ERROR');
}

class UnknownFailure extends AppFailure {
  const UnknownFailure([
    super.message = 'Something went wrong. Please try again.',
  ]) : super(code: 'UNKNOWN_ERROR');
}

/// Maps arbitrary thrown exceptions into safe, user-facing [AppFailure]s.
AppFailure mapErrorToFailure(Object error) {
  if (error is AppFailure) return error;
  final text = error.toString().toLowerCase();
  if (text.contains('socketexception') || text.contains('network')) {
    return const NetworkFailure();
  }
  if (text.contains('unauthorized') || text.contains('jwt')) {
    return const AuthFailure();
  }
  if (text.contains('forbidden') || text.contains('permission')) {
    return const PermissionFailure();
  }
  return const UnknownFailure();
}
