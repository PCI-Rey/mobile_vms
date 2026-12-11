import 'package:intl/intl.dart';

String formatDate(DateTime date) {
  // Output: Mon, 26 June 2025
  return "${weekdayMap[date.weekday]}, ${date.day} ${monthMap[date.month]} ${date.year}";
}

/// Parses a backend datetime string as UTC (appending `'Z'` when no offset is
/// present) and converts it to local time, or returns `null` if empty/invalid.
DateTime? parseApiUtcToLocal(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'null') return null;
  var normalized = trimmed;
  if (!normalized.endsWith('Z') &&
      !RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized)) {
    final dotIndex = normalized.indexOf('.');
    if (dotIndex != -1) {
      normalized = normalized.substring(0, dotIndex);
    }
    normalized = '${normalized.replaceFirst(' ', 'T')}Z';
  }
  return DateTime.tryParse(normalized)?.toLocal();
}

/// Returns `true` when [end] is null, uses a sentinel/placeholder year
/// (e.g. backend `9999-01-01` or fallback `1970-01-01`), or precedes [start].
bool isInvalidPeriodEnd(DateTime? end, {DateTime? start}) {
  if (end == null) return true;
  if (end.year >= 9999 || end.year < 2000) return true;
  if (start != null && end.isBefore(start)) return true;
  return false;
}

/// Formats a period-end [DateTime], returning [fallback] (`'-'`) when [end] is a
/// sentinel/placeholder date (such as `9999-01-01`) or precedes [start].
String formatPeriodEnd(
  DateTime? end, {
  String pattern = 'dd MMMM yyyy, HH:mm',
  DateTime? start,
  String? locale,
  String fallback = '-',
}) {
  if (isInvalidPeriodEnd(end, start: start)) return fallback;
  if (locale != null) {
    try {
      return DateFormat(pattern, locale).format(end!);
    } catch (_) {
      return DateFormat(pattern).format(end!);
    }
  }
  return DateFormat(pattern).format(end!);
}

/// Parses a backend period-end string as UTC->local and formats it, returning
/// [fallback] (`'-'`) when missing, sentinel (`9999` / `< 2000`), or before [startStr].
String formatPeriodEndString(
  String? dateStr, {
  String pattern = 'dd MMMM yyyy, HH:mm',
  String? startStr,
  String fallback = '-',
}) {
  final end = parseApiUtcToLocal(dateStr);
  if (end == null) {
    final trimmed = dateStr?.trim() ?? '';
    return (trimmed.isEmpty || trimmed.toLowerCase() == 'null')
        ? fallback
        : trimmed;
  }
  final start = parseApiUtcToLocal(startStr);
  return formatPeriodEnd(end, pattern: pattern, start: start, fallback: fallback);
}

String formatTime(DateTime time) {
  return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
}

const weekdayMap = {
  1: 'Mon',
  2: 'Tue',
  3: 'Wed',
  4: 'Thu',
  5: 'Fri',
  6: 'Sat',
  7: 'Sun',
};

const monthMap = {
  1: 'January',
  2: 'February',
  3: 'March',
  4: 'April',
  5: 'May',
  6: 'June',
  7: 'July',
  8: 'August',
  9: 'September',
  10: 'October',
  11: 'November',
  12: 'December',
};

DateTime combineDateTime(DateTime date, String time) {
  final parts = time.split(':');
  return DateTime(
    date.year,
    date.month,
    date.day,
    int.parse(parts[0]),
    int.parse(parts[1]),
  );
}

