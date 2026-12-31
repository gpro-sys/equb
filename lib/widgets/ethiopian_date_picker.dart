/// Dual-calendar date picker: Ethiopian and Gregorian in one dialog.
///
/// This mirrors the picker used in the WaveMart app: the selected date is
/// always a Gregorian [DateTime], while the user can switch the view between
/// the Ethiopian and Gregorian calendars at any time.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/dates.dart';
import '../core/ethiopian_date.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../theme/app_theme.dart';

enum CalendarType { ethiopian, gregorian }

class AppDatePicker {
  AppDatePicker._();

  static Future<DateTime?> show({
    required BuildContext context,
    DateTime? initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
    CalendarType? initialCalendarType,
    String? locale,
    String? helpText,
  }) {
    final DateTime now = DateTime.now();
    final DateTime effectiveInitial = initialDate ?? now;
    final DateTime effectiveFirst = firstDate ?? DateTime(now.year - 10);
    final DateTime effectiveLast = lastDate ?? DateTime(now.year + 10, 12, 31);
    final String effectiveLocale =
        locale ?? Localizations.localeOf(context).languageCode;

    return showDialog<DateTime>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) => _AppDatePickerDialog(
        initialDate: effectiveInitial,
        firstDate: effectiveFirst,
        lastDate: effectiveLast,
        initialCalendarType:
            initialCalendarType ??
            (usesEthiopianCalendar
                ? CalendarType.ethiopian
                : CalendarType.gregorian),
        locale: effectiveLocale,
        helpText: helpText,
      ),
    );
  }
}

/// Convenience wrapper that defaults to the calendar chosen in Settings.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
}) {
  return AppDatePicker.show(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    initialCalendarType: usesEthiopianCalendar
        ? CalendarType.ethiopian
        : CalendarType.gregorian,
    helpText: helpText,
  );
}

class _AppDatePickerDialog extends StatefulWidget {
  const _AppDatePickerDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.initialCalendarType,
    required this.locale,
    this.helpText,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final CalendarType initialCalendarType;
  final String locale;
  final String? helpText;

  @override
  State<_AppDatePickerDialog> createState() => _AppDatePickerDialogState();
}

class _AppDatePickerDialogState extends State<_AppDatePickerDialog> {
  late CalendarType _calendarType;
  late DateTime _selectedDate;
  late int _ethMonth;
  late int _ethYear;
  late int _gregMonth;
  late int _gregYear;
  bool _isSelectingYear = false;

  @override
  void initState() {
    super.initState();
    _calendarType = widget.initialCalendarType;
    _selectedDate = _clamp(widget.initialDate);
    final EthiopianDate eth = EthiopianDate.fromGregorian(_selectedDate);
    _ethMonth = eth.month;
    _ethYear = eth.year;
    _gregMonth = _selectedDate.month;
    _gregYear = _selectedDate.year;
  }

  DateTime _clamp(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DateTime first = DateTime(
      widget.firstDate.year,
      widget.firstDate.month,
      widget.firstDate.day,
    );
    final DateTime last = DateTime(
      widget.lastDate.year,
      widget.lastDate.month,
      widget.lastDate.day,
    );
    if (day.isBefore(first)) return first;
    if (day.isAfter(last)) return last;
    return day;
  }

  void _syncViewsFromDate(DateTime date) {
    final EthiopianDate eth = EthiopianDate.fromGregorian(date);
    setState(() {
      _selectedDate = date;
      _ethMonth = eth.month;
      _ethYear = eth.year;
      _gregMonth = date.month;
      _gregYear = date.year;
    });
  }

  bool _isDateDisabled(DateTime date) {
    final DateTime first = DateTime(
      widget.firstDate.year,
      widget.firstDate.month,
      widget.firstDate.day,
    );
    final DateTime last = DateTime(
      widget.lastDate.year,
      widget.lastDate.month,
      widget.lastDate.day,
    );
    return date.isBefore(first) || date.isAfter(last);
  }

