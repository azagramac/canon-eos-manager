import 'package:flutter/material.dart';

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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppL10n.t('Imagen y árbol de configuración PTP', 'Image & PTP configuration tree'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (path, label) in _sections) ...[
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
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView.separated(
              itemCount: nodes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _ConfigNodeRow(
                node: nodes[index],
                controller: widget.controller,
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: ExpressivePalette.card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(node.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(
                  node.path,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: ExpressivePalette.muted,
                  ),
                ),
              ],
            ),
          ),
          StatusChip(
            label: node.type,
            tone: node.isUnknownVendorValue ? ChipTone.warn : ChipTone.accent,
            mono: true,
          ),
          const SizedBox(width: 8),
          StatusChip(
            label: node.readonly ? 'RO' : 'RW',
            tone: node.readonly ? ChipTone.neutral : ChipTone.ok,
            mono: true,
          ),
          const SizedBox(width: 14),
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
        dropdownColor: ExpressivePalette.panel,
        underline: const SizedBox.shrink(),
        items: [
          for (final ch in node.choices)
            DropdownMenuItem(value: ch, child: Text(ch, style: const TextStyle(fontSize: 12.5))),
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
      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
      overflow: TextOverflow.ellipsis,
    );
  }
}
