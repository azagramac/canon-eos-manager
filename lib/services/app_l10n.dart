import 'dart:io';

/// Lightweight locale resolver:
/// Uses Spanish (Spain) ONLY when the OS locale is `es_ES` / `es-ES`;
/// otherwise defaults to English.
class AppL10n {
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');
  static const String repoUrl = 'https://github.com/azagramac/canon-eos-manager';
  static final bool isSpanish = _detectSpanishSpain();

  static bool _detectSpanishSpain() {
    final candidates = <String>[
      Platform.environment['LC_ALL'] ?? '',
      Platform.environment['LC_MESSAGES'] ?? '',
      Platform.environment['LANG'] ?? '',
      Platform.localeName,
    ];
    for (final raw in candidates) {
      final norm = raw.trim().toLowerCase().replaceAll('-', '_');
      if (norm.isEmpty) continue;
      return norm.startsWith('es_es');
    }
    return false;
  }

  /// Returns Spanish (Spain) text when the system locale is `es_ES`, otherwise English.
  static String t(String es, String en) => isSpanish ? es : en;
}
