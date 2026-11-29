import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Thanh điều hướng dưới cùng (Material 3 NavigationBar):
/// Trang chủ / Khám phá / Tin nhắn / Bạn bè / Cá nhân.
class KonexusBottomNav extends StatelessWidget {
  const KonexusBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.badges = const <int, int>{},
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Số hiển thị trên từng mục, khoá là chỉ số tab (ví dụ `{2: 5}` = Tin nhắn).
  final Map<int, int> badges;

  static const List<_NavItem> _items = <_NavItem>[
    _NavItem(
      label: 'Trang chủ',
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
    ),
    _NavItem(
      label: 'Khám phá',
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore,
    ),
    _NavItem(
      label: 'Tin nhắn',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
    ),
    _NavItem(
      label: 'Bạn bè',
      icon: Icons.people_outline,
      activeIcon: Icons.people,
    ),
    _NavItem(
      label: 'Cá nhân',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onSelected,
      destinations: <Widget>[
        for (int index = 0; index < _items.length; index++)
          NavigationDestination(
            tooltip: _items[index].label,
            icon: _badgedIcon(_items[index].icon, badges[index] ?? 0),
            selectedIcon:
                _badgedIcon(_items[index].activeIcon, badges[index] ?? 0),
            label: _items[index].label,
          ),
      ],
    );
  }

  Widget _badgedIcon(IconData icon, int count) {
    if (count <= 0) {
      return Icon(icon);
    }
    return Badge(
      isLabelVisible: true,
      label: Text(count > 99 ? '99+' : '$count'),
      child: Icon(icon),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Nhãn nhỏ hiển thị số đếm (thông báo/tin nhắn chưa đọc).
class CountBadge extends StatelessWidget {
  const CountBadge(
      {super.key, required this.value, this.color = AppColors.danger});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (value <= 0) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
      constraints: const BoxConstraints(minWidth: 16),
      alignment: Alignment.center,
      child: Text(
        value > 99 ? '99+' : '$value',
        style: const TextStyle(
            color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}
