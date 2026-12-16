enum PasswordStrengthLevel { empty, weak, fair, good, strong }

class PasswordStrength {
  const PasswordStrength({
    required this.level,
    required this.score,
    required this.label,
    required this.hasMinLength,
    required this.hasLetter,
    required this.hasNumber,
    required this.hasUpperOrSpecial,
  });

  final PasswordStrengthLevel level;
  final double score; // 0.0 to 1.0
  final String label;
  final bool hasMinLength;
  final bool hasLetter;
  final bool hasNumber;
  final bool hasUpperOrSpecial;
}

class AppValidators {
  AppValidators._();

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _pkPhoneRegex = RegExp(r'^(\+92|0)?3\d{9}$');
  static final _pkFormattedPhoneRegex = RegExp(r'^03\d{2}-\d{7}$');

  static String? requiredField(
    String? value, {
    String label = 'This field',
    bool isUrdu = false,
  }) {
    if (value == null || value.trim().isEmpty) {
      return isUrdu ? '$label ضروری ہے' : '$label is required';
    }
    return null;
  }

  static String? fullName(String? value, {bool isUrdu = false}) {
    if (value == null || value.trim().isEmpty) {
      return isUrdu ? 'پورا نام درج کرنا ضروری ہے' : 'Full name is required';
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return isUrdu
          ? 'نام کم از کم 2 حروف کا ہونا چاہیے'
          : 'Name must be at least 2 characters';
    }
    if (trimmed.length > 100) {
      return isUrdu
          ? 'نام زیادہ سے زیادہ 100 حروف کا ہو سکتا ہے'
          : 'Name must be at most 100 characters';
    }
    return null;
  }

  static String? email(String? value, {bool isUrdu = false}) {
    if (value == null || value.trim().isEmpty) {
      return isUrdu ? 'ای میل ایڈریس ضروری ہے' : 'Email address is required';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return isUrdu
          ? 'درست ای میل ایڈریس درج کریں'
          : 'Enter a valid email address';
    }
    return null;
  }

  /// Validates Pakistani mobile format (e.g. 0300-1234567, 03001234567, or +923001234567).
  static String? pakistanPhone(String? value, {bool isUrdu = false}) {
    if (value == null || value.trim().isEmpty) {
      return isUrdu ? 'فون نمبر ضروری ہے' : 'Phone number is required';
    }
    final trimmed = value.trim();
    final compact = trimmed.replaceAll(RegExp(r'[\s-]'), '');
    if (!_pkFormattedPhoneRegex.hasMatch(trimmed) &&
        !_pkPhoneRegex.hasMatch(compact)) {
      return isUrdu
          ? 'درست فارمیٹ 03XX-XXXXXXX استعمال کریں (مثلاً 0300-1234567)'
          : 'Use format 03XX-XXXXXXX (e.g. 0300-1234567)';
    }
    return null;
  }

  static String? password(String? value, {bool isUrdu = false}) {
    if (value == null || value.isEmpty) {
      return isUrdu ? 'پاس ورڈ ضروری ہے' : 'Password is required';
    }
    if (value.length < 8) {
      return isUrdu
          ? 'پاس ورڈ کم از کم 8 حروف کا ہونا چاہیے'
          : 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(value)) {
      return isUrdu
          ? 'پاس ورڈ میں کم از کم ایک انگریزی حرف شامل کریں'
          : 'Password must include at least one letter';
    }
    if (!RegExp(r'\d').hasMatch(value)) {
      return isUrdu
          ? 'پاس ورڈ میں کم از کم ایک ہندسہ شامل کریں'
          : 'Password must include at least one number';
    }
    return null;
  }

  static String? loginPassword(String? value, {bool isUrdu = false}) {
    if (value == null || value.isEmpty) {
      return isUrdu ? 'پاس ورڈ ضروری ہے' : 'Password is required';
    }
    return null;
  }

  static String? confirmPassword(
    String? value,
    String originalPassword, {
    bool isUrdu = false,
  }) {
    if (value == null || value.isEmpty) {
      return isUrdu
          ? 'براہ کرم پاس ورڈ کی تصدیق کریں'
          : 'Please confirm your password';
    }
    if (value != originalPassword) {
      return isUrdu ? 'دونوں پاس ورڈ آپس میں نہیں ملتے' : 'Passwords do not match';
    }
    return null;
  }

  static PasswordStrength evaluatePasswordStrength(
    String password, {
    bool isUrdu = false,
  }) {
    if (password.isEmpty) {
      return const PasswordStrength(
        level: PasswordStrengthLevel.empty,
        score: 0.0,
        label: '',
        hasMinLength: false,
        hasLetter: false,
        hasNumber: false,
        hasUpperOrSpecial: false,
      );
    }

    final hasMinLength = password.length >= 8;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasNumber = RegExp(r'\d').hasMatch(password);
    final hasUpperOrSpecial =
        RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-]').hasMatch(password);
    final hasBonusLength = password.length >= 12;

    int points = 0;
    if (hasMinLength) points++;
    if (hasLetter) points++;
    if (hasNumber) points++;
    if (hasUpperOrSpecial || hasBonusLength) points++;

    if (!hasMinLength || points <= 1) {
      return PasswordStrength(
        level: PasswordStrengthLevel.weak,
        score: 0.25,
        label: isUrdu ? 'کمزور' : 'Weak',
        hasMinLength: hasMinLength,
        hasLetter: hasLetter,
        hasNumber: hasNumber,
        hasUpperOrSpecial: hasUpperOrSpecial,
      );
    }
    if (points == 2) {
      return PasswordStrength(
        level: PasswordStrengthLevel.fair,
        score: 0.5,
        label: isUrdu ? 'درمیانہ' : 'Fair',
        hasMinLength: hasMinLength,
        hasLetter: hasLetter,
        hasNumber: hasNumber,
        hasUpperOrSpecial: hasUpperOrSpecial,
      );
    }
    if (points == 3) {
      return PasswordStrength(
        level: PasswordStrengthLevel.good,
        score: 0.75,
        label: isUrdu ? 'اچھا' : 'Good',
        hasMinLength: hasMinLength,
        hasLetter: hasLetter,
        hasNumber: hasNumber,
        hasUpperOrSpecial: hasUpperOrSpecial,
      );
    }
    return PasswordStrength(
      level: PasswordStrengthLevel.strong,
      score: 1.0,
      label: isUrdu ? 'مضبوط' : 'Strong',
      hasMinLength: hasMinLength,
      hasLetter: hasLetter,
      hasNumber: hasNumber,
      hasUpperOrSpecial: hasUpperOrSpecial,
    );
  }
}
