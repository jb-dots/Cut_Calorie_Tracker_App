/// Key used to store a day's data, e.g. `2026-1-9`.
///
/// Not zero-padded: existing saved history already uses this format.
String dayKey(DateTime date) => '${date.year}-${date.month}-${date.day}';

/// The date a [dayKey] stands for, or null if it is not one.
DateTime? parseDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final nums = parts.map(int.tryParse).toList();
  if (nums.any((n) => n == null)) return null;
  return DateTime(nums[0]!, nums[1]!, nums[2]!);
}
