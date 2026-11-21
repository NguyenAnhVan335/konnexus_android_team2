import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Thanh phân trang gọn: tổng số + "Trang x/y" + nút trước/sau.
class PagingBar extends StatelessWidget {
  const PagingBar({
    super.key,
    required this.page,
    required this.totalPages,
    this.onPrevious,
    this.onNext,
    this.totalLabel,
  });

  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String? totalLabel;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final int safeTotal = totalPages < 1 ? 1 : totalPages;
    return Row(
      children: <Widget>[
        if (totalLabel != null)
          Expanded(
            child: Text(
              totalLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          )
        else
          const Spacer(),
        IconButton(
          tooltip: 'Trang trước',
          onPressed: page > 0 ? onPrevious : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          'Trang ${page + 1}/$safeTotal',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
        IconButton(
          tooltip: 'Trang sau',
          onPressed: page + 1 < safeTotal ? onNext : null,
          icon: const Icon(Icons.chevron_right),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}
