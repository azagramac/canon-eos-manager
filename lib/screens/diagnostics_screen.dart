import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../models/camera_models.dart';
import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../services/system_checker.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class DiagnosticsScreen extends StatefulWidget {
  final CameraController controller;
  final ThemeController themeController;
  final VoidCallback onOpenRepairDialog;

  const DiagnosticsScreen({
    super.key,
    required this.controller,
    required this.themeController,
    required this.onOpenRepairDialog,
  });

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  bool _copiedRule = false;

  String _shortHome(String fullPath) {
    final home = Platform.environment['HOME'] ?? '';
    if (home.isNotEmpty && fullPath.startsWith(home)) {
      return '~${fullPath.substring(home.length)}';
    }
    return fullPath;
  }

  Future<void> _copyUdevRule() async {
    await Clipboard.setData(const ClipboardData(text: SystemCheckerService.udevRuleContent));
    if (!mounted) return;
    setState(() => _copiedRule = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedRule = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final check = widget.controller.systemCheck;
    final allOk = check != null && !check.needsAction;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header bar
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 10,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    AppL10n.t('Diagnóstico del sistema', 'System diagnostics'),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: ExpressivePalette.text,
                    ),
                  ),
                  if (check != null)
                    StatusChip(
                      label: allOk
                          ? AppL10n.t('Entorno listo', 'Environment ready')
                          : AppL10n.t('Revisión pendiente', 'Action required'),
                      tone: allOk ? ChipTone.ok : ChipTone.warn,
                    ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  M3EButton.icon(
                    style: M3EButtonStyle.tonal,
                    size: M3EButtonSize.sm,
                    onPressed: widget.controller.runSystemCheck,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(AppL10n.t('Comprobar', 'Re-check')),
                  ),
                  M3EButton.icon(
                    style: M3EButtonStyle.filled,
                    size: M3EButtonSize.sm,
                    onPressed: widget.onOpenRepairDialog,
                    icon: const Icon(Icons.build_outlined, size: 17),
                    label: Text(AppL10n.t('Reparar entorno', 'Repair environment')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Asymmetric 2-column Bento layout on desktop
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 920;
              final leftColumn = _buildEnvironmentColumn(check);
              final rightColumn = _buildAppearanceAndAboutColumn();

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftColumn,
                    const SizedBox(height: 14),
                    rightColumn,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 12, child: leftColumn),
                  const SizedBox(width: 16),
                  Expanded(flex: 9, child: rightColumn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEnvironmentColumn(SystemCheckResult? check) {
    final passedCount = check == null
        ? 0
        : [
            check.libgphoto2Ok,
            check.gphoto2CliOk,
            check.udevRuleOk,
            check.plugdevMember,
            check.conflictingProcesses.isEmpty,
          ].where((ok) => ok).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2x2 Dependencies & permissions card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExpressivePalette.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppL10n.t('Dependencias y permisos USB', 'USB dependencies & permissions'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ExpressivePalette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppL10n.t(
                            'Requisitos para operar la cámara sin privilegios root',
                            'Requirements for non-root camera communication',
                          ),
                          style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
                        ),
                      ],
                    ),
                  ),
                  if (check != null)
                    StatusChip(
                      label: '$passedCount / 5 OK',
                      tone: passedCount == 5 ? ChipTone.ok : ChipTone.accent,
                      mono: true,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (check == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      AppL10n.t('Ejecutando verificación…', 'Running diagnostics…'),
                      style: TextStyle(color: ExpressivePalette.muted),
                    ),
                  ),
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DiagTile(
                        icon: Icons.memory_rounded,
                        title: 'libgphoto2',
                        detail: check.libgphoto2Detail,
                        ok: check.libgphoto2Ok,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DiagTile(
                        icon: Icons.terminal_rounded,
                        title: AppL10n.t('CLI gphoto2', 'gphoto2 CLI'),
                        detail: check.gphoto2CliDetail,
                        ok: check.gphoto2CliOk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DiagTile(
                        icon: Icons.verified_user_outlined,
                        title: AppL10n.t('Grupo plugdev', 'plugdev group'),
                        detail: check.plugdevDetail,
                        ok: check.plugdevMember,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DiagTile(
                        icon: Icons.usb_rounded,
                        title: 'gvfs-gphoto2',
                        detail: check.conflictingProcesses.isEmpty
                            ? AppL10n.t('Sin bloqueos USB activos', 'No active USB locks')
                            : '${AppL10n.t('En ejecución', 'Running')}: ${check.conflictingProcesses.join(', ')}',
                        ok: check.conflictingProcesses.isEmpty,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Integrated udev rule card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExpressivePalette.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: ExpressivePalette.featured,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.rule_rounded, size: 20, color: ExpressivePalette.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppL10n.t('Regla udev del sistema', 'System udev rule'),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: ExpressivePalette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          SystemCheckerService.udevRulePath,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: ExpressivePalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (check != null)
                    StatusChip(
                      label: check.udevRuleOk
                          ? AppL10n.t('Instalada', 'Installed')
                          : AppL10n.t('Pendiente', 'Missing'),
                      tone: check.udevRuleOk ? ChipTone.ok : ChipTone.warn,
                    ),
                ],
              ),
              if (check != null) ...[
                const SizedBox(height: 10),
                Text(
                  check.udevRuleDetail,
                  style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                decoration: BoxDecoration(
                  color: ExpressivePalette.consoleBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ExpressivePalette.outline),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        SystemCheckerService.udevRuleContent.trim(),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.45,
                          color: ExpressivePalette.okFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: _copiedRule
                          ? AppL10n.t('Copiada', 'Copied')
                          : AppL10n.t('Copiar regla', 'Copy rule'),
                      onPressed: _copyUdevRule,
                      icon: Icon(
                        _copiedRule ? Icons.check_rounded : Icons.content_copy_rounded,
                        size: 17,
                        color: _copiedRule ? ExpressivePalette.okFg : ExpressivePalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAppearanceAndAboutColumn() {
    final tc = widget.themeController;
    final darkLabel = AppL10n.t('Oscuro', 'Dark');
    final lightLabel = AppL10n.t('Claro', 'Light');

    final selectedModeLabel = tc.mode == AppThemeMode.light ? lightLabel : darkLabel;

    final accents = [
      (AppAccentPalette.violet, AppL10n.t('Violeta', 'Violet'), const Color(0xFFD0BCFF)),
      (AppAccentPalette.blue, AppL10n.t('Azul', 'Blue'), const Color(0xFF60A5FA)),
      (AppAccentPalette.green, AppL10n.t('Verde', 'Green'), const Color(0xFF4ADE80)),
      (AppAccentPalette.gray, AppL10n.t('Gris', 'Gray'), const Color(0xFF9CA3AF)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Appearance & theme card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExpressivePalette.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppL10n.t('Apariencia', 'Appearance'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ExpressivePalette.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppL10n.t(
                  'Tema Material 3 Expressive y paleta de acento',
                  'Material 3 Expressive theme and accent palette',
                ),
                style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
              ),
              const SizedBox(height: 16),
              Text(
                AppL10n.t('MODO', 'MODE'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: ExpressivePalette.muted,
                ),
              ),
              const SizedBox(height: 8),
              ConnectedButtonGroup(
                options: [darkLabel, lightLabel],
                selected: selectedModeLabel,
                onSelected: (val) {
                  tc.setMode(val == lightLabel ? AppThemeMode.light : AppThemeMode.dark);
                },
              ),
              const SizedBox(height: 16),
              Text(
                AppL10n.t('COLOR DE ACENTO', 'ACCENT COLOR'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: ExpressivePalette.muted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _AccentTile(
                      label: accents[0].$2,
                      swatch: accents[0].$3,
                      selected: tc.accent == accents[0].$1,
                      onTap: () => tc.setAccent(accents[0].$1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AccentTile(
                      label: accents[1].$2,
                      swatch: accents[1].$3,
                      selected: tc.accent == accents[1].$1,
                      onTap: () => tc.setAccent(accents[1].$1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _AccentTile(
                      label: accents[2].$2,
                      swatch: accents[2].$3,
                      selected: tc.accent == accents[2].$1,
                      onTap: () => tc.setAccent(accents[2].$1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AccentTile(
                      label: accents[3].$2,
                      swatch: accents[3].$3,
                      selected: tc.accent == accents[3].$1,
                      onTap: () => tc.setAccent(accents[3].$1),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // About & repository card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: ExpressivePalette.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'packaging/icons/hicolor/128x128/apps/canon-eos-manager.png',
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 46,
                        height: 46,
                        color: ExpressivePalette.featured,
                        child: Icon(Icons.camera_alt_outlined, color: ExpressivePalette.primary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Canon EOS Manager',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: ExpressivePalette.text,
                              ),
                            ),
                            StatusChip(
                              label: 'v${AppL10n.appVersion}',
                              tone: ChipTone.accent,
                              mono: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          AppL10n.t(
                            'Control nativo USB/PTP · Flutter Linux',
                            'Native USB/PTP control · Flutter Linux',
                          ),
                          style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: ExpressivePalette.button,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _MetaLine(
                      label: AppL10n.t('Bridge nativo', 'Native bridge'),
                      value: 'libcamera_bridge.so (v${widget.controller.bridge.version})',
                    ),
                    Divider(height: 14, color: ExpressivePalette.outline.withValues(alpha: 0.55)),
                    Tooltip(
                      message: SystemCheckerService.stateFilePath,
                      child: _MetaLine(
                        label: AppL10n.t('Estado local', 'Local state'),
                        value: _shortHome(SystemCheckerService.stateFilePath),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'github.com/azagramac/canon-eos-manager',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: ExpressivePalette.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  M3EButton.icon(
                    style: M3EButtonStyle.tonal,
                    size: M3EButtonSize.sm,
                    onPressed: () => Process.run('xdg-open', const [AppL10n.repoUrl]),
                    icon: _GitHubMark(color: ExpressivePalette.onPrimaryContainer, size: 16),
                    label: const Text('GitHub'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DiagTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final bool ok;

  const _DiagTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.ok,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExpressivePalette.button,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 19, color: ok ? ExpressivePalette.primary : ExpressivePalette.warnFg),
              StatusChip(
                label: ok ? 'OK' : AppL10n.t('Revisar', 'Check'),
                tone: ok ? ChipTone.ok : ChipTone.warn,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: ExpressivePalette.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ExpressivePalette.muted,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccentTile extends StatelessWidget {
  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  const _AccentTile({
    required this.label,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = selected ? 20.0 : 12.0;
    return Material(
      color: selected ? ExpressivePalette.featured : ExpressivePalette.button,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: selected ? ExpressivePalette.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, size: 13, color: Color(0xFF141218))
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: ExpressivePalette.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final String label;
  final String value;

  const _MetaLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: ExpressivePalette.muted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: ExpressivePalette.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _GitHubMark extends StatelessWidget {
  final Color color;
  final double size;

  const _GitHubMark({required this.color, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GitHubMarkPainter(color),
    );
  }
}

class _GitHubMarkPainter extends CustomPainter {
  final Color color;

  const _GitHubMarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final path = Path()
      ..moveTo(12 * s, 0.5 * s)
      ..cubicTo(5.65 * s, 0.5 * s, 0.5 * s, 5.65 * s, 0.5 * s, 12 * s)
      ..cubicTo(0.5 * s, 17.08 * s, 3.79 * s, 21.39 * s, 8.36 * s, 22.91 * s)
      ..cubicTo(8.94 * s, 23.02 * s, 9.15 * s, 22.66 * s, 9.15 * s, 22.36 * s)
      ..cubicTo(9.15 * s, 22.09 * s, 9.14 * s, 21.37 * s, 9.14 * s, 20.42 * s)
      ..cubicTo(5.94 * s, 21.11 * s, 5.27 * s, 18.88 * s, 5.27 * s, 18.88 * s)
      ..cubicTo(4.75 * s, 17.55 * s, 3.99 * s, 17.20 * s, 3.99 * s, 17.20 * s)
      ..cubicTo(2.95 * s, 16.49 * s, 4.07 * s, 16.50 * s, 4.07 * s, 16.50 * s)
      ..cubicTo(5.22 * s, 16.58 * s, 5.83 * s, 17.68 * s, 5.83 * s, 17.68 * s)
      ..cubicTo(6.85 * s, 19.44 * s, 8.51 * s, 18.93 * s, 9.17 * s, 18.63 * s)
      ..cubicTo(9.27 * s, 17.89 * s, 9.57 * s, 17.39 * s, 9.90 * s, 17.10 * s)
      ..cubicTo(7.35 * s, 16.81 * s, 4.66 * s, 15.82 * s, 4.66 * s, 11.41 * s)
      ..cubicTo(4.66 * s, 10.15 * s, 5.11 * s, 9.13 * s, 5.85 * s, 8.32 * s)
      ..cubicTo(5.73 * s, 8.03 * s, 5.33 * s, 6.85 * s, 5.96 * s, 5.27 * s)
      ..cubicTo(5.96 * s, 5.27 * s, 6.93 * s, 4.96 * s, 9.13 * s, 6.45 * s)
      ..cubicTo(10.05 * s, 6.19 * s, 11.03 * s, 6.07 * s, 12.00 * s, 6.06 * s)
      ..cubicTo(12.97 * s, 6.07 * s, 13.95 * s, 6.19 * s, 14.87 * s, 6.45 * s)
      ..cubicTo(17.07 * s, 4.96 * s, 18.04 * s, 5.27 * s, 18.04 * s, 5.27 * s)
      ..cubicTo(18.67 * s, 6.85 * s, 18.27 * s, 8.03 * s, 18.15 * s, 8.32 * s)
      ..cubicTo(18.89 * s, 9.13 * s, 19.34 * s, 10.15 * s, 19.34 * s, 11.41 * s)
      ..cubicTo(19.34 * s, 15.83 * s, 16.65 * s, 16.81 * s, 14.09 * s, 17.09 * s)
      ..cubicTo(14.50 * s, 17.45 * s, 14.86 * s, 18.15 * s, 14.86 * s, 19.22 * s)
      ..cubicTo(14.86 * s, 20.76 * s, 14.85 * s, 22.00 * s, 14.85 * s, 22.36 * s)
      ..cubicTo(14.85 * s, 22.67 * s, 15.05 * s, 23.03 * s, 15.64 * s, 22.91 * s)
      ..cubicTo(20.21 * s, 21.39 * s, 23.50 * s, 17.08 * s, 23.50 * s, 12.00 * s)
      ..cubicTo(23.50 * s, 5.65 * s, 18.35 * s, 0.50 * s, 12.00 * s, 0.50 * s)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _GitHubMarkPainter oldDelegate) => oldDelegate.color != color;
}
