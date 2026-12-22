import 'package:material_ui/material_ui.dart';

import '../models/camera_models.dart';
import '../services/app_l10n.dart';
import '../services/system_checker.dart';
import '../theme/expressive_theme.dart';
import 'expressive_widgets.dart';

/// Material 3 Expressive dialog shown on first launch or from Diagnostics
/// when libgphoto2 dependencies, udev rules, or plugdev permissions are missing.
class OnboardingDialog extends StatefulWidget {
  final SystemCheckResult result;
  final SystemCheckerService checker;
  final Future<SystemCheckResult> Function() onRecheck;
  final Future<void> Function()? onReady;

  const OnboardingDialog({
    super.key,
    required this.result,
    required this.checker,
    required this.onRecheck,
    this.onReady,
  });

  @override
  State<OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<OnboardingDialog> {
  late SystemCheckResult _current;
  bool _running = false;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _current = widget.result;
  }

  @override
  Widget build(BuildContext context) {
    final r = _current;
    return AlertDialog(
      title: Text(AppL10n.t('Verificación de entorno · Canon EOS', 'Environment check · Canon EOS')),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppL10n.t(
                  'Comprobación previa a la sesión USB/PTP (sin ejecutar la app como root):',
                  'Pre-flight USB/PTP check (without running the app as root):',
                ),
                style: TextStyle(color: ExpressivePalette.muted),
              ),
              const SizedBox(height: 14),
              _CheckTile(
                title: 'libgphoto2 y libgphoto2_port',
                detail: r.libgphoto2Detail,
                ok: r.libgphoto2Ok,
              ),
              _CheckTile(
                title: AppL10n.t('Regla udev (Canon USB)', 'udev rule (Canon USB)'),
                detail: r.udevRuleDetail,
                ok: r.udevRuleOk,
              ),
              _CheckTile(
                title: 'Grupo plugdev',
                detail: r.plugdevDetail,
                ok: r.plugdevMember,
              ),
              _CheckTile(
                title: 'Procesos conflictivos gvfs',
                detail: r.conflictingProcesses.isEmpty
                    ? 'Ninguno activo'
                    : 'Activos: ${r.conflictingProcesses.join(', ')}',
                ok: r.conflictingProcesses.isEmpty,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ExpressivePalette.consoleBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ExpressivePalette.outline),
                ),
                child: SelectableText(
                  SystemCheckerService.udevRuleContent,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: ExpressivePalette.okFg,
                  ),
                ),
              ),
              if (_statusMessage.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  _statusMessage,
                  style: TextStyle(fontSize: 12, color: ExpressivePalette.primary),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (r.conflictingProcesses.isNotEmpty)
          TextButton(
            onPressed: _running
                ? null
                : () async {
                    setState(() => _running = true);
                    final (_, msg) = await widget.checker.stopConflictingGvfs();
                    final updated = await widget.onRecheck();
                    if (mounted) {
                      setState(() {
                        _current = updated;
                        _running = false;
                        _statusMessage = msg;
                      });
                    }
                  },
            child: Text(AppL10n.t('Liberar gvfs', 'Release gvfs')),
          ),
        TextButton(
          onPressed: _running ? null : () => Navigator.of(context).pop(),
          child: Text(AppL10n.t('Cerrar', 'Close')),
        ),
        if (r.needsAction)
          FilledButton(
            onPressed: _running
                ? null
                : () async {
                    setState(() {
                      _running = true;
                      _statusMessage = 'Ejecutando reparación con pkexec...';
                    });
                    final (_, msg) = await widget.checker.installUdevAndDepsWithPkexec(current: _current);
                    final updated = await widget.onRecheck();
                    if (mounted) {
                      setState(() {
                        _current = updated;
                        _running = false;
                        _statusMessage = msg;
                      });
                    }
                  },
            child: _running
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(AppL10n.t('Instalar y reparar (pkexec)', 'Install & repair (pkexec)')),
          )
        else
          FilledButton(
            onPressed: _running
                ? null
                : () async {
                    Navigator.of(context).pop();
                    await widget.onReady?.call();
                  },
            child: Text(widget.onReady != null
                ? AppL10n.t('Conectar ahora', 'Connect now')
                : AppL10n.t('Listo', 'Done')),
          ),
      ],
    );
  }
}

class _CheckTile extends StatelessWidget {
  final String title;
  final String detail;
  final bool ok;

  const _CheckTile({
    required this.title,
    required this.detail,
    required this.ok,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ExpressivePalette.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 2),
                Text(detail, style: TextStyle(fontSize: 11.5, color: ExpressivePalette.muted)),
              ],
            ),
          ),
          StatusChip(
            label: ok ? 'OK' : 'Pendiente',
            tone: ok ? ChipTone.ok : ChipTone.warn,
          ),
        ],
      ),
    );
  }
}
