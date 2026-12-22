import 'dart:io';

import 'package:flutter/material.dart';

import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../services/system_checker.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class DiagnosticsScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final check = controller.systemCheck;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppL10n.t('Diagnóstico del sistema', 'System diagnostics'),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: controller.runSystemCheck,
                    child: Text(AppL10n.t('Volver a comprobar', 'Re-run check')),
                  ),
                  FilledButton(
                    onPressed: onOpenRepairDialog,
                    child: Text(AppL10n.t('Reparar entorno', 'Repair environment')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (check != null) ...[
            _DiagCard(
              title: AppL10n.t('Biblioteca libgphoto2', 'libgphoto2 library'),
              detail: check.libgphoto2Detail,
              ok: check.libgphoto2Ok,
            ),
            _DiagCard(
              title: AppL10n.t('Utilidad gphoto2', 'gphoto2 CLI utility'),
              detail: check.gphoto2CliDetail,
              ok: check.gphoto2CliOk,
            ),
            _DiagCard(
              title: AppL10n.t('Regla udev', 'udev rule'),
              detail: '${SystemCheckerService.udevRulePath} · ${check.udevRuleDetail}',
              ok: check.udevRuleOk,
            ),
            _DiagCard(
              title: AppL10n.t('Permisos de usuario (grupo plugdev)', 'User permissions (plugdev group)'),
              detail: check.plugdevDetail,
              ok: check.plugdevMember,
            ),
            _DiagCard(
              title: AppL10n.t('Servicios en conflicto (gvfs-gphoto2)', 'Conflicting services (gvfs-gphoto2)'),
              detail: check.conflictingProcesses.isEmpty
                  ? AppL10n.t('Ninguno activo', 'None active')
                  : '${AppL10n.t('En ejecución', 'Running')}: ${check.conflictingProcesses.join(', ')}',
              ok: check.conflictingProcesses.isEmpty,
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppL10n.t('Apariencia y colores', 'Appearance & colors'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (m, lbl) in [
                      (AppThemeMode.dark, AppL10n.t('Oscuro', 'Dark')),
                      (AppThemeMode.light, AppL10n.t('Claro', 'Light')),
                      (AppThemeMode.amoled, 'AMOLED'),
                    ])
                      ChoiceChip(
                        label: Text(lbl),
                        selected: themeController.mode == m,
                        onSelected: (_) => themeController.setMode(m),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (a, lbl, color) in [
                      (AppAccentPalette.violet, AppL10n.t('Violeta', 'Violet'), const Color(0xFFD0BCFF)),
                      (AppAccentPalette.blue, AppL10n.t('Azul', 'Blue'), const Color(0xFF60A5FA)),
                      (AppAccentPalette.green, AppL10n.t('Verde', 'Green'), const Color(0xFF4ADE80)),
                      (AppAccentPalette.gray, AppL10n.t('Gris', 'Gray'), const Color(0xFF9CA3AF)),
                    ])
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: color, radius: 7),
                        label: Text(lbl),
                        selected: themeController.accent == a,
                        onSelected: (_) => themeController.setAccent(a),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ExpressivePalette.consoleBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: ExpressivePalette.outline),
            ),
            child: SelectableText(
              SystemCheckerService.udevRuleContent,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: ExpressivePalette.okFg,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Canon EOS Manager v${AppL10n.appVersion} · ${AppL10n.t('Archivo de diagnóstico', 'Diagnostics file')}: ${SystemCheckerService.stateFilePath}',
                style: TextStyle(fontSize: 11.5, color: ExpressivePalette.muted),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => Process.run('xdg-open', const [AppL10n.repoUrl]),
                icon: const Icon(Icons.open_in_new, size: 14),
                label: const Text('GitHub', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagCard extends StatelessWidget {
  final String title;
  final String detail;
  final bool ok;

  const _DiagCard({required this.title, required this.detail, required this.ok});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: ExpressivePalette.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text(detail, style: TextStyle(color: ExpressivePalette.muted, fontSize: 12)),
              ],
            ),
          ),
          StatusChip(
            label: ok ? 'OK' : 'Revisar',
            tone: ok ? ChipTone.ok : ChipTone.warn,
          ),
        ],
      ),
    );
  }
}
