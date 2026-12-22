import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class StorageScreen extends StatelessWidget {
  final CameraController controller;

  const StorageScreen({super.key, required this.controller});

  String _fmtMb(int mb) {
    final s = mb.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rev = s.length - i;
      if (i > 0 && rev % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return '$buf MB';
  }

  @override
  Widget build(BuildContext context) {
    final s = controller.storage;
    final id = controller.identity;
    final connected = controller.connected;
    final usedMb = (s.capacityMb - s.freeMb).clamp(0, s.capacityMb);

    final d402 = connected ? (controller.findNode('/main/other/d402')?.displayValue ?? '—') : '—';
    final d407 = connected ? (controller.findNode('/main/other/d407')?.displayValue ?? '—') : '—';
    final d406 = connected ? (controller.findNode('/main/other/d406')?.displayValue ?? '—') : '—';

    final capsList = id.capabilities
        .expand((c) => c.split(','))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();

    final displayList = id.displayFormats == '—'
        ? <String>[]
        : id.displayFormats.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppL10n.t('Almacenamiento y capacidades', 'Storage & capabilities'),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ExpressivePalette.text),
              ),
              StatusChip(
                label: connected
                    ? AppL10n.t('Conectada', 'Connected')
                    : AppL10n.t('Desconectada', 'Disconnected'),
                tone: connected ? ChipTone.ok : ChipTone.error,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main SD card summary
          Container(
            padding: const EdgeInsets.all(22),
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ExpressivePalette.featured,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.sd_card, color: ExpressivePalette.primary, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            connected
                                ? '${AppL10n.t('Tarjeta SD', 'SD card')} · ${s.id}'
                                : AppL10n.t('Tarjeta SD', 'SD card'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ExpressivePalette.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            connected
                                ? '${AppL10n.t('Ruta base', 'Base path')}: ${s.basedir}'
                                : AppL10n.t(
                                    'Conecta la cámara para consultar el almacenamiento',
                                    'Connect the camera to inspect storage',
                                  ),
                            style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
                          ),
                        ],
                      ),
                    ),
                    if (connected) StatusChip(label: s.accessLabel, tone: ChipTone.ok),
                  ],
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: connected ? s.usedRatio.clamp(0.01, 1.0) : 0.0,
                    minHeight: 14,
                    backgroundColor: ExpressivePalette.button,
                    color: ExpressivePalette.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatMini(
                        label: AppL10n.t('Capacidad total', 'Total capacity'),
                        value: connected ? _fmtMb(s.capacityMb) : '—',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatMini(
                        label: AppL10n.t('Espacio libre', 'Free space'),
                        value: connected ? _fmtMb(s.freeMb) : '—',
                        valueColor: connected ? ExpressivePalette.okFg : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatMini(
                        label: AppL10n.t('Espacio usado', 'Used space'),
                        value: connected ? _fmtMb(usedMb) : '—',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatMini(
                        label: AppL10n.t('Uso', 'Usage'),
                        value: connected ? '${(s.usedRatio * 100).toStringAsFixed(1)} %' : '—',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2-column grid to utilize horizontal space cleanly
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 860;
              final capsCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ExpressivePalette.card,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppL10n.t('Capacidades y formatos', 'Capabilities & formats'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ExpressivePalette.text),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppL10n.t('Capacidades admitidas', 'Supported capabilities'),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ExpressivePalette.muted),
                    ),
                    const SizedBox(height: 8),
                    if (capsList.isEmpty)
                      Text('—', style: TextStyle(color: ExpressivePalette.muted))
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in capsList) StatusChip(label: c, tone: ChipTone.accent),
                        ],
                      ),
                    const SizedBox(height: 18),
                    Text(
                      AppL10n.t('Formato de captura', 'Capture format'),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ExpressivePalette.muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      connected ? id.captureFormats : '—',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ExpressivePalette.text),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppL10n.t('Formatos de reproducción', 'Display formats'),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ExpressivePalette.muted),
                    ),
                    const SizedBox(height: 8),
                    if (displayList.isEmpty)
                      Text('—', style: TextStyle(color: ExpressivePalette.muted))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final fmt in displayList) StatusChip(label: fmt, mono: true),
                        ],
                      ),
                  ],
                ),
              );

              final ptpCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ExpressivePalette.card,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppL10n.t('Propiedades PTP del dispositivo', 'PTP device properties'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ExpressivePalette.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppL10n.t(
                        'Identificadores de sesión reportados por la cámara.',
                        'Session identifiers reported by the camera.',
                      ),
                      style: TextStyle(fontSize: 12, color: ExpressivePalette.muted),
                    ),
                    const SizedBox(height: 12),
                    _PtpRow(
                      code: '0xd402',
                      description: AppL10n.t('Modelo del dispositivo', 'Device model'),
                      perm: 'RO',
                      value: d402,
                    ),
                    _PtpRow(
                      code: '0xd407',
                      description: AppL10n.t('Estado de sesión', 'Session status'),
                      perm: 'RO',
                      value: d407,
                    ),
                    _PtpRow(
                      code: '0xd406',
                      description: AppL10n.t('Iniciador de sesión', 'Session initiator'),
                      perm: 'RW',
                      value: d406,
                      isLast: true,
                    ),
                  ],
                ),
              );

              if (narrow) {
                return Column(children: [capsCard, const SizedBox(height: 14), ptpCard]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: capsCard),
                  const SizedBox(width: 14),
                  Expanded(flex: 5, child: ptpCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatMini({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ExpressivePalette.button,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: ExpressivePalette.muted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: valueColor ?? ExpressivePalette.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PtpRow extends StatelessWidget {
  final String code;
  final String description;
  final String perm;
  final String value;
  final bool isLast;

  const _PtpRow({
    required this.code,
    required this.description,
    required this.perm,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: ExpressivePalette.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: ExpressivePalette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(fontSize: 11.5, color: ExpressivePalette.muted),
                ),
              ],
            ),
          ),
          StatusChip(
            label: perm,
            tone: perm == 'RW' ? ChipTone.ok : ChipTone.neutral,
            mono: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                color: ExpressivePalette.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
