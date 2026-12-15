import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'dropdown_box.dart';

/// Year, month and day dropdowns. Only offers dates that exist and are not in
/// the future.
class BirthdayField extends StatefulWidget {
  final DateTime? value;

  /// Called once all three are chosen, and on every change after that.
  final ValueChanged<DateTime> onChanged;

  const BirthdayField({super.key, required this.value, required this.onChanged});

  @override
  State<BirthdayField> createState() => _BirthdayFieldState();
}

class _BirthdayFieldState extends State<BirthdayField> {
  static const _firstYear = 1920;

  late int? _year = widget.value?.year;
  late int? _month = widget.value?.month;
  late int? _day = widget.value?.day;

  int get _lastMonth {
    final now = DateTime.now();
    return _year == now.year ? now.month : 12;
  }

  int get _lastDay {
    final now = DateTime.now();
    final month = _month;
    if (month == null) return 31;
    if (_year == now.year && month == now.month) return now.day;
    // Day 0 is the last day of the month before. Without a year, allow Feb 29.
    return DateTime(_year ?? 2000, month + 1, 0).day;
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      // For example, Feb 29 becomes Feb 28 when the year changes.
      if (_month case final month? when month > _lastMonth) _month = _lastMonth;
      if (_day case final day? when day > _lastDay) _day = _lastDay;
    });
    if ((_year, _month, _day) case (final year?, final month?, final day?)) {
      widget.onChanged(DateTime(year, month, day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: DropdownBox<int>(
            hint: 'Year',
            value: _year,
            options: {
              for (var y = DateTime.now().year; y >= _firstYear; y--) y: '$y',
            },
            onChanged: (value) => _change(() => _year = value),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownBox<int>(
            hint: 'Month',
            value: _month,
            options: {
              for (var m = 1; m <= _lastMonth; m++)
                m: DateFormat.MMM().format(DateTime(2000, m)),
            },
            onChanged: (value) => _change(() => _month = value),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownBox<int>(
            hint: 'Day',
            value: _day,
            options: {for (var d = 1; d <= _lastDay; d++) d: '$d'},
            onChanged: (value) => _change(() => _day = value),
          ),
        ),
      ],
    );
  }
}
