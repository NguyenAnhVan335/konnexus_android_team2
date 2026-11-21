import 'package:flutter/material.dart';

import '../../../models/friendship_model.dart';
import '../../../models/user_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/avatar_view.dart';
import '../../../widgets/surface_card.dart';

/// Khối thông tin đầu trang cá nhân: avatar, tên, mô tả, địa chỉ, thống kê.
class ProfileSummary extends StatelessWidget {
  const ProfileSummary({
    super.key,
    required this.user,
    required this.isOwn,
    required this.postCount,
    this.friendCount,
    this.address,
    this.relationship,
  });

  final UserModel user;
  final bool isOwn;
  final int postCount;
  final int? friendCount;
  final String? address;
  final RelationshipModel? relationship;

  static const double _bannerHeight = 128;
  static const double _avatarSize = 88;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final String? note = user.note?.trim();
    final String? place = address?.trim();
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                height: _bannerHeight,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppSpacing.radiusLg),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      primary,
                      AppColors.primaryLight,
                      AppColors.primaryDark,
                    ],
                  ),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      Icons.hub_outlined,
                      size: 90,
                      color: Colors.white.withAlpha(28),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 52, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const SizedBox(width: _avatarSize + 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (user.username.trim().isNotEmpty)
                                Text(
                                  '@${user.username.trim()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                              if (!isOwn) ...<Widget>[
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: primary.withAlpha(isDark ? 60 : 20),
                                    borderRadius: AppSpacing.pillRadius,
                                  ),
                                  child: Text(
                                    relationship?.status.label ??
                                        'Chưa kết bạn',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.primarySoft
                                          : AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (note != null && note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        note,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (place != null && place.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Icon(Icons.place_outlined, size: 13, color: muted),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: StatBlock(
                            value: '$postCount',
                            label: 'Bài viết',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatBlock(
                            value: friendCount == null ? '—' : '$friendCount',
                            label: 'Bạn bè',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: _bannerHeight - _avatarSize / 2,
            left: 16,
            child: GestureDetector(
              onTap: () => _openAvatar(context),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.white,
                    width: 2,
                  ),
                  boxShadow:
                      isDark ? const <BoxShadow>[] : AppSpacing.shadowSoft,
                ),
                child: AvatarView(
                  name: user.displayName,
                  imageUrl: user.avatarUrl,
                  size: _avatarSize - 8,
                  showOnlineDot: true,
                  isOnline: user.isOnline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mở avatar kích thước lớn, chạm ra ngoài để đóng.
  void _openAvatar(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: Center(
              child: AvatarView(
                name: user.displayName,
                imageUrl: user.avatarUrl,
                size: 240,
                showOnlineDot: true,
                isOnline: user.isOnline,
              ),
            ),
          );
        },
      ),
    );
  }
}
