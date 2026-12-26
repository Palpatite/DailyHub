import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:streak/app/theme/app_tokens.dart';

/// Three-step Streak-styled date picker:
/// selecting a Year jumps directly to the 1-12 Month grid, then to Day calendar.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final minD = DateTime(firstDate.year, firstDate.month, firstDate.day);
  final maxD = DateTime(lastDate.year, lastDate.month, lastDate.day);
  var init = DateTime(initialDate.year, initialDate.month, initialDate.day);
  if (init.isBefore(minD)) init = minD;
  if (init.isAfter(maxD)) init = maxD;

  return showDialog<DateTime>(
    context: context,
    builder: (_) => _AppDatePickerDialog(
      initialDate: init,
      firstDate: minD,
      lastDate: maxD,
    ),
  );
}

enum _PickerMode { day, month, year }

class _AppDatePickerDialog extends StatefulWidget {
  const _AppDatePickerDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_AppDatePickerDialog> createState() => _AppDatePickerDialogState();
}

class _AppDatePickerDialogState extends State<_AppDatePickerDialog> {
  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  late _PickerMode _mode;
  late int _viewYear;
  late int _viewMonth;
  late DateTime _selected;
  ScrollController? _yearScrollCtrl;

  @override
  void initState() {
    super.initState();
    _mode = _PickerMode.day;
    _selected = widget.initialDate;
    _viewYear = _selected.year;
    _viewMonth = _selected.month;
  }

  @override
  void dispose() {
    _yearScrollCtrl?.dispose();
    super.dispose();
  }

  bool _isDaySelectable(DateTime d) =>
      !d.isBefore(widget.firstDate) && !d.isAfter(widget.lastDate);

  bool _isMonthSelectable(int year, int month) {
    final firstOfMonth = DateTime(year, month, 1);
    final lastOfMonth = DateTime(year, month + 1, 0);
    return !lastOfMonth.isBefore(widget.firstDate) &&
        !firstOfMonth.isAfter(widget.lastDate);
  }

  void _stepMonth(int delta) {
    final next = DateTime(_viewYear, _viewMonth + delta, 1);
    if (_isMonthSelectable(next.year, next.month)) {
      setState(() {
        _viewYear = next.year;
        _viewMonth = next.month;
      });
    }
  }

  void _openYearPicker() {
    _yearScrollCtrl?.dispose();
    final idx = (_viewYear - widget.firstDate.year).clamp(0, 200);
    final row = idx ~/ 3;
    _yearScrollCtrl = ScrollController(
      initialScrollOffset: (row * 48.0 - 80.0).clamp(0.0, double.infinity),
    );
    setState(() => _mode = _PickerMode.year);
  }

  void _pickYear(int year) {
    // Clamp month if current month is out of range for the chosen year
    var targetMonth = _viewMonth;
    if (!_isMonthSelectable(year, targetMonth)) {
      for (var m = 1; m <= 12; m++) {
        if (_isMonthSelectable(year, m)) {
          targetMonth = m;
          break;
        }
      }
    }
    setState(() {
      _viewYear = year;
      _viewMonth = targetMonth;
      // Directly jump to Month selection grid after choosing a Year!
      _mode = _PickerMode.month;
    });
  }

  void _pickMonth(int month) {
    setState(() {
      _viewMonth = month;
      _mode = _PickerMode.day;
    });
  }

  void _jumpToday() {
    final now = DateTime.now();
    var today = DateTime(now.year, now.month, now.day);
    if (today.isBefore(widget.firstDate)) today = widget.firstDate;
    if (today.isAfter(widget.lastDate)) today = widget.lastDate;
    setState(() {
      _selected = today;
      _viewYear = today.year;
      _viewMonth = today.month;
      _mode = _PickerMode.day;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: scheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header: clickable Year pill + clickable Month pill + arrows
              Row(
                children: [
                  _HeaderPill(
                    label: '$_viewYear年',
                    active: _mode == _PickerMode.year,
                    onTap: _openYearPicker,
                  ),
                  const SizedBox(width: 8),
                  _HeaderPill(
                    label: '$_viewMonth月',
                    active: _mode == _PickerMode.month,
                    onTap: () => setState(() => _mode = _PickerMode.month),
                  ),
                  const Spacer(),
                  if (_mode == _PickerMode.day) ...[
                    IconButton(
                      icon: const Icon(LucideIcons.chevronLeft, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: _isMonthSelectable(
                        DateTime(_viewYear, _viewMonth - 1, 1).year,
                        DateTime(_viewYear, _viewMonth - 1, 1).month,
                      )
                          ? () => _stepMonth(-1)
                          : null,
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.chevronRight, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: _isMonthSelectable(
                        DateTime(_viewYear, _viewMonth + 1, 1).year,
                        DateTime(_viewYear, _viewMonth + 1, 1).month,
                      )
                          ? () => _stepMonth(1)
                          : null,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              SizedBox(
                height: 304,
                child: switch (_mode) {
                  _PickerMode.year => _buildYearGrid(scheme, muted),
                  _PickerMode.month => _buildMonthGrid(scheme, muted),
                  _PickerMode.day => _buildDayGrid(scheme, muted),
                },
              ),

              const SizedBox(height: 10),
              Row(
                children: [
                  TextButton(
                    onPressed: _jumpToday,
                    child: const Text('今天'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: const Text('确定'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildYearGrid(ColorScheme scheme, Color muted) {
    final total = widget.lastDate.year - widget.firstDate.year + 1;
    return GridView.builder(
      controller: _yearScrollCtrl,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.1,
      ),
      itemCount: total,
      itemBuilder: (_, index) {
        final y = widget.firstDate.year + index;
        final isSelected = y == _viewYear;
        return Material(
          color: isSelected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _pickYear(y),
            child: Center(
              child: Text(
                '$y年',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMonthGrid(ColorScheme scheme, Color muted) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.75,
      ),
      itemCount: 12,
      itemBuilder: (_, index) {
        final m = index + 1;
        final enabled = _isMonthSelectable(_viewYear, m);
        final isCurrent = m == _viewMonth;
        return Material(
          color: isCurrent
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? () => _pickMonth(m) : null,
            child: Center(
              child: Text(
                '$m月',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: !enabled
                      ? muted.withValues(alpha: 0.35)
                      : isCurrent
                          ? scheme.onPrimary
                          : scheme.onSurface,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDayGrid(ColorScheme scheme, Color muted) {
    final firstOfMonth = DateTime(_viewYear, _viewMonth, 1);
    final daysInMonth = DateTime(_viewYear, _viewMonth + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 0
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: [
        Row(
          children: [
            for (final w in _weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            physics: const ClampingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.12,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (_, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final dayNum = index - leadingBlanks + 1;
              final date = DateTime(_viewYear, _viewMonth, dayNum);
              final enabled = _isDaySelectable(date);
              final isSelected = date == _selected;
              final isToday = date == today;

              return Material(
                color: isSelected
                    ? scheme.primary
                    : isToday
                        ? scheme.primary.withValues(alpha: 0.14)
                        : Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: enabled ? () => setState(() => _selected = date) : null,
                  child: Center(
                    child: Text(
                      '$dayNum',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: isSelected || isToday
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: !enabled
                            ? muted.withValues(alpha: 0.32)
                            : isSelected
                                ? scheme.onPrimary
                                : isToday
                                    ? scheme.primary
                                    : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Material(
      color: active
          ? scheme.primary.withValues(alpha: 0.16)
          : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: active ? scheme.primary : scheme.onSurface,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                LucideIcons.chevronDown,
                size: 14,
                color: active ? scheme.primary : context.tokens.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
