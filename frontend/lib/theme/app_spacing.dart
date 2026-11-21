import 'package:flutter/material.dart';

/// Khoảng cách, bo góc, bóng dùng chung để giao diện nhất quán giữa các màn hình.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Bo góc thống nhất cho card / ô nhập / dialog / bottom sheet.
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 16;

  /// Chiều cao chung của FilledButton / OutlinedButton / TextButton.
  static const double buttonHeight = 46;

  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(16));
  static const BorderRadius fieldRadius = BorderRadius.all(Radius.circular(14));
  static const BorderRadius dialogRadius =
      BorderRadius.all(Radius.circular(16));
  static const BorderRadius sheetRadius =
      BorderRadius.vertical(top: Radius.circular(16));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(999));

  /// Bóng nhẹ dùng cho card ở chế độ sáng (dark mode dùng viền sáng thay bóng).
  static const List<BoxShadow> shadowSoft = <BoxShadow>[
    BoxShadow(
      color: Color(0x140E526D),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];

  /// Bóng cho khối nổi (FAB, thanh bình luận dính đáy).
  static const List<BoxShadow> shadowElevated = <BoxShadow>[
    BoxShadow(
      color: Color(0x1F0E526D),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: 16);
  static const EdgeInsets cardPadding = EdgeInsets.all(14);
}
