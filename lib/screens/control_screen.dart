import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../services/camera_controller.dart';
import '../theme/expressive_theme.dart';
import '../widgets/expressive_widgets.dart';

class ControlScreen extends StatefulWidget {
  final CameraController controller;

  const ControlScreen({super.key, required this.controller});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  bool _showGrid = false;
  bool _showHist = false;
  bool _zoom5x = false;
  String _size = 'L';
  String _quality = 'Fina';

  Future<void> _onToggleLiveViewPressed() async {
    final c = widget.controller;
    if (!c.liveViewActive) {
      final badMode = c.getUnsupportedLiveViewMode();
      if (badMode != null && mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: Icon(Icons.warning_amber_rounded, color: ExpressivePalette.warnFg, size: 32),
            title: Text(AppL10n.t(
              'Modo "$badMode" incompatible con Live View',
              'Mode "$badMode" does not support Live View',
            )),
            content: Text(
              AppL10n.t(
                'En esta cámara Canon EOS, Live View está deshabilitado en los modos automáticos de Zona Básica.\n\n'
                'Gira el dial físico superior de la cámara a P, TV, AV, M o A_DEP y vuelve a intentarlo.',
                'On this Canon EOS camera, Live View is disabled in Basic Zone automatic modes.\n\n'
                'Turn the top mode dial to P, TV, AV, M or A_DEP and try again.',
              ),
              style: TextStyle(color: ExpressivePalette.muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(AppL10n.t('Cerrar', 'Close')),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _onToggleLiveViewPressed();
                },
                child: Text(AppL10n.t('Reintentar', 'Retry')),
              ),
            ],
          ),
        );
        return;
      }
    }
    c.toggleLiveView();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final focusMode = c.connected ? (c.findNode('/main/capturesettings/focusmode')?.displayValue ?? '—') : '—';
    final driveMode = c.connected ? (c.findNode('/main/capturesettings/drivemode')?.displayValue ?? '—') : '—';
    final aeMode = c.connected ? (c.findNode('/main/capturesettings/autoexposuremode')?.displayValue ?? '—') : '—';
    final shutter = c.connected ? (c.findNode('/main/capturesettings/shutterspeed')?.displayValue ?? '—') : '—';
    final aperture = c.connected ? (c.findNode('/main/capturesettings/aperture')?.displayValue ?? '—') : '—';
    final iso = c.connected ? (c.findNode('/main/imgsettings/iso')?.displayValue ?? '—') : '—';
    final ev = c.connected ? (c.findNode('/main/capturesettings/exposurecompensation')?.displayValue ?? '—') : '—';
    final reportedLens = c.connected ? (c.findNode('/main/status/lensname')?.displayValue ?? '').trim() : '';
    final liveViewChipLabel = reportedLens.isNotEmpty && reportedLens != '-' ? 'Live View · $reportedLens' : 'Live View';

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Columna principal: header + visor Live View + dial row
          Expanded(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: ExpressivePalette.panel,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Wrap(
                    alignment: c.connected ? WrapAlignment.spaceBetween : WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      if (c.connected)
                        Text(
                          c.identity.model,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: c.connected ? _onToggleLiveViewPressed : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: c.liveViewActive
                                  ? ExpressivePalette.primary
                                  : ExpressivePalette.primaryContainer,
                              foregroundColor: c.liveViewActive
                                  ? ExpressivePalette.onPrimary
                                  : ExpressivePalette.onPrimaryContainer,
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            icon: Icon(
                              c.liveViewActive ? Icons.videocam_off : Icons.videocam,
                              size: 16,
                            ),
                            label: Text(c.liveViewActive
                                ? AppL10n.t('Detener LV', 'Stop LV')
                                : 'Live View'),
                          ),
                          StatusChip(
                            label: c.connected
                                ? AppL10n.t('Conectada', 'Connected')
                                : AppL10n.t('Desconectada', 'Disconnected'),
                            tone: c.connected ? ChipTone.ok : ChipTone.error,
                          ),
                          StatusChip(
                            label: c.connected
                                ? '${AppL10n.t('Batería', 'Battery')} ${c.batteryPercent} %'
                                : '${AppL10n.t('Batería', 'Battery')} —',
                            tone: !c.connected
                                ? ChipTone.neutral
                                : c.batteryPercent <= 20
                                    ? ChipTone.error
                                    : c.batteryPercent < 75
                                        ? ChipTone.warn
                                        : ChipTone.ok,
                          ),
                          StatusChip(
                            label: c.connected
                                ? '${c.shutterCounter} · FW ${c.identity.version}'
                                : '— · FW —',
                            mono: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Panel Live View
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ExpressivePalette.panel,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AnimatedScale(
                            duration: const Duration(milliseconds: 180),
                            scale: _zoom5x ? 2.1 : 1.0,
                            child: c.liveViewJpeg != null
                                ? Image.memory(
                                    c.liveViewJpeg!,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                  )
                                : const _LiveViewPlaceholder(),
                          ),
                          if (_showGrid) const _RuleOfThirdsGrid(),
                          Center(
                            child: Container(
                              width: 82,
                              height: 76,
                              decoration: BoxDecoration(
                                border: Border.all(color: ExpressivePalette.primary, width: 2.5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 12,
                            left: 12,
                            right: 12,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                StatusChip(label: liveViewChipLabel, tone: ChipTone.accent),
                                StatusChip(
                                  label: (aeMode == 'Auto' || aeMode == 'Green')
                                      ? 'Gira el dial a P/TV/AV/M para Live View'
                                      : 'Modo $aeMode',
                                  tone: (aeMode == 'Auto' || aeMode == 'Green')
                                      ? ChipTone.warn
                                      : ChipTone.ok,
                                ),
                              ],
                            ),
                          ),
                          if (_showHist)
                            Positioned(
                              left: 12,
                              bottom: 70,
                              child: _HistogramOverlay(jpegBytes: c.liveViewJpeg),
                            ),
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: Row(
                              children: [
                                _OverlayToggle(
                                  label: AppL10n.t('Rejilla', 'Grid'),
                                  active: _showGrid,
                                  onTap: () => setState(() => _showGrid = !_showGrid),
                                ),
                                const SizedBox(width: 8),
                                _OverlayToggle(
                                  label: AppL10n.t('Histograma', 'Histogram'),
                                  active: _showHist,
                                  onTap: () => setState(() => _showHist = !_showHist),
                                ),
                                const SizedBox(width: 8),
                                _OverlayToggle(
                                  label: 'Zoom 5×',
                                  active: _zoom5x,
                                  onTap: () => setState(() => _zoom5x = !_zoom5x),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Bottom dial readout row
                Row(
                  children: [
                    Expanded(child: _DialCard(label: 'Modo (dial)', value: aeMode, featured: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _DialCard(label: 'Velocidad', value: '$shutter · fija')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DialCard(
                        label: 'Apertura',
                        value: aperture.toLowerCase().contains('autoimpl') ? 'Auto' : aperture,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _DialCard(label: 'ISO', value: iso)),
                    const SizedBox(width: 10),
                    Expanded(child: _DialCard(label: 'Exposición', value: '$ev EV')),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),

          // Inspector lateral derecho (320px)
          Container(
            width: 320,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ExpressivePalette.panel,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _InspectorSection(
                          title: 'Formato (Canon OEM)',
                          child: Column(
                            children: [
                              ConnectedButtonGroup(
                                options: const ['L', 'M', 'S'],
                                selected: _size,
                                onSelected: (val) {
                                  setState(() => _size = val);
                                  final szEn = switch (val) {
                                    'M' => 'medium',
                                    'S' => 'small',
                                    _ => 'large',
                                  };
                                  final szEs = switch (val) {
                                    'M' => 'mediano',
                                    'S' => 'pequeño',
                                    _ => 'grande',
                                  };
                                  final qKey = _quality == 'Normal' ? ['normal', 'común'] : ['fine', 'fino'];
                                  c.setConfigChoiceMatching(
                                    '/main/imgsettings/imageformat',
                                    [szEn, szEs, ...qKey],
                                  );
                                },
                              ),
                              const SizedBox(height: 6),
                              ConnectedButtonGroup(
                                options: const ['Fina', 'Normal'],
                                selected: _quality,
                                onSelected: (val) {
                                  setState(() => _quality = val);
                                  final szEn = switch (_size) {
                                    'M' => 'medium',
                                    'S' => 'small',
                                    _ => 'large',
                                  };
                                  final szEs = switch (_size) {
                                    'M' => 'mediano',
                                    'S' => 'pequeño',
                                    _ => 'grande',
                                  };
                                  final qKey = val == 'Normal' ? ['normal', 'común'] : ['fine', 'fino'];
                                  c.setConfigChoiceMatching(
                                    '/main/imgsettings/imageformat',
                                    [szEn, szEs, ...qKey],
                                  );
                                },
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'L/M/S: resolución · Fina (◢) baja compresión · Normal (▮) mayor compresión.',
                                style: TextStyle(fontSize: 10.5, color: ExpressivePalette.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _InspectorSection(
                          title: 'Enfoque',
                          child: ConnectedButtonGroup(
                            options: const ['Un Disparo', 'AI Focus', 'AI Servo'],
                            selected: switch (focusMode) {
                              'One Shot' || 'Un Disparo' => 'Un Disparo',
                              'AI Focus' => 'AI Focus',
                              'AI Servo' => 'AI Servo',
                              _ => focusMode,
                            },
                            onSelected: (val) => c.setConfigChoiceMatching(
                              '/main/capturesettings/focusmode',
                              switch (val) {
                                'Un Disparo' => ['one shot', 'disparo'],
                                'AI Focus' => ['ai focus'],
                                _ => ['ai servo'],
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _InspectorSection(
                          title: 'Avance',
                          child: ConnectedButtonGroup(
                            options: const ['Única', 'Temp. 10 s', 'Continuo'],
                            selected: switch (driveMode) {
                              'Timer 10 sec' || 'Temporizador 10 sg' => 'Temp. 10 s',
                              'Continuous' || 'Continuous timer' || 'Continuo' => 'Continuo',
                              _ => 'Única',
                            },
                            onSelected: (val) => c.setConfigChoiceMatching(
                              '/main/capturesettings/drivemode',
                              switch (val) {
                                'Temp. 10 s' => ['10'],
                                'Continuo' => ['continu'],
                                _ => ['single', 'única', 'unica'],
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const _InspectorSection(
                          title: 'Balance de blancos',
                          child: ConnectedButtonGroup(
                            options: ['Automático'],
                            selected: 'Automático',
                            enabled: false,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _InspectorSection(
                          title: AppL10n.t('Enfoque manual', 'Manual focus'),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(AppL10n.t('Cerca', 'Near'), style: TextStyle(fontSize: 11, color: ExpressivePalette.muted)),
                                  Text(AppL10n.t('Lejos', 'Far'), style: TextStyle(fontSize: 11, color: ExpressivePalette.muted)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  for (final (label, tip, idx) in [
                                    ('<<<', AppL10n.t('Cerca (3)', 'Near (3)'), 0),
                                    ('<', AppL10n.t('Cerca (1)', 'Near (1)'), 1),
                                    ('>', AppL10n.t('Lejos (1)', 'Far (1)'), 2),
                                    ('>>>', AppL10n.t('Lejos (3)', 'Far (3)'), 3),
                                  ]) ...[
                                    if (idx > 0) const SizedBox(width: 6),
                                    Expanded(
                                      child: Tooltip(
                                        message: tip,
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 44),
                                            padding: EdgeInsets.zero,
                                            backgroundColor: ExpressivePalette.button,
                                            side: BorderSide.none,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                          ),
                                          onPressed: () => c.driveManualFocusByIndex(idx),
                                          child: Text(
                                            label,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _InspectorSection(
                          title: 'Destino',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ConnectedButtonGroup(
                                options: const ['RAM → PC', 'Tarjeta'],
                                selected: c.captureTarget.contains('RAM') ? 'RAM → PC' : 'Tarjeta',
                                onSelected: (val) => c.setConfigChoiceMatching(
                                  '/main/settings/capturetarget',
                                  val == 'Tarjeta'
                                      ? ['card', 'tarjeta']
                                      : ['ram'],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Guardar en: ${c.saveDirectory}',
                                style: TextStyle(fontSize: 11, color: ExpressivePalette.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _CaptureLedPill(
                  stage: c.captureStage,
                  text: c.captureStatusText,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 72,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: ExpressivePalette.primary,
                      foregroundColor: ExpressivePalette.onPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    onPressed: c.busy ? null : c.captureImage,
                    child: Text(
                      c.busy
                          ? AppL10n.t('Procesando…', 'Processing…')
                          : AppL10n.t('Disparar', 'Shoot'),
                      style: TextStyle(
                        color: ExpressivePalette.onPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _LiveViewPlaceholder extends StatelessWidget {
  const _LiveViewPlaceholder();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _MountainScenePainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _MountainScenePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Night sky gradient placeholder
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF475776), Color(0xFF3E4C67)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Warm moon/sun in upper-right corner
    final moonPaint = Paint()..color = const Color(0xFFFFD9A0);
    canvas.drawCircle(Offset(w * 0.72, h * 0.22), h * 0.058, moonPaint);

    // Far left mountain ridge
    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.28, h * 0.42, w * 0.66, h * 0.74)
      ..lineTo(w, h * 0.85)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = const Color(0xFF2B3E44));

    // Near right mountain ridge
    final frontHill = Path()
      ..moveTo(w * 0.16, h)
      ..quadraticBezierTo(w * 0.56, h * 0.48, w, h * 0.70)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = const Color(0xFF1A282D));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RuleOfThirdsGrid extends StatelessWidget {
  const _RuleOfThirdsGrid();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int r = 0; r < 3; r++)
          Expanded(
            child: Row(
              children: [
                for (int c = 0; c < 3; c++)
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white24, width: 0.6),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HistogramOverlay extends StatefulWidget {
  final Uint8List? jpegBytes;

  const _HistogramOverlay({required this.jpegBytes});

  @override
  State<_HistogramOverlay> createState() => _HistogramOverlayState();
}

class _HistogramOverlayState extends State<_HistogramOverlay> {
  static const int _bins = 32;
  List<double> _normalized = List<double>.filled(_bins, 0.0);
  Uint8List? _lastBytes;
  bool _computing = false;

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void didUpdateWidget(covariant _HistogramOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.jpegBytes, _lastBytes)) {
      _recompute();
    }
  }

  Future<void> _recompute() async {
    final bytes = widget.jpegBytes;
    if (bytes == null || bytes.isEmpty || _computing) return;
    _computing = true;
    _lastBytes = bytes;
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 96);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      img.dispose();
      codec.dispose();
      if (byteData == null) return;

      final counts = List<int>.filled(_bins, 0);
      final data = byteData.buffer.asUint8List();
      for (int i = 0; i + 3 < data.length; i += 4) {
        final luma = (0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]).clamp(0, 255);
        final bin = (luma * _bins ~/ 256).clamp(0, _bins - 1);
        counts[bin]++;
      }
      final maxCount = counts.reduce((a, b) => a > b ? a : b);
      if (maxCount > 0 && mounted) {
        setState(() {
          _normalized = [for (final c in counts) c / maxCount];
        });
      }
    } catch (_) {
      // Ignorar frames incompletos o corruptos.
    } finally {
      _computing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasData = widget.jpegBytes != null && _normalized.any((v) => v > 0);
    return Container(
      width: 164,
      height: 64,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: ExpressivePalette.background.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ExpressivePalette.outline),
      ),
      child: hasData
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final v in _normalized)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 0.5),
                      height: (v * 48).clamp(1.5, 48.0),
                      decoration: BoxDecoration(
                        color: ExpressivePalette.primary.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  ),
              ],
            )
          : Center(
              child: Text(
                'Sin señal LV',
                style: TextStyle(fontSize: 10.5, color: ExpressivePalette.muted),
              ),
            ),
    );
  }
}

class _OverlayToggle extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _OverlayToggle({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active
          ? ExpressivePalette.primaryContainer
          : ExpressivePalette.panel.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: active ? ExpressivePalette.onPrimaryContainer : ExpressivePalette.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _DialCard extends StatelessWidget {
  final String label;
  final String value;
  final bool featured;

  const _DialCard({required this.label, required this.value, this.featured = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: featured ? ExpressivePalette.primaryContainer : ExpressivePalette.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: ExpressivePalette.muted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: featured ? ExpressivePalette.onPrimaryContainer : ExpressivePalette.text,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CaptureLedPill extends StatelessWidget {
  final CaptureStage stage;
  final String text;

  const _CaptureLedPill({required this.stage, required this.text});

  @override
  Widget build(BuildContext context) {
    final (dotColor, bgColor, fgColor, label) = switch (stage) {
      CaptureStage.capturing => (
          const Color(0xFFFF5252),
          ExpressivePalette.errBg,
          ExpressivePalette.errFg,
          text.isNotEmpty ? text : 'Disparando…',
        ),
      CaptureStage.transferring => (
          const Color(0xFFFFA726),
          ExpressivePalette.warnBg,
          ExpressivePalette.warnFg,
          text.isNotEmpty ? text : 'Copiando de RAM a PC…',
        ),
      CaptureStage.saved => (
          const Color(0xFF4ADE80),
          ExpressivePalette.okBg,
          ExpressivePalette.okFg,
          text.isNotEmpty ? text : 'Foto disponible en PC',
        ),
      CaptureStage.error => (
          const Color(0xFFFF5252),
          ExpressivePalette.errBg,
          ExpressivePalette.errFg,
          text.isNotEmpty ? text : 'Error en captura',
        ),
      CaptureStage.idle => (
          ExpressivePalette.outline,
          ExpressivePalette.card,
          ExpressivePalette.muted,
          'Lista para disparar',
        ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: stage == CaptureStage.idle
                  ? null
                  : [BoxShadow(color: dotColor.withValues(alpha: 0.7), blurRadius: 8)],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fgColor, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectorSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _InspectorSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ExpressivePalette.muted)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
