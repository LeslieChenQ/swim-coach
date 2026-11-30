import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AppTheme {
  // Normative tokens matching DESIGN.md (WCAG AA >= 4.5:1 verified)
  static const Color tealPrimary = Color(0xFF006874);
  static const Color orangeWarning = Color(0xFFB84A14);
  static const Color greenSuccess = Color(0xFF1B6D3E);

  static const List<FontFeature> tabularNums = [FontFeature.tabularFigures()];

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? const ColorScheme.dark(
            primary: Color(0xFF4FD8EB),
            onPrimary: Color(0xFF00363D),
            primaryContainer: Color(0xFF004F58),
            onPrimaryContainer: Color(0xFF9EEFFD),
            secondary: Color(0xFFFFB59A),
            onSecondary: Color(0xFF5B1B00),
            secondaryContainer: Color(0xFF7D2C00),
            onSecondaryContainer: Color(0xFFFFDBCE),
            tertiary: Color(0xFFA8C8FF),
            onTertiary: Color(0xFF06305F),
            tertiaryContainer: Color(0xFF244777),
            onTertiaryContainer: Color(0xFFD5E3FF),
            error: Color(0xFFFFB4AB),
            onError: Color(0xFF690005),
            errorContainer: Color(0xFF93000A),
            onErrorContainer: Color(0xFFFFDAD6),
            surface: Color(0xFF0E1415),
            onSurface: Color(0xFFDEE3E5),
            surfaceContainerLowest: Color(0xFF090F10),
            surfaceContainerLow: Color(0xFF161D1E),
            surfaceContainer: Color(0xFF1A2122),
            surfaceContainerHigh: Color(0xFF252B2D),
            surfaceContainerHighest: Color(0xFF303638),
            onSurfaceVariant: Color(0xFFBFC8CA),
            outline: Color(0xFF899294),
            outlineVariant: Color(0xFF3F484A),
          )
        : const ColorScheme.light(
            primary: Color(0xFF006874),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFCCF4FC),
            onPrimaryContainer: Color(0xFF001F24),
            secondary: Color(0xFFB84A14),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFFFDBCE),
            onSecondaryContainer: Color(0xFF380D00),
            tertiary: Color(0xFF3E5F90),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFD5E3FF),
            onTertiaryContainer: Color(0xFF001B3C),
            error: Color(0xFFBA1A1A),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFFFDAD6),
            onErrorContainer: Color(0xFF410002),
            surface: Color(0xFFF6FAFB),
            onSurface: Color(0xFF171D1E),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFEFF4F6),
            surfaceContainer: Color(0xFFE9EFF1),
            surfaceContainerHigh: Color(0xFFE3E9EC),
            surfaceContainerHighest: Color(0xFFDDE3E5),
            onSurfaceVariant: Color(0xFF3F484A),
            outline: Color(0xFF6F797A),
            outlineVariant: Color(0xFFCFD8DC),
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? colorScheme.surfaceContainer : colorScheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.55)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: isDark ? colorScheme.surfaceContainer : colorScheme.surfaceContainerLowest,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          side: BorderSide(color: colorScheme.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? colorScheme.surfaceContainer : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? colorScheme.surfaceContainerHigh : colorScheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  static Color successColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF7BDC9C)
        : greenSuccess;
  }

  static Color parseHex(String? hex, [Color fallback = tealPrimary]) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '');
    if (clean.length == 6) {
      return Color(int.parse('FF$clean', radix: 16));
    }
    return fallback;
  }

  static String classTypeLabel(String? type) {
    switch (type) {
      case 'ONE_ON_ONE':
        return '1对1私教';
      case 'SMALL_GROUP':
        return '精致小班';
      case 'LONG_TERM':
        return '长训梯队';
      default:
        return type ?? '课程';
    }
  }

  static String strokeLabel(String? stroke) {
    switch (stroke) {
      case 'FREESTYLE':
        return '自由泳';
      case 'BREASTSTROKE':
        return '蛙泳';
      case 'BACKSTROKE':
        return '仰泳';
      case 'BUTTERFLY':
        return '蝶泳';
      case 'MEDLEY':
        return '混合泳';
      default:
        return stroke ?? '泳姿';
    }
  }

  static String skillStatusLabel(String? status) {
    switch (status) {
      case 'MASTERED':
        return '已掌握';
      case 'PRACTICING':
        return '练习中';
      default:
        return '待解锁';
    }
  }

  static String attendanceLabel(String? status) {
    switch (status) {
      case 'BOOKED':
        return '待上课';
      case 'LEAVE_PENDING':
        return '请假审核中';
      case 'LEAVE_APPROVED':
        return '已准假免扣';
      case 'CANCELLED_FREE':
        return '已免费取消';
      case 'PRESENT':
        return '正常出勤';
      case 'ABSENT_DEDUCT':
        return '旷课扣课';
      case 'ABSENT_WAIVED':
        return '缺席免扣';
      default:
        return status ?? '-';
    }
  }

  static String deductLabel(String? status) {
    switch (status) {
      case 'PENDING_CONFIRM':
        return '待确认';
      case 'CONFIRMED':
        return '已消课';
      case 'DISPUTED':
        return '异议核实中';
      case 'REVERSED':
        return '已退回课时';
      default:
        return '免扣课';
    }
  }

  static String formatDateTime(dynamic iso) {
    if (iso == null) return '-';
    final dt = DateTime.tryParse(iso.toString())?.toLocal();
    if (dt == null) return iso.toString();
    return DateFormat('MM-dd HH:mm').format(dt);
  }

  static String formatDateShort(dynamic iso) {
    final dt = DateTime.tryParse(iso?.toString() ?? '')?.toLocal();
    if (dt == null) return '-';
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return '${DateFormat('MM月dd日').format(dt)} ${weekdays[dt.weekday - 1]}';
  }

  static String formatClockRange(dynamic startIso, dynamic endIso) {
    final s = DateTime.tryParse(startIso?.toString() ?? '')?.toLocal();
    final e = DateTime.tryParse(endIso?.toString() ?? '')?.toLocal();
    if (s == null) return '--:--';
    final t1 = DateFormat('HH:mm').format(s);
    final t2 = e != null ? DateFormat('HH:mm').format(e) : '';
    return t2.isNotEmpty ? '$t1–$t2' : t1;
  }

  static String formatTimeRange(dynamic startIso, dynamic endIso) {
    final s = DateTime.tryParse(startIso?.toString() ?? '')?.toLocal();
    final e = DateTime.tryParse(endIso?.toString() ?? '')?.toLocal();
    if (s == null) return '-';
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final wk = weekdays[s.weekday - 1];
    final sStr = DateFormat('MM/dd').format(s);
    final t1 = DateFormat('HH:mm').format(s);
    final t2 = e != null ? DateFormat('HH:mm').format(e) : '';
    return '$sStr $wk $t1–$t2';
  }
}
