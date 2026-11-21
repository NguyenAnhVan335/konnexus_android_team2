/// Định dạng ngày giờ và văn bản hiển thị.
library;

String formatRelativeTime(DateTime? time) {
  if (time == null) {
    return '';
  }
  final Duration diff = DateTime.now().difference(time);
  if (diff.isNegative || diff.inSeconds < 60) {
    return 'Vừa xong';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes} phút trước';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours} giờ trước';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays} ngày trước';
  }
  return '${_two(time.day)}/${_two(time.month)}/${time.year}';
}

/// Trạng thái hoạt động hiển thị ở đầu màn hình chat 1-1.
String formatOnlineStatus({required bool isOnline, DateTime? lastSeen}) {
  if (isOnline) {
    return 'Đang hoạt động';
  }
  if (lastSeen == null) {
    return 'Ngoại tuyến';
  }
  final Duration diff = DateTime.now().difference(lastSeen);
  if (diff.inSeconds < 60) {
    return 'Vừa mới hoạt động';
  }
  return 'Hoạt động ${formatRelativeTime(lastSeen)}';
}

/// Nội dung tin nhắn rút gọn cho thông báo trong app và dòng xem trước.
String formatMessagePreview(String? content, {int maxLength = 60}) {
  final String text = (content ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.length <= maxLength) {
    return text;
  }
  return '${text.substring(0, maxLength)}…';
}

String formatDateTime(DateTime? time) {
  if (time == null) {
    return '—';
  }
  return '${_two(time.hour)}:${_two(time.minute)} ${_two(time.day)}/${_two(time.month)}/${time.year}';
}

String formatDate(DateTime? time) {
  if (time == null) {
    return '—';
  }
  return '${_two(time.day)}/${_two(time.month)}/${time.year}';
}

String formatShortDay(DateTime? time) {
  if (time == null) {
    return '';
  }
  return '${_two(time.day)}/${_two(time.month)}';
}

/// Hai thời điểm có cùng một ngày theo giờ địa phương hay không.
bool isSameLocalDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

const List<String> _vietnameseWeekdays = <String>[
  'thứ Hai',
  'thứ Ba',
  'thứ Tư',
  'thứ Năm',
  'thứ Sáu',
  'thứ Bảy',
  'Chủ nhật',
];

/// Nhãn phân cách ngày trong cuộc trò chuyện.
///
/// - Cùng ngày với [now] (mặc định hôm nay): "Hôm nay"
/// - Ngày trước đó: "Hôm qua"
/// - Cùng năm: "thứ Tư, 19/11"
/// - Khác năm: "19/11/2025"
///
/// Hàm thuần (không đọc đồng hồ hệ thống khi đã truyền [now]) để dễ kiểm thử.
String formatDayLabel(DateTime time, {DateTime? now}) {
  final DateTime today = now ?? DateTime.now();
  if (isSameLocalDay(time, today)) {
    return 'Hôm nay';
  }
  final DateTime yesterday =
      DateTime(today.year, today.month, today.day).subtract(
    const Duration(days: 1),
  );
  if (isSameLocalDay(time, yesterday)) {
    return 'Hôm qua';
  }
  if (time.year == today.year) {
    final int weekdayIndex = time.weekday - 1;
    final String weekday = weekdayIndex >= 0 && weekdayIndex < 7
        ? _vietnameseWeekdays[weekdayIndex]
        : '';
    final String day = '${_two(time.day)}/${_two(time.month)}';
    return weekday.isEmpty ? day : '$weekday, $day';
  }
  return '${_two(time.day)}/${_two(time.month)}/${time.year}';
}

/// Rút gọn số lượng kiểu 1,2K / 1,3M để hiển thị trên thẻ bài viết.
String formatCount(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1).replaceAll('.', ',')}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1).replaceAll('.', ',')}K';
  }
  return value.toString();
}

String initialsOf(String? name) {
  final String value = (name ?? '').trim();
  if (value.isEmpty) {
    return 'K';
  }
  final List<String> words = value.split(RegExp(r'\s+'));
  if (words.length == 1) {
    return words.first.substring(0, 1).toUpperCase();
  }
  return (words.first.substring(0, 1) + words.last.substring(0, 1))
      .toUpperCase();
}

String truncateText(String? value, {int maxLength = 320}) {
  final String text = value ?? '';
  if (text.length <= maxLength) {
    return text;
  }
  return '${text.substring(0, maxLength)}…';
}

String _two(int value) => value.toString().padLeft(2, '0');