  void _previousMonth() {
    setState(() {
      if (_calendarType == CalendarType.ethiopian) {
        if (_ethMonth == 1) {
          _ethMonth = 13;
          _ethYear--;
        } else {
          _ethMonth--;
        }
      } else if (_gregMonth == 1) {
        _gregMonth = 12;
        _gregYear--;
      } else {
        _gregMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      if (_calendarType == CalendarType.ethiopian) {
        if (_ethMonth == 13) {
          _ethMonth = 1;
          _ethYear++;
        } else {
          _ethMonth++;
        }
      } else if (_gregMonth == 12) {
        _gregMonth = 1;
        _gregYear++;
      } else {
        _gregMonth++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color primary = isDark ? AppTheme.mint : AppTheme.forest;
    final Color dialogBg = isDark ? AppTheme.nightSurface : AppTheme.paper;
    final Color headerBg = isDark ? AppTheme.nightRaised : AppTheme.forestDeep;
    final EthiopianDate selectedEth = EthiopianDate.fromGregorian(
      _selectedDate,
    );

    return Dialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: BoxDecoration(
                color: headerBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          context
                              .tr(widget.helpText ?? 'Select date')
                              .toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 10.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildCalendarToggle(isDark),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _calendarType == CalendarType.ethiopian
                        ? selectedEth.format(widget.locale)
                        : DateFormat('EEE, MMM d, yyyy').format(_selectedDate),
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: AppTheme.displayFont,
                      fontFamilyFallback: AppTheme.displayFallback,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _calendarType == CalendarType.ethiopian
                        ? DateFormat('EEE, MMM d, yyyy').format(_selectedDate)
                        : selectedEth.format(widget.locale),
                    style: TextStyle(
                      color: const Color(0xFFEBCB84).withValues(alpha: 0.95),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: <Widget>[
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        setState(() => _isSelectingYear = !_isSelectingYear),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            _calendarType == CalendarType.ethiopian
                                ? '${EthiopianDateHelper.monthName(_ethMonth, widget.locale)} $_ethYear'
                                : DateFormat(
                                    'MMMM yyyy',
                                  ).format(DateTime(_gregYear, _gregMonth)),
                            style: TextStyle(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _isSelectingYear
                                ? Icons.arrow_drop_up_rounded
                                : Icons.arrow_drop_down_rounded,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (!_isSelectingYear) ...<Widget>[
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      color: colors.onSurface,
                      tooltip: context.tr('Previous month'),
                      onPressed: _previousMonth,
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      color: colors.onSurface,
                      tooltip: context.tr('Next month'),
                      onPressed: _nextMonth,
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AnimatedCrossFade(
                firstChild: _buildCalendarGrid(primary, isDark),
                secondChild: _buildYearMonthSelector(primary, isDark),
                crossFadeState: _isSelectingYear
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 220),
              ),
            ),
            const Divider(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const LocalizedText('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: isDark ? AppTheme.ink : Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(_selectedDate),
                    child: const LocalizedText('OK'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarToggle(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildToggleOption(
            label: 'Geez',
            type: CalendarType.ethiopian,
            isDark: isDark,
          ),
          _buildToggleOption(
            label: 'Gregorian',
            type: CalendarType.gregorian,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildToggleOption({
    required String label,
    required CalendarType type,
    required bool isDark,
  }) {
    final bool selected = _calendarType == type;
    return GestureDetector(
      onTap: () {
        if (selected) return;
        setState(() {
          _calendarType = type;
          _isSelectingYear = false;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppTheme.mint : AppTheme.goldSoft)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          context.tr(label),
          style: TextStyle(
            color: selected
                ? (isDark ? AppTheme.ink : AppTheme.forestDeep)
                : Colors.white.withValues(alpha: 0.8),
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarGrid(Color primary, bool isDark) {
    final List<String> weekdays = EthiopianDateHelper.weekdayShortNames(
      widget.locale,
    );
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: <Widget>[
              for (final String day in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (_calendarType == CalendarType.ethiopian)
          _buildEthiopianMonthGrid(primary, isDark)
        else
          _buildGregorianMonthGrid(primary, isDark),
      ],
    );
  }

  Widget _buildEthiopianMonthGrid(Color primary, bool isDark) {
    final EthiopianDate firstDay = EthiopianDate(_ethYear, _ethMonth, 1);
    final DateTime firstGreg = firstDay.toGregorian();
    final int leadingSpaces = (firstGreg.weekday - 1) % 7;
    final int maxDays = firstDay.maxDaysInMonth;
    final EthiopianDate today = EthiopianDate.now();
    final EthiopianDate selected = EthiopianDate.fromGregorian(_selectedDate);
    final int rowCount = ((leadingSpaces + maxDays) / 7).ceil();

    return SizedBox(
      height: rowCount * 42.0,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rowCount * 7,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisExtent: 40,
        ),
        itemBuilder: (BuildContext context, int index) {
          final int dayNumber = index - leadingSpaces + 1;
          if (dayNumber < 1 || dayNumber > maxDays) {
            return const SizedBox.shrink();
          }
          final EthiopianDate cell = EthiopianDate(
            _ethYear,
            _ethMonth,
            dayNumber,
          );
          final DateTime cellGreg = cell.toGregorian();
          return _buildDayCell(
            dayText: '$dayNumber',
            isSelected: cell == selected,
            isToday: cell == today,
            isDisabled: _isDateDisabled(cellGreg),
            primaryColor: primary,
            isDark: isDark,
            onTap: () => _syncViewsFromDate(cellGreg),
          );
        },
      ),
    );
  }

  Widget _buildGregorianMonthGrid(Color primary, bool isDark) {
    final DateTime firstDay = DateTime(_gregYear, _gregMonth, 1);
    final int leadingSpaces = (firstDay.weekday - 1) % 7;
    final int maxDays = DateTime(_gregYear, _gregMonth + 1, 0).day;
    final DateTime now = DateTime.now();
    final int rowCount = ((leadingSpaces + maxDays) / 7).ceil();

    return SizedBox(
      height: rowCount * 42.0,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rowCount * 7,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisExtent: 40,
        ),
        itemBuilder: (BuildContext context, int index) {
          final int dayNumber = index - leadingSpaces + 1;
          if (dayNumber < 1 || dayNumber > maxDays) {
            return const SizedBox.shrink();
          }
          final DateTime cell = DateTime(_gregYear, _gregMonth, dayNumber);
          return _buildDayCell(
            dayText: '$dayNumber',
            isSelected:
                cell.year == _selectedDate.year &&
                cell.month == _selectedDate.month &&
                cell.day == _selectedDate.day,
            isToday:
                cell.year == now.year &&
                cell.month == now.month &&
                cell.day == now.day,
            isDisabled: _isDateDisabled(cell),
            primaryColor: primary,
            isDark: isDark,
            onTap: () => _syncViewsFromDate(cell),
          );
        },
      ),
    );
  }

  Widget _buildDayCell({
    required String dayText,
    required bool isSelected,
    required bool isToday,
    required bool isDisabled,
    required Color primaryColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    Color? background;
    Color textColor;
    Border? border;
    if (isSelected) {
      background = primaryColor;
      textColor = isDark ? AppTheme.ink : Colors.white;
    } else if (isToday) {
      border = Border.all(
        color: isDark ? AppTheme.mint : AppTheme.gold,
        width: 1.4,
      );
      textColor = isDark ? AppTheme.mint : AppTheme.forestDeep;
    } else if (isDisabled) {
      textColor = colors.outlineVariant;
    } else {
      textColor = colors.onSurface;
    }

    return Semantics(
      button: !isDisabled,
      selected: isSelected,
      enabled: !isDisabled,
      label: context.tr('Day $dayText'),
      child: Center(
        child: SizedBox(
          width: 38,
          height: 38,
          child: Material(
            color: background ?? Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: isDisabled ? null : onTap,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: border,
                ),
                alignment: Alignment.center,
                child: Text(
                  dayText,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: isSelected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildYearMonthSelector(Color primary, bool isDark) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool ethiopian = _calendarType == CalendarType.ethiopian;
    final EthiopianDate ethFirst = EthiopianDate.fromGregorian(
      widget.firstDate,
    );
    final EthiopianDate ethLast = EthiopianDate.fromGregorian(widget.lastDate);
    final List<int> years = <int>[
      for (
        int y = ethiopian ? ethFirst.year : widget.firstDate.year;
        y <= (ethiopian ? ethLast.year : widget.lastDate.year);
        y++
      )
        y,
    ];
    final int months = ethiopian ? 13 : 12;
    final int currentMonth = ethiopian ? _ethMonth : _gregMonth;
    final int currentYear = ethiopian ? _ethYear : _gregYear;

    return SizedBox(
      height: 240,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 110,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisExtent: 32,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemCount: months,
              itemBuilder: (BuildContext context, int index) {
                final int month = index + 1;
                final bool isCurrent = month == currentMonth;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      if (ethiopian) {
                        _ethMonth = month;
                      } else {
                        _gregMonth = month;
                      }
                      _isSelectingYear = false;
                    });
                  },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isCurrent ? primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ethiopian
                          ? EthiopianDateHelper.monthName(month, widget.locale)
                          : DateFormat('MMM').format(DateTime(2024, month)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent
                            ? (isDark ? AppTheme.ink : Colors.white)
                            : colors.onSurface,
                        fontWeight: isCurrent
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 11,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 12),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: years.length,
              itemBuilder: (BuildContext context, int index) {
                final int year = years[index];
                final bool isCurrent = year == currentYear;
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ActionChip(
                      label: Text(
                        ethiopian ? '$year ዓ/ም' : '$year',
                        style: TextStyle(
                          color: isCurrent
                              ? (isDark ? AppTheme.ink : Colors.white)
                              : colors.onSurface,
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      backgroundColor: isCurrent ? primary : Colors.transparent,
                      side: BorderSide(color: colors.outlineVariant),
                      onPressed: () {
                        setState(() {
                          if (ethiopian) {
                            _ethYear = year;
                          } else {
                            _gregYear = year;
                          }
                          _isSelectingYear = false;
                        });
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
