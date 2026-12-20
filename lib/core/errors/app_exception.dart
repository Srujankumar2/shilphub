/// Base application exception hierarchy for repositories and services.
class AppException implements Exception {
  const AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => code != null ? '[$code] $message' : message;
}

class BackendNotConnectedException extends AppException {
  const BackendNotConnectedException([
    super.message =
        'Supabase backend is not connected in this UI preview phase. '
        'No changes were written to a live database.',
  ]) : super(code: 'backend_not_connected');
}

class NotFoundException extends AppException {
  const NotFoundException([super.message = 'Requested resource was not found.'])
    : super(code: 'not_found');
}

class ValidationException extends AppException {
  const ValidationException(super.message) : super(code: 'validation_error');
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'You do not have permission to perform this action.',
  ]) : super(code: 'unauthorized');
}
