import 'package:material_ui/material_ui.dart';

import '../models/camera_models.dart';
import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final CameraController controller;
  final VoidCallback onOpenDiagnostics;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenDiagnostics,
  });

  String _fmtInt(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rev = s.length - i;
      if (i > 0 && rev % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final drift = controller.cameraClock.difference(controller.hostClock).inSeconds.abs();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with status chips
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Text(
                controller.connected ? controller.identity.model : 'Canon EOS Manager',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: ExpressivePalette.text,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(
                    label: controller.connected
                        ? AppL10n.t('Conectada', 'Connected')
                        : AppL10n.t('Desconectada', 'Disconnected'),
                    tone: controller.connected ? ChipTone.ok : ChipTone.error,
                  ),
                  StatusChip(
                    label: controller.connected ? 'FW ${controller.identity.version}' : 'FW —',
                    mono: true,
                  ),
                  StatusChip(
                    label: controller.ntpStatus.synced
                        ? 'NTP OK'
                        : AppL10n.t('NTP sin sinc.', 'NTP unsynced'),
                    tone: controller.ntpStatus.synced ? ChipTone.ok : ChipTone.warn,
                  ),
                  FilledButton.tonal(
                    onPressed: controller.busy ? null : controller.scanAndConnect,
                    style: FilledButton.styleFrom(
                      backgroundColor: ExpressivePalette.primaryContainer,
                      foregroundColor: ExpressivePalette.onPrimaryContainer,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(controller.connected
                        ? AppL10n.t('Actualizar', 'Refresh')
                        : AppL10n.t('Conectar', 'Connect')),
                  ),
                  FilledButton.tonal(
                    onPressed: onOpenDiagnostics,
                    style: FilledButton.styleFrom(
                      backgroundColor: ExpressivePalette.button,
                      foregroundColor: ExpressivePalette.text,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text(AppL10n.t('Diagnóstico', 'Diagnostics')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (!controller.connected && controller.lastError.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: ExpressivePalette.errBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: ExpressivePalette.errFg.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      controller.lastError,
                      style: TextStyle(color: ExpressivePalette.errFg, fontSize: 12.5),
                    ),
                  ),
                  if (controller.lastErrorCode == -53) ...[
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: controller.busy ? null : controller.releaseGvfsAndReconnect,
                      child: Text(AppL10n.t('Liberar gvfs y reconectar', 'Release gvfs & reconnect')),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 4-KPI summary row
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 760;
              final cards = [
                KpiCard(
                  label: AppL10n.t('Disparos', 'Shutter count'),
                  value: controller.connected ? _fmtInt(controller.shutterCounter) : '—',
                  subtitle: AppL10n.t('Obturaciones totales', 'Total actuations'),
                  backgroundColor: ExpressivePalette.featured,
                ),
                BatteryKpiCard(
                  percent: controller.batteryPercent,
                  connected: controller.connected,
                ),
                KpiCard(
                  label: AppL10n.t('Restantes', 'Remaining'),
                  value: controller.connected ? _fmtInt(controller.availableShots) : '—',
                  subtitle: controller.connected
                      ? (controller.captureTarget.contains('RAM')
                          ? AppL10n.t('Estimados en modo RAM → PC', 'Estimated in RAM → PC mode')
                          : AppL10n.t('Estimados en tarjeta SD', 'Estimated on SD card'))
                      : AppL10n.t('Sin conexión', 'Disconnected'),
                ),
                KpiCard(
                  label: AppL10n.t('Tarjeta SD', 'SD card'),
                  value: controller.connected ? '${_fmtInt(controller.storage.freeMb)} MB' : '—',
                  subtitle: controller.connected
                      ? AppL10n.t(
                          'Libres de ${_fmtInt(controller.storage.capacityMb)} MB',
                          'Free of ${_fmtInt(controller.storage.capacityMb)} MB',
                        )
                      : AppL10n.t('Sin conexión', 'Disconnected'),
                ),
              ];

              if (narrow) {
                return GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 2.0,
                  children: cards,
                );
              }
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: cards[i]),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Clock and quick controls
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 860;
              final clockCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ExpressivePalette.card,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          '${AppL10n.t('Reloj y sincronización', 'Clock & sync')} · Δ $drift s',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        StatusChip(
                          label: controller.clockSyncMode == ClockSyncMode.local
                              ? AppL10n.t('Local directa', 'Local direct')
                              : 'UTC (syncdatetime)',
                          tone: ChipTone.accent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ClockLine(
                      label: '${AppL10n.t('Reloj del equipo', 'Host clock')} · ${controller.ntpStatus.timezone}',
                      time: _fmtTime(controller.hostClock),
                      color: ExpressivePalette.text,
                    ),
                    Divider(color: ExpressivePalette.outline, height: 22),
                    _ClockLine(
                      label: controller.connected
                          ? controller.identity.model
                          : AppL10n.t('Cámara Canon EOS', 'Canon EOS camera'),
                      time: _fmtTime(controller.cameraClock),
                      color: ExpressivePalette.primary,
                    ),
                    const SizedBox(height: 14),
                    ConnectedButtonGroup(
                      options: [AppL10n.t('Hora local del sistema', 'System local time'), 'UTC'],
                      selected: controller.clockSyncMode == ClockSyncMode.local
                          ? AppL10n.t('Hora local del sistema', 'System local time')
                          : 'UTC',
                      onSelected: (val) => controller.setClockSyncMode(
                        val == 'UTC' ? ClockSyncMode.utc : ClockSyncMode.local,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(200, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                        ),
                        onPressed: controller.connected ? controller.syncClockNow : null,
                        icon: const Icon(Icons.sync, size: 18),
                        label: Text(AppL10n.t('Sincronizar hora', 'Sync clock')),
                      ),
                    ),
                  ],
                ),
              );

              final quickCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ExpressivePalette.card,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppL10n.t('Controles rápidos', 'Quick controls'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickTile(
                            title: 'Auto Focus',
                            subtitle: controller.autoFocusBusy ? 'Enfocando...' : 'Listo',
                            active: controller.autoFocusBusy,
                            onTap: controller.triggerAutofocus,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickTile(
                            title: 'Bulb',
                            subtitle: controller.bulbActive ? 'Activo' : 'Inactivo',
                            active: controller.bulbActive,
                            onTap: () => controller.toggleQuick('bulb'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickTile(
                            title: 'Bloqueo IU',
                            subtitle: controller.uiLocked ? 'Bloqueado' : 'Libre',
                            active: controller.uiLocked,
                            onTap: () => controller.toggleQuick('uilock'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickTile(
                            title: 'Visor EVF',
                            subtitle: controller.viewfinderOn ? 'Encendido' : 'Apagado',
                            active: controller.viewfinderOn,
                            onTap: () => controller.toggleQuick('viewfinder'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickTile(
                            title: 'Captura',
                            subtitle: controller.captureTarget,
                            active: controller.captureTarget.contains('RAM'),
                            onTap: () => controller.setConfigChoiceMatching(
                              '/main/settings/capturetarget',
                              controller.captureTarget.contains('RAM')
                                  ? ['card', 'tarjeta']
                                  : ['ram'],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              if (narrow) {
                return Column(
                  children: [clockCard, const SizedBox(height: 12), quickCard],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 12, child: clockCard),
                  const SizedBox(width: 14),
                  Expanded(flex: 10, child: quickCard),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Identidad EOS
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: ExpressivePalette.card,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppL10n.t('Identidad EOS', 'EOS Identity'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  '${controller.identity.manufacturer} · ${controller.identity.model} · '
                  'Serie EOS ${controller.identity.eosSerialNumber} · '
                  'Serial ${controller.identity.serialNumber} · '
                  'PTP ${controller.identity.ptpVersion} · DPOF ${controller.identity.dpofVersion} · '
                  'Extensión ${controller.identity.vendorExtension}',
                  style: TextStyle(color: ExpressivePalette.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Live PTP console
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: ExpressivePalette.consoleBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: ExpressivePalette.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppL10n.t('Consola PTP en vivo', 'Live PTP console'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  controller.ptpLogs.reversed.take(12).toList().reversed.join('\n'),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                    color: ExpressivePalette.okFg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClockLine extends StatelessWidget {
  final String label;
  final String time;
  final Color color;

  const _ClockLine({required this.label, required this.time, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: ExpressivePalette.muted)),
        Text(
          time,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool active;
  final VoidCallback onTap;

  const _QuickTile({
    required this.title,
    required this.subtitle,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? ExpressivePalette.featured : ExpressivePalette.button,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 3),
              Text(subtitle, style: TextStyle(color: ExpressivePalette.muted, fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
  }
}
