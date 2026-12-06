// lib/screens/home_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/calorie_provider.dart';
import '../widgets/calorie_ring.dart';
import '../widgets/food_log_item.dart';
import 'add_food_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final bool showAddFab;

  const HomeScreen({
    super.key,
    this.showAddFab = true,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final Set<int> _deletingIds = <int>{};
  bool _isResetting = false;
  bool _showSkeleton = true;
  Timer? _skeletonTimer;
  Timer? _midnightTimer;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = _normalizeDate(DateTime.now());
    _skeletonTimer = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      setState(() => _showSkeleton = false);
    });
    _scheduleMidnightRefresh();
  }

  @override
  void dispose() {
    _skeletonTimer?.cancel();
    _midnightTimer?.cancel();
    super.dispose();
  }

  DateTime _normalizeDate(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  bool _isViewingToday() {
    return _normalizeDate(_selectedDate) == _normalizeDate(DateTime.now());
  }

  String _dayKey(DateTime value) {
    final d = _normalizeDate(value);
    return '${d.year}-${d.month}-${d.day}';
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay = nextMidnight.difference(now) + const Duration(seconds: 1);

    _midnightTimer = Timer(delay, () {
      if (!mounted) return;

      if (_isViewingToday()) {
        setState(() {
          _selectedDate = _normalizeDate(DateTime.now());
        });
      }

      ref.invalidate(foodLogProvider);
      ref.invalidate(waterIntakeProvider);
      _scheduleMidnightRefresh();
    });
  }

  Future<void> _pickHistoryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedDate = _normalizeDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    final todayLog = ref.watch(foodLogProvider);
    final todayWaterMl = ref.watch(waterIntakeProvider);
    final dailyTarget = ref.watch(dailyTargetProvider);
    final waterGoalMl = ref.watch(waterGoalMlProvider);
    final storage = ref.read(storageServiceProvider);

    final isViewingToday = _isViewingToday();
    final selectedDayKey = _dayKey(_selectedDate);
    final displayedLog = isViewingToday
      ? todayLog
      : storage.loadFoodForDate(selectedDayKey);
    final displayedWaterMl = isViewingToday
      ? todayWaterMl
      : storage.loadWaterMlForDate(selectedDayKey);

    final total = displayedLog.fold<double>(0, (acc, e) => acc + e.calories);
    final totalCarbs = displayedLog.fold<double>(0, (acc, e) => acc + e.carbs);
    final totalFats = displayedLog.fold<double>(0, (acc, e) => acc + e.fats);
    final totalProtein = displayedLog.fold<double>(0, (acc, e) => acc + e.protein);
    final remaining = dailyTarget - total;
    final progress = (total / dailyTarget).clamp(0.0, 1.0);
    final isOver = total > dailyTarget;

    final waterProgress = (displayedWaterMl / waterGoalMl).clamp(0.0, 1.0);
    final waterRemaining = (waterGoalMl - displayedWaterMl).clamp(0, 1000000);

    final selectedDayLabel = DateFormat('EEE, MMM d').format(_selectedDate);
    const accent = Color(0xFFC8F135);
    const overColor = Color(0xFFFF4D4D);
    const surface = Color(0xFF171717);
    const border = Color(0xFF2A2A2A);
    const muted = Color(0xFF777777);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──────────────────────────────────────────────────
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 430;

                  final brand = Row(
                    children: [
                      SizedBox(
                        width: 78,
                        height: 78,
                        child: ClipRect(
                          child: Transform.scale(
                            scale: 1.42,
                            child: Image.asset(
                              'assets/logo/Gemini_Generated_Image_nd1wcund1wcund1w.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CUT',
                              style: TextStyle(
                                fontFamily: 'BebasNeue',
                                fontSize: 52,
                                color: accent,
                                letterSpacing: 2,
                                height: 1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'CALORIE TRACKER',
                              style: TextStyle(
                                fontSize: 13,
                                color: muted,
                                letterSpacing: 1.6,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

                  final dateChip = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      selectedDayLabel,
                      style: const TextStyle(fontSize: 12, color: muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );

                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        brand,
                        const SizedBox(height: 8),
                        Align(alignment: Alignment.centerRight, child: dateChip),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: brand),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: dateChip,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isViewingToday
                            ? 'Tracking today'
                            : 'Viewing history for ${DateFormat('MMM d, y').format(_selectedDate)}',
                        style: const TextStyle(color: muted, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _pickHistoryDate,
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        side: const BorderSide(color: border),
                        minimumSize: const Size(0, 34),
                      ),
                      icon: const Icon(Icons.calendar_month, size: 16),
                      label: const Text('CALENDAR'),
                    ),
                    if (!isViewingToday) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedDate = _normalizeDate(DateTime.now()));
                        },
                        child: const Text('TODAY'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Ring Card ────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 420;
                    final ringSize = isNarrow ? 132.0 : 160.0;

                    final stats = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StatRow(
                            label: 'Target',
                            value:
                            '${dailyTarget.round().toLocaleString()} kcal'),
                        const SizedBox(height: 8),
                        _StatRow(
                            label: 'Consumed',
                            value: '${total.round().toLocaleString()} kcal'),
                        const SizedBox(height: 8),
                        _StatRow(
                          label: 'Carbs',
                          value: '${totalCarbs.toStringAsFixed(1)} g'),
                        const SizedBox(height: 8),
                        _StatRow(
                          label: 'Fats',
                          value: '${totalFats.toStringAsFixed(1)} g'),
                        const SizedBox(height: 8),
                        _StatRow(
                          label: 'Protein',
                          value: '${totalProtein.toStringAsFixed(1)} g'),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(color: border, height: 1),
                        ),
                        _StatRow(
                          label: remaining < 0 ? 'Over by' : 'Remaining',
                          value:
                              '${remaining.abs().round().toLocaleString()} kcal',
                          valueColor: remaining < 0 ? overColor : null,
                        ),
                      ],
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 400),
                            child: CalorieRing(
                              key: ValueKey(progress),
                              progress: progress,
                              consumed: total,
                              isOver: isOver,
                              size: ringSize,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(width: double.infinity, child: stats),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          child: CalorieRing(
                            key: ValueKey(progress),
                            progress: progress,
                            consumed: total,
                            isOver: isOver,
                            size: ringSize,
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(child: stats),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // ── Water Card ───────────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'WATER INTAKE',
                      style: TextStyle(fontSize: 11, color: muted, letterSpacing: 1),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$displayedWaterMl ml',
                            style: const TextStyle(
                              fontFamily: 'BebasNeue',
                              fontSize: 34,
                              color: accent,
                              height: 1,
                            ),
                          ),
                        ),
                        Text(
                          'Goal: $waterGoalMl ml',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: waterProgress,
                        minHeight: 10,
                        backgroundColor: const Color(0xFF2A2A2A),
                        color: const Color(0xFF69D2FF),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      waterRemaining == 0
                          ? 'Goal reached. Great hydration today.'
                          : '$waterRemaining ml remaining',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isViewingToday
                                ? () => ref.read(waterIntakeProvider.notifier).remove(250)
                                : null,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF69D2FF),
                              side: const BorderSide(color: Color(0xFF254E60)),
                            ),
                            child: const Text('-250 ml'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isViewingToday
                                ? () => ref.read(waterIntakeProvider.notifier).add(250)
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF69D2FF),
                              foregroundColor: const Color(0xFF0E0E0E),
                            ),
                            child: const Text('+250 ml'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Log ──────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Text(
                  isViewingToday
                      ? "TODAY'S LOG"
                      : "LOG • ${DateFormat('MMM d, y').format(_selectedDate)}",
                  style: const TextStyle(
                    fontSize: 11,
                    color: muted,
                    letterSpacing: 1,
                  ),
                ),
              ),

              if (displayedLog.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border, style: BorderStyle.solid),
                  ),
                  child: Center(
                    child: Text(
                      isViewingToday
                          ? 'No food logged yet. Start tracking! 🥗'
                          : 'No food log for this date.',
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ),
                )
              else
                if (isViewingToday && _showSkeleton)
                  ...List.generate(
                    4,
                    (_) => const _LogSkeletonItem(),
                  )
                else
                  ...displayedLog.reversed.map(
                    (entry) => FoodLogItem(
                      entry: entry,
                      canDelete: isViewingToday,
                      isDeleting: isViewingToday && _deletingIds.contains(entry.id),
                      onDelete: isViewingToday ? () => _deleteEntry(entry.id) : () {},
                    ),
                  ),

              const SizedBox(height: 12),

              // ── Reset Button ─────────────────────────────────────────────
              if (isViewingToday && (displayedLog.isNotEmpty || displayedWaterMl > 0))
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isResetting ? null : () => _confirmReset(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF685E),
                      foregroundColor: const Color(0xFF0E0E0E),
                      disabledBackgroundColor: const Color(0xFF55302D),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: _isResetting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF0E0E0E),
                            ),
                          )
                        : const Text('RESET TODAY'),
                  ),
                ),
            ],
          ),
        ),
      ),

      // ── FAB ─────────────────────────────────────────────────────────────
      floatingActionButton: widget.showAddFab
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddFoodScreen()),
              ),
              backgroundColor: accent,
              foregroundColor: const Color(0xFF0E0E0E),
              label: const Text(
                '+ ADD FOOD',
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 16,
                  letterSpacing: 1.5,
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _deleteEntry(int id) async {
    if (_deletingIds.contains(id)) return;
    setState(() => _deletingIds.add(id));
    try {
      await ref.read(foodLogProvider.notifier).remove(id);
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(id));
      }
    }
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('Reset today?',
            style: TextStyle(color: Color(0xFFF0F0F0))),
        content: const Text('This will clear all food entries and water intake for today.',
            style: TextStyle(color: Color(0xFF777777))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF777777))),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isResetting = true);
              try {
                await ref.read(foodLogProvider.notifier).reset();
                await ref.read(waterIntakeProvider.notifier).reset();
              } finally {
                if (mounted) {
                  setState(() => _isResetting = false);
                }
              }
            },
            child: const Text('Reset',
                style: TextStyle(color: Color(0xFFFF4D4D))),
          ),
        ],
      ),
    );
  }
}

// ── Helpers ────────────────────────────────────────────────────────────────

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF777777), fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor ?? const Color(0xFFF0F0F0),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _LogSkeletonItem extends StatelessWidget {
  const _LogSkeletonItem();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2A2A)),
      ),
      child: const Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonBox(width: 120, height: 14),
                SizedBox(height: 8),
                _SkeletonBox(width: 88, height: 10),
              ],
            ),
          ),
          _SkeletonBox(width: 40, height: 24),
        ],
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double width;
  final double height;

  const _SkeletonBox({
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.35, end: 0.6),
      duration: const Duration(milliseconds: 850),
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 850),
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Color.lerp(const Color(0xFF2A2A2A), const Color(0xFF3A3A3A), value),
            borderRadius: BorderRadius.circular(8),
          ),
        );
      },
    );
  }
}

extension on int {
  String toLocaleString() {
    return toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }
}
