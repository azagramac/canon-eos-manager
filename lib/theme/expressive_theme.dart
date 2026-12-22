import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

enum AppThemeMode { dark, light, amoled }

enum AppAccentPalette { violet, blue, green, gray }

/// Theme controller persisted to `~/.config/eos450d_manager/theme.json`.
class ThemeController extends ChangeNotifier {
  AppThemeMode mode = AppThemeMode.dark;
  AppAccentPalette accent = AppAccentPalette.violet;

  static String get _filePath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return p.join(home, '.config', 'eos450d_manager', 'theme.json');
  }

  Future<void> load() async {
    try {
      final f = File(_filePath);
      if (!f.existsSync()) return;
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final m = data['mode']?.toString();
      final a = data['accent']?.toString();
      if (m != null) {
        mode = AppThemeMode.values.firstWhere((e) => e.name == m, orElse: () => AppThemeMode.dark);
      }
      if (a != null) {
        accent = AppAccentPalette.values.firstWhere((e) => e.name == a, orElse: () => AppAccentPalette.violet);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setMode(AppThemeMode newMode) async {
    mode = newMode;
    notifyListeners();
    await _save();
  }

  Future<void> setAccent(AppAccentPalette newAccent) async {
    accent = newAccent;
    notifyListeners();
    await _save();
  }

  void cycleMode() {
    final next = switch (mode) {
      AppThemeMode.dark => AppThemeMode.light,
      AppThemeMode.light => AppThemeMode.amoled,
      AppThemeMode.amoled => AppThemeMode.dark,
    };
    setMode(next);
  }

  Future<void> _save() async {
    try {
      final f = File(_filePath);
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode({'mode': mode.name, 'accent': accent.name}));
    } catch (_) {}
  }
}

/// Dynamic Material 3 Expressive palette updated when theme mode or accent changes.
class ExpressivePalette {
  static Color background = const Color(0xFF141218);
  static Color panel = const Color(0xFF1D1B20);
  static Color card = const Color(0xFF211F26);
  static Color button = const Color(0xFF2B2930);
  static Color featured = const Color(0xFF332D41);

  static Color primary = const Color(0xFFD0BCFF);
  static Color onPrimary = const Color(0xFF381E72);
  static Color primaryContainer = const Color(0xFF4F378B);
  static Color onPrimaryContainer = const Color(0xFFEADDFF);

  static Color text = const Color(0xFFE6E0E9);
  static Color muted = const Color(0xFFCAC4D0);
  static Color outline = const Color(0xFF49454F);

  static Color okBg = const Color(0xFF1F3D2B);
  static Color okFg = const Color(0xFFB7F2C8);

  static Color warnBg = const Color(0xFF4A3B12);
  static Color warnFg = const Color(0xFFFFE08A);

  static Color errBg = const Color(0xFF4E1B24);
  static Color errFg = const Color(0xFFFFB4AB);

  static Color consoleBg = const Color(0xFF0F0D13);

  static Color accentSeed(AppAccentPalette accent) => switch (accent) {
        AppAccentPalette.violet => const Color(0xFF7C4DFF),
        AppAccentPalette.blue => const Color(0xFF2563EB),
        AppAccentPalette.green => const Color(0xFF16A34A),
        AppAccentPalette.gray => const Color(0xFF6B7280),
      };
}

ThemeData buildExpressiveDarkTheme() => buildExpressiveTheme(
      mode: AppThemeMode.dark,
      accent: AppAccentPalette.violet,
    );

ThemeData buildExpressiveTheme({
  required AppThemeMode mode,
  required AppAccentPalette accent,
}) {
  final isLight = mode == AppThemeMode.light;
  final isAmoled = mode == AppThemeMode.amoled;
  final brightness = isLight ? Brightness.light : Brightness.dark;
  final seed = ExpressivePalette.accentSeed(accent);

  final baseScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );

  final bg = isLight
      ? const Color(0xFFF6F4F9)
      : (isAmoled ? const Color(0xFF000000) : const Color(0xFF141218));
  final panel = isLight
      ? const Color(0xFFFFFFFF)
      : (isAmoled ? const Color(0xFF09090C) : const Color(0xFF1D1B20));
  final card = isLight
      ? const Color(0xFFECE9F2)
      : (isAmoled ? const Color(0xFF121216) : const Color(0xFF211F26));
  final button = isLight
      ? const Color(0xFFE1DCE9)
      : (isAmoled ? const Color(0xFF1A1A22) : const Color(0xFF2B2930));
  final outline = isLight
      ? const Color(0xFFC9C4D0)
      : (isAmoled ? const Color(0xFF272730) : const Color(0xFF49454F));

  final colorScheme = baseScheme.copyWith(
    surface: panel,
    surfaceContainerLowest: isLight ? const Color(0xFFF0EEF4) : (isAmoled ? const Color(0xFF000000) : const Color(0xFF0F0D13)),
    surfaceContainerLow: panel,
    surfaceContainer: card,
    surfaceContainerHigh: button,
    outline: outline,
    error: isLight ? const Color(0xFFB3261E) : const Color(0xFFFFB4AB),
    errorContainer: isLight ? const Color(0xFFF9DEDC) : const Color(0xFF4E1B24),
  );

  // Sync all dynamic tokens used across screens.
  ExpressivePalette.background = bg;
  ExpressivePalette.panel = panel;
  ExpressivePalette.card = card;
  ExpressivePalette.button = button;
  ExpressivePalette.featured = isLight
      ? colorScheme.primaryContainer.withValues(alpha: 0.55)
      : (isAmoled ? colorScheme.primaryContainer.withValues(alpha: 0.35) : colorScheme.primaryContainer.withValues(alpha: 0.45));

  ExpressivePalette.primary = colorScheme.primary;
  ExpressivePalette.onPrimary = colorScheme.onPrimary;
  ExpressivePalette.primaryContainer = colorScheme.primaryContainer;
  ExpressivePalette.onPrimaryContainer = colorScheme.onPrimaryContainer;

  ExpressivePalette.text = colorScheme.onSurface;
  ExpressivePalette.muted = colorScheme.onSurfaceVariant;
  ExpressivePalette.outline = outline;

  ExpressivePalette.okBg = isLight ? const Color(0xFFD8F3DC) : const Color(0xFF1F3D2B);
  ExpressivePalette.okFg = isLight ? const Color(0xFF14532D) : const Color(0xFFB7F2C8);
  ExpressivePalette.warnBg = isLight ? const Color(0xFFFEF3C7) : const Color(0xFF4A3B12);
  ExpressivePalette.warnFg = isLight ? const Color(0xFF78350F) : const Color(0xFFFFE08A);
  ExpressivePalette.errBg = isLight ? const Color(0xFFFEE2E2) : const Color(0xFF4E1B24);
  ExpressivePalette.errFg = isLight ? const Color(0xFF7F1D1D) : const Color(0xFFFFB4AB);
  ExpressivePalette.consoleBg = isLight ? const Color(0xFFECEAEF) : (isAmoled ? const Color(0xFF050507) : const Color(0xFF0F0D13));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: bg,
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(32),
        side: BorderSide(color: outline),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: panel,
      indicatorColor: colorScheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: colorScheme.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: colorScheme.onPrimaryContainer,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: colorScheme.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
      labelType: NavigationRailLabelType.all,
      minWidth: 96,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        minimumSize: const Size(0, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
    ),
    textTheme: TextTheme(
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: colorScheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colorScheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 13,
        color: colorScheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 11.5,
        color: colorScheme.onSurfaceVariant,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
