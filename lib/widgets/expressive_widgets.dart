import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../theme/expressive_theme.dart';

enum ChipTone { neutral, ok, warn, accent, error }

class StatusChip extends StatelessWidget {
  final String label;
  final ChipTone tone;
  final bool mono;

  const StatusChip({
    super.key,
    required this.label,
    this.tone = ChipTone.neutral,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      ChipTone.ok => (ExpressivePalette.okBg, ExpressivePalette.okFg, Colors.transparent),
      ChipTone.warn => (ExpressivePalette.warnBg, ExpressivePalette.warnFg, Colors.transparent),
      ChipTone.accent => (ExpressivePalette.featured, ExpressivePalette.primary, Colors.transparent),
      ChipTone.error => (ExpressivePalette.errBg, ExpressivePalette.errFg, Colors.transparent),
      ChipTone.neutral => (
          ExpressivePalette.card,
          ExpressivePalette.text,
          ExpressivePalette.outline,
        ),
    };

    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFamily: mono ? 'monospace' : null,
        ),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final Color? valueColor;
  final Color? backgroundColor;

  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.subtitle,
    this.valueColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      constraints: const BoxConstraints(minHeight: 108),
      decoration: BoxDecoration(
        color: backgroundColor ?? ExpressivePalette.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: ExpressivePalette.muted)),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: valueColor ?? ExpressivePalette.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11.5, color: ExpressivePalette.muted),
          ),
        ],
      ),
    );
  }
}

/// Battery KPI card with color thresholds and blink below 15%.
class BatteryKpiCard extends StatefulWidget {
  final int percent;
  final bool connected;

  const BatteryKpiCard({
    super.key,
    required this.percent,
    required this.connected,
  });

  @override
  State<BatteryKpiCard> createState() => _BatteryKpiCardState();
}

class _BatteryKpiCardState extends State<BatteryKpiCard> with SingleTickerProviderStateMixin {
  late final AnimationController _blinkController;

  @override
  void initState() {
    super.initState();
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _syncBlink();
  }

  @override
  void didUpdateWidget(covariant BatteryKpiCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBlink();
  }

  void _syncBlink() {
    final shouldBlink = widget.connected && widget.percent < 15;
    if (shouldBlink && !_blinkController.isAnimating) {
      _blinkController.repeat(reverse: true);
    } else if (!shouldBlink && _blinkController.isAnimating) {
      _blinkController.stop();
      _blinkController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _blinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final (valueColor, subtitle) = !widget.connected
        ? (ExpressivePalette.muted, AppL10n.t('Sin conexión', 'Disconnected'))
        : widget.percent < 15
            ? (ExpressivePalette.errFg, AppL10n.t('Batería crítica', 'Critical battery'))
            : widget.percent <= 20
                ? (ExpressivePalette.errFg, AppL10n.t('Batería baja', 'Low battery'))
                : widget.percent < 75
                    ? (
                        isLight ? const Color(0xFFD97706) : const Color(0xFFFFA726),
                        AppL10n.t('Nivel medio', 'Medium level'),
                      )
                    : (ExpressivePalette.okFg, AppL10n.t('Carga completa', 'Full charge'));

    final card = KpiCard(
      label: AppL10n.t('Batería', 'Battery'),
      value: widget.connected ? '${widget.percent} %' : '—',
      subtitle: subtitle,
      valueColor: valueColor,
    );

    if (!widget.connected || widget.percent >= 15) return card;

    return AnimatedBuilder(
      animation: _blinkController,
      builder: (_, child) => Opacity(
        opacity: 0.35 + (0.65 * _blinkController.value),
        child: child,
      ),
      child: card,
    );
  }
}

class ConnectedButtonGroup extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String>? onSelected;
  final bool enabled;

  const ConnectedButtonGroup({
    super.key,
    required this.options,
    required this.selected,
    this.onSelected,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: _ConnectedButton(
              label: options[i],
              active: options[i] == selected,
              enabled: enabled && onSelected != null,
              onTap: () => onSelected?.call(options[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _ConnectedButton extends StatelessWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  const _ConnectedButton({
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = active ? 24.0 : 10.0;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: active ? ExpressivePalette.primary : ExpressivePalette.button,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? ExpressivePalette.onPrimary : ExpressivePalette.text,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
