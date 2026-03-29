class Constants {
  // App info
  static const String appName = 'TravelCraft';
  static const String appVersion = '1.0.0';

  // Tencent CloudBase config
  static const String tencentCloudEnvId = 'travelcraft-4gclrs7ub9da33a9';

  // Amap config (replace with your own)
  static const String amapAndroidKey = 'YOUR_AMAP_ANDROID_KEY';
  static const String amapIosKey = 'YOUR_AMAP_IOS_KEY';

  // Pagination
  static const int defaultPageSize = 20;

  // Validation
  static const int minTitleLength = 1;
  static const int maxGuideTitleLength = 50;
  static const int maxCardTitleLength = 100;
  static const int maxDestinationLength = 30;

  // File upload
  static const int maxAvatarSize = 2 * 1024 * 1024; // 2MB
  static const int maxCoverSize = 5 * 1024 * 1024; // 5MB
  static const int avatarWidth = 200;
  static const int avatarHeight = 200;
  static const int coverWidth = 800;
  static const int coverHeight = 600;

  // Error messages
  static const String errorNetwork = '网络连接失败，请检查网络';
  static const String errorSmsSend = '验证码发送失败，请稍后重试';
  static const String errorSmsCode = '验证码错误或已过期';
  static const String errorSave = '保存失败，请重试';
  static const String errorUpload = '图片上传失败';
}

class RouteNames {
  static const String splash = '/';
  static const String login = '/login';
  static const String home = '/home';
  static const String guideEdit = '/guide/edit';
  static const String guideDetail = '/guide';
  static const String profile = '/profile';
}