import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/control_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/image_screen.dart';
import 'screens/storage_screen.dart';
import 'services/app_l10n.dart';
import 'services/camera_controller.dart';
import 'theme/expressive_theme.dart';
import 'widgets/onboarding_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CanonEosManagerApp());
}

class CanonEosManagerApp extends StatefulWidget {
  const CanonEosManagerApp({super.key});

  @override
  State<CanonEosManagerApp> createState() => _CanonEosManagerAppState();
}

class _CanonEosManagerAppState extends State<CanonEosManagerApp> {
  final ThemeController _themeController = ThemeController();

  @override
  void initState() {
    super.initState();
    _themeController.addListener(_onThemeChanged);
    _themeController.load();
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _themeController.removeListener(_onThemeChanged);
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = buildExpressiveTheme(
      mode: _themeController.mode,
      accent: _themeController.accent,
    );
    final isLight = _themeController.mode == AppThemeMode.light;
    final m3eData = M3EThemeData.fromMaterial(theme);

    return MaterialApp(
      title: 'Canon EOS Manager',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode: isLight ? ThemeMode.light : ThemeMode.dark,
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder: (_, child) => M3ETheme(
        data: m3eData,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _MainShell(themeController: _themeController),
    );
  }
}

class _MainShell extends StatefulWidget {
  final ThemeController themeController;

  const _MainShell({required this.themeController});

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  final CameraController _controller = CameraController();
  int _selectedIndex = 0;
  bool _onboardingShown = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    widget.themeController.addListener(_onChanged);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _controller.initialize();
    if (!mounted || _onboardingShown) return;
    final check = _controller.systemCheck;
    if (check != null && check.needsAction) {
      _onboardingShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openRepairDialog());
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _openRepairDialog() {
    final check = _controller.systemCheck;
    if (check == null) return;
    showDialog<void>(
      context: context,
      builder: (_) => OnboardingDialog(
        result: check,
        checker: _controller.checker,
        onRecheck: _controller.runSystemCheck,
        onReady: _controller.connected ? null : _controller.scanAndConnect,
      ),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    widget.themeController.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        controller: _controller,
        onOpenDiagnostics: _openRepairDialog,
      ),
      StorageScreen(controller: _controller),
      ControlScreen(controller: _controller),
      ImageScreen(controller: _controller),
      DiagnosticsScreen(
        controller: _controller,
        themeController: widget.themeController,
        onOpenRepairDialog: _openRepairDialog,
      ),
    ];

    final modeIcon = widget.themeController.mode == AppThemeMode.light
        ? Icons.light_mode_outlined
        : Icons.dark_mode_outlined;

    final modeLabel = widget.themeController.mode == AppThemeMode.light
        ? AppL10n.t('Modo claro (clic para cambiar)', 'Light mode (click to switch)')
        : AppL10n.t('Modo oscuro (clic para cambiar)', 'Dark mode (click to switch)');

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
            leading: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 16),
              child: Image.asset(
                'assets/images/logo_canon.png',
                width: 68,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text(
                  'Canon',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900),
                ),
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: modeLabel,
                        icon: Icon(modeIcon),
                        onPressed: widget.themeController.cycleMode,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'v${AppL10n.appVersion}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontFamily: 'monospace',
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            destinations: [
              NavigationRailDestination(
                icon: const Icon(Icons.dashboard_outlined),
                selectedIcon: const Icon(Icons.dashboard),
                label: Text(AppL10n.t('Resumen', 'Summary')),
              ),
              const NavigationRailDestination(
                icon: Icon(Icons.sd_card_outlined),
                selectedIcon: Icon(Icons.sd_card),
                label: Text('SD / PTP'),
              ),
              NavigationRailDestination(
                icon: const Icon(Icons.schedule_outlined),
                selectedIcon: const Icon(Icons.schedule),
                label: Text(AppL10n.t('Control', 'Control')),
              ),
              NavigationRailDestination(
                icon: const Icon(Icons.tune_outlined),
                selectedIcon: const Icon(Icons.tune),
                label: Text(AppL10n.t('Imagen', 'Image')),
              ),
              NavigationRailDestination(
                icon: const Icon(Icons.verified_user_outlined),
                selectedIcon: const Icon(Icons.verified_user),
                label: Text(AppL10n.t('Diagnóstico', 'Diagnostics')),
              ),
            ],
          ),
          VerticalDivider(width: 1, thickness: 1, color: Theme.of(context).colorScheme.outline),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: screens[_selectedIndex],
            ),
          ),
        ],
      ),
    );
  }
}
