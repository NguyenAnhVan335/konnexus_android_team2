import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:konnexus/features/profile/widgets/profile_summary.dart';
import 'package:konnexus/models/user_model.dart';
import 'package:konnexus/theme/app_colors.dart';
import 'package:konnexus/theme/app_theme.dart';
import 'package:konnexus/widgets/konexus_bottom_nav.dart';
import 'package:konnexus/widgets/skeleton.dart';
import 'package:konnexus/widgets/state_views.dart';

/// Khung test màn hình nhỏ 360dp + chữ lớn 1.3 để kiểm tra tràn layout.
Widget _harness(Widget child, {bool scrollable = false}) {
  return MaterialApp(
    theme: AppTheme.light(AppColors.primary),
    home: MediaQuery(
      data: const MediaQueryData(
        size: Size(360, 640),
        textScaler: TextScaler.linear(1.3),
      ),
      child: Scaffold(
        body: scrollable ? SingleChildScrollView(child: child) : child,
      ),
    ),
  );
}

void main() {
  testWidgets('SkeletonBox dựng được ở màn 360dp, textScale 1.3',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        const SkeletonList(
          kind: SkeletonKind.post,
          count: 1,
          padding: EdgeInsets.all(12),
        ),
        scrollable: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byType(SkeletonBox), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('EmptyView hiển thị nội dung và gọi được nút hành động',
      (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      _harness(
        EmptyView(
          message: 'Chưa có dữ liệu',
          icon: Icons.inbox_outlined,
          actionLabel: 'Tạo mới',
          actionIcon: Icons.add,
          onAction: () => taps++,
        ),
        scrollable: true,
      ),
    );

    expect(find.text('Chưa có dữ liệu'), findsOneWidget);
    expect(find.text('Tạo mới'), findsOneWidget);

    await tester.tap(find.text('Tạo mới'));
    await tester.pump();

    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KonexusBottomNav hiện badge tin nhắn và chọn tab',
      (WidgetTester tester) async {
    int selected = -1;
    await tester.pumpWidget(
      _harness(
        Align(
          alignment: Alignment.bottomCenter,
          child: KonexusBottomNav(
            currentIndex: 0,
            badges: const <int, int>{2: 5},
            onSelected: (int index) => selected = index,
          ),
        ),
      ),
    );

    expect(find.text('5'), findsWidgets);
    expect(find.text('Tin nhắn'), findsOneWidget);

    await tester.tap(find.text('Tin nhắn'));
    await tester.pump();

    expect(selected, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileSummary có ảnh bìa, avatar và hàng thống kê ở 360dp',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        const ProfileSummary(
          user: UserModel(
            id: 'u1',
            username: 'nguyenvana',
            note: 'Thích chụp ảnh và đọc sách.',
          ),
          isOwn: true,
          postCount: 12,
          friendCount: 34,
        ),
        scrollable: true,
      ),
    );

    expect(find.text('nguyenvana'), findsOneWidget);
    expect(find.text('Bài viết'), findsOneWidget);
    expect(find.text('Bạn bè'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('34'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
