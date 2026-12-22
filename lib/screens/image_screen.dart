import 'package:material_ui/material_ui.dart';

import '../models/camera_models.dart';
import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class ImageScreen extends StatefulWidget {
  final CameraController controller;

  const ImageScreen({super.key, required this.controller});

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> {
  String _selectedSection = '/main/imgsettings';

  static List<(String, String)> get _sections => [
        ('/main/imgsettings', AppL10n.t('Imagen', 'Image')),
        ('/main/capturesettings', AppL10n.t('Captura', 'Capture')),
        ('/main/settings', AppL10n.t('Ajustes', 'Settings')),
        ('/main/actions', AppL10n.t('Acciones', 'Actions')),
        ('/main/status', AppL10n.t('Estado (RO)', 'Status (RO)')),
        ('/main/other', 'PTP'),
      ];

  @override
  Widget build(BuildContext context) {
    final nodes = widget.controller.configNodes
        .where((n) => n.section == _selectedSection)
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                AppL10n.t('Imagen y árbol de configuración PTP', 'Image & PTP configuration tree'),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: ExpressivePalette.text,
                ),
              ),
              StatusChip(
                label: widget.controller.connected
                    ? '${nodes.length} ${AppL10n.t('parámetros', 'nodes')}'
                    : AppL10n.t('Desconectada', 'Disconnected'),
                tone: widget.controller.connected ? ChipTone.accent : ChipTone.error,
                mono: widget.controller.connected,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (path, label) in _sections)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _selectedSection == path,
                      onSelected: (_) => setState(() => _selectedSection = path),
                      selectedColor: ExpressivePalette.primaryContainer,
                      backgroundColor: ExpressivePalette.card,
                      side: BorderSide.none,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: nodes.isEmpty
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Container(
                        padding: const EdgeInsets.all(26),
                        decoration: BoxDecoration(
                          color: ExpressivePalette.card,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: ExpressivePalette.featured,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(Icons.tune_rounded, size: 28, color: ExpressivePalette.primary),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              AppL10n.t('Sin árbol PTP cargado', 'No PTP tree loaded'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: ExpressivePalette.text,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppL10n.t(
                                'Conecta una cámara Canon EOS por USB para inspeccionar y modificar sus propiedades en tiempo real.',
                                'Connect a Canon EOS camera over USB to inspect and edit its live PTP properties.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: ExpressivePalette.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final twoCols = constraints.maxWidth >= 960;
                      if (!twoCols) {
                        return ListView.separated(
                          itemCount: nodes.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, index) => _ConfigNodeRow(
                            node: nodes[index],
                            controller: widget.controller,
                          ),
                        );
                      }
                      final rowCount = (nodes.length + 1) ~/ 2;
                      return ListView.separated(
                        itemCount: rowCount,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, rowIdx) {
                          final left = nodes[rowIdx * 2];
                          final rightIdx = rowIdx * 2 + 1;
                          final right = rightIdx < nodes.length ? nodes[rightIdx] : null;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _ConfigNodeRow(node: left, controller: widget.controller),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: right != null
                                    ? _ConfigNodeRow(node: right, controller: widget.controller)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ConfigNodeRow extends StatelessWidget {
  final ConfigNode node;
  final CameraController controller;

  const _ConfigNodeRow({required this.node, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: ExpressivePalette.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: ExpressivePalette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  node.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: ExpressivePalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(
            label: node.type,
            tone: node.isUnknownVendorValue ? ChipTone.warn : ChipTone.accent,
            mono: true,
          ),
          const SizedBox(width: 6),
          StatusChip(
            label: node.readonly ? 'RO' : 'RW',
            tone: node.readonly ? ChipTone.neutral : ChipTone.ok,
            mono: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerRight,
              child: _buildControl(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControl(BuildContext context) {
    if (node.readonly) {
      return Text(
        node.displayValue,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          color: node.isUnknownVendorValue ? ExpressivePalette.warnFg : ExpressivePalette.muted,
        ),
        overflow: TextOverflow.ellipsis,
      );
    }

    if (node.type == 'TOGGLE') {
      final on = node.value == 1 || node.value == true;
      return Switch(
        value: on,
        onChanged: (v) => controller.setConfigInt(node.path, v ? 1 : 0),
      );
    }

    if (node.type == 'RADIO' && node.choices.isNotEmpty) {
      final current = node.choices.contains(node.displayValue)
          ? node.displayValue
          : node.choices.first;
      return DropdownButton<String>(
        value: current,
        isExpanded: true,
        dropdownColor: ExpressivePalette.panel,
        underline: const SizedBox.shrink(),
        items: [
          for (final ch in node.choices)
            DropdownMenuItem(
              value: ch,
              child: Text(
                ch,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
        ],
        onChanged: node.choices.length <= 1
            ? null
            : (val) {
                if (val != null) controller.setConfigString(node.path, val);
              },
      );
    }

    return Text(
      node.displayValue,
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: 12,
        color: ExpressivePalette.text,
      ),
      overflow: TextOverflow.ellipsis,
    );
  }
}
