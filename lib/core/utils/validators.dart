/// Shared validation logic reused across Web and Android forms.
abstract final class Validators {
  static String? requiredField(String? value, {String fieldName = 'Field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required.';
    }
    return null;
  }

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email is required.';
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(trimmed)) return 'Enter a valid email address.';
    return null;
  }

  static String? phone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Phone number is required.';
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return 'Enter a valid 10+ digit phone number.';
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != original) return 'Passwords do not match.';
    return null;
  }

  static String? positiveNumber(String? value, {String fieldName = 'Value'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$fieldName is required.';
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return '$fieldName must be greater than 0.';
    }
    return null;
  }

  static String? positiveInt(String? value, {String fieldName = 'Value'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$fieldName is required.';
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return '$fieldName must be a positive whole number.';
    }
    return null;
  }
}
