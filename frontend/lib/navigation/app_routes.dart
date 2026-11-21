/// Tên route dùng chung (không hardcode chuỗi trong màn hình).
class AppRoutes {
  const AppRoutes._();

  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String search = '/search';
  static const String friends = '/friends';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String changePassword = '/profile/change-password';
  static const String activityHistory = '/profile/activity';
  static const String savedPosts = '/profile/saved';
  static const String blockedUsers = '/settings/blocked';
  static const String settings = '/settings';
  static const String postDetail = '/post/detail';
  static const String postComposer = '/post/composer';
  static const String chat = '/messages/chat';
  static const String chatInfo = '/messages/chat/info';
  static const String groupInfo = '/messages/group/info';
  static const String createGroup = '/messages/group/create';
  static const String admin = '/admin';
}
