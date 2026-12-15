/// Key used to store a day's data, e.g. `2026-1-9`.
///
/// Not zero-padded: existing saved history already uses this format.
String dayKey(DateTime date) => '${date.year}-${date.month}-${date.day}';
