class Validators {
  // Phone validation (Chinese mobile number)
  static bool isValidPhone(String? phone) {
    if (phone == null || phone.isEmpty) return false;
    final regex = RegExp(r'^1[3-9]\d{9}$');
    return regex.hasMatch(phone);
  }

  static String? validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return '请输入手机号';
    }
    if (!isValidPhone(value)) {
      return '请输入有效的手机号';
    }
    return null;
  }

  // SMS code validation
  static bool isValidSmsCode(String? code) {
    if (code == null || code.isEmpty) return false;
    final regex = RegExp(r'^\d{6}$');
    return regex.hasMatch(code);
  }

  static String? validateSmsCode(String? value) {
    if (value == null || value.isEmpty) {
      return '请输入验证码';
    }
    if (!isValidSmsCode(value)) {
      return '验证码为6位数字';
    }
    return null;
  }

  // Title validation
  static String? validateGuideTitle(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '请输入攻略标题';
    }
    if (value.trim().length > 50) {
      return '标题不能超过50个字符';
    }
    return null;
  }

  static String? validateCardTitle(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '请输入卡片标题';
    }
    if (value.trim().length > 100) {
      return '标题不能超过100个字符';
    }
    return null;
  }

  // Destination validation
  static String? validateDestination(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '请输入目的地';
    }
    if (value.trim().length > 30) {
      return '目的地不能超过30个字符';
    }
    return null;
  }

  // Time range validation (format: HH:mm-HH:mm)
  static bool isValidTimeRange(String? timeRange) {
    if (timeRange == null || timeRange.isEmpty) return true; // Optional
    final regex =
        RegExp(r'^([01]\d|2[0-3]):([0-5]\d)-([01]\d|2[0-3]):([0-5]\d)$');
    return regex.hasMatch(timeRange);
  }

  static String? validateTimeRange(String? value) {
    if (value == null || value.isEmpty) return null; // Optional
    if (!isValidTimeRange(value)) {
      return '时间格式应为 HH:mm-HH:mm，如 09:00-11:00';
    }
    return null;
  }
}
