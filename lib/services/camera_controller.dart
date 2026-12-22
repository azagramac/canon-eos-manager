import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../ffi/camera_bridge_ffi.dart';
import '../models/camera_models.dart';
import 'system_checker.dart';

enum CaptureStage { idle, capturing, transferring, saved, error }

class CameraController extends ChangeNotifier {
  final CameraBridgeFfi bridge = CameraBridgeFfi();
  final SystemCheckerService checker = SystemCheckerService();

  bool connected = false;
  bool busy = false;
  bool liveViewActive = false;
  CaptureStage captureStage = CaptureStage.idle;
  String captureStatusText = '';
  String activePort = '—';
  String lastError = '';
  int lastErrorCode = 0;

  CameraIdentity identity = CameraIdentity.empty;
  StorageInfo storage = StorageInfo.empty;
  NtpStatus ntpStatus = NtpStatus.fallback();
  SystemCheckResult? systemCheck;

  ClockSyncMode clockSyncMode = ClockSyncMode.local;
  DateTime cameraClock = DateTime.now();
  DateTime hostClock = DateTime.now();

  int shutterCounter = 0;
  int availableShots = 0;
  int batteryPercent = 0;

  bool autoFocusBusy = false;
  bool bulbActive = false;
  bool uiLocked = false;
  bool viewfinderOn = false;
  String captureTarget = '—';

  Uint8List? liveViewJpeg;
  List<DetectedCamera> detectedCameras = const [];
  List<ConfigNode> configNodes = const [];
  final List<String> ptpLogs = [];

  Timer? _clockTimer;
  bool _lvPaused = false;
  bool _lvLoopRunning = false;
  bool _lvErrorLogged = false;
  bool _pausedGvfsForSession = false;

  String get saveDirectory {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return p.join(home, 'Imágenes', 'CanonEOS');
  }

  Future<void> initialize() async {
    _addLog('Iniciando libcamera_bridge.so (v${bridge.version})...');
    if (bridge.isLoaded) {
      final rc = bridge.init();
      final info = bridge.getGphoto2Info();
      _addLog(
        rc == 0
            ? '[OK] libgphoto2 ${info['libgphoto2_version'] ?? '?'} · port ${info['libgphoto2_port_version'] ?? '?'}'
            : '[AVISO] init() devolvió $rc',
      );
      ntpStatus = bridge.getNtpStatus();
      _addLog(
        ntpStatus.synced
            ? '[NTP] sincronizado · ${ntpStatus.timezone} · offset ${ntpStatus.offsetMs.toStringAsFixed(2)} ms'
            : '[NTP] host sin sincronización activa · ${ntpStatus.timezone}',
      );
    } else {
      _addLog('[MODO VISTA PREVIA] libcamera_bridge.so no cargada (${bridge.loadError ?? 'compila native/'})');
    }

    systemCheck = await checker.runCheck();
    if (systemCheck!.conflictingProcesses.isNotEmpty) {
      _pausedGvfsForSession = true;
      await checker.stopConflictingGvfs();
      systemCheck = await checker.runCheck();
    }
    await scanAndConnect();

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      hostClock = DateTime.now();
      cameraClock = cameraClock.add(const Duration(seconds: 1));
      notifyListeners();
    });
  }

  Future<SystemCheckResult> runSystemCheck() async {
    final result = await checker.runCheck();
    systemCheck = result;
    _addLog(
      result.needsAction
          ? '[DIAG] Se detectaron elementos pendientes de configuración.'
          : '[DIAG] Entorno verificado correctamente.',
    );
    notifyListeners();
    return result;
  }

  Future<void> releaseGvfsAndReconnect() async {
    _addLog('Liberando procesos gvfs-gphoto2...');
    final (_, msg) = await checker.stopConflictingGvfs();
    _addLog(msg);
    await runSystemCheck();
    await scanAndConnect();
  }

  Future<void> scanAndConnect() async {
    if (!bridge.isLoaded) {
      lastError = 'No se pudo cargar libcamera_bridge.so';
      lastErrorCode = -1;
      notifyListeners();
      return;
    }
    busy = true;
    notifyListeners();

    detectedCameras = bridge.listCameras();
    if (detectedCameras.isEmpty) {
      connected = false;
      activePort = '—';
      lastError = 'No se detectó ninguna cámara Canon EOS por USB.';
      lastErrorCode = -105;
      _addLog(lastError);
      busy = false;
      notifyListeners();
      return;
    }

    final target = detectedCameras.firstWhere(
      (c) => c.isCanonEos,
      orElse: () => detectedCameras.first,
    );
    activePort = target.port;
    final rc = bridge.connect(port: target.port);
    if (rc != CameraBridgeFfi.cbOk) {
      final err = bridge.getLastError();
      lastErrorCode = (err['code'] as num?)?.toInt() ?? rc;
      lastError = (err['message'] ?? 'Error al conectar').toString();
      connected = false;
      _addLog('[ERROR $lastErrorCode] $lastError');
    } else {
      connected = true;
      lastError = '';
      lastErrorCode = 0;
      _addLog('[OK] libgphoto2 detectó ${target.model} en ${target.port}');
      await refreshFromCamera();
    }
    busy = false;
    notifyListeners();
  }

  Future<void> refreshFromCamera() async {
    if (!connected || !bridge.isLoaded) return;

    final summary = bridge.getSummary();
    if (summary != null) {
      final storages = summary['storages'] as List<dynamic>? ?? const [];
      if (storages.isNotEmpty) {
        storage = StorageInfo.fromJson(storages.first as Map<String, dynamic>, 0);
      }
      _parseSummaryText((summary['summary_text'] ?? '').toString());
    }

    final tree = bridge.getConfigTree();
    if (tree.isNotEmpty) {
      configNodes = tree;
      _syncDerivedStatusFromTree();
    }
    ntpStatus = bridge.getNtpStatus();
    notifyListeners();
  }

  void _parseSummaryText(String text) {
    if (text.isEmpty) return;
    String captureFormats = identity.captureFormats;
    String displayFormats = identity.displayFormats;
    String vendorExt = identity.vendorExtension;
    final caps = <String>[];

    final lines = text.split('\n');
    for (final raw in lines) {
      final line = raw.trim();
      final lower = line.toLowerCase();
      if (lower.startsWith('formatos de captura:') || lower.startsWith('capture formats:')) {
        captureFormats = line.split(':').skip(1).join(':').trim();
      } else if (lower.startsWith('formatos de pantalla:') || lower.startsWith('display formats:')) {
        displayFormats = line.split(':').skip(1).join(':').trim();
      } else if (lower.contains('extensión proveedor') || lower.contains('vendor extension')) {
        final v = line.split(':').skip(1).join(':').trim();
        if (v.isNotEmpty) vendorExt = v;
      } else if (line.startsWith('Descargar') ||
          line.startsWith('Borrado') ||
          line.startsWith('Carga') ||
          line.startsWith('Captura') ||
          line.startsWith('File ') ||
          line.startsWith('No Image')) {
        caps.add(line);
      }
    }

    identity = CameraIdentity(
      manufacturer: identity.manufacturer,
      model: identity.model,
      version: identity.version,
      serialNumber: identity.serialNumber,
      eosSerialNumber: identity.eosSerialNumber,
      vendorExtension: vendorExt,
      ptpVersion: identity.ptpVersion,
      dpofVersion: identity.dpofVersion,
      captureFormats: captureFormats,
      displayFormats: displayFormats,
      capabilities: caps.isNotEmpty ? caps : identity.capabilities,
    );
  }

  /// Selects a RADIO widget choice regardless of locale
  /// (Spanish under GTK/Flutter or English under CLI tools).
  Future<bool> setConfigChoiceMatching(String path, List<String> keywords) async {
    final node = findNode(path);
    if (node != null && node.choices.isNotEmpty) {
      for (final ch in node.choices) {
        final low = ch.toLowerCase();
        if (keywords.any((k) => low.contains(k.toLowerCase()))) {
          return setConfigString(path, ch);
        }
      }
      _addLog('[AVISO] Ninguna opción de $path coincide con $keywords (opciones: ${node.choices})');
      return false;
    }
    return false;
  }

  /// Locale-independent manual focus step (0=Near 3, 1=Near 1, 2=Far 1, 3=Far 3).
  Future<void> driveManualFocusByIndex(int stepIndex) async {
    final node = findNode('/main/actions/manualfocusdrive');
    final choices = node?.choices ?? const [];
    String? chosen;
    if (choices.length >= 7) {
      // Standard libgphoto2 order: [Near 1, Near 2, Near 3, None, Far 1, Far 2, Far 3]
      // (or localized equivalents).
      const mapIdx = [2, 0, 4, 6];
      chosen = choices[mapIdx[stepIndex.clamp(0, 3)]];
    } else {
      const fallbacks = ['Cercano 3', 'Cercano 1', 'Lejano 1', 'Lejano 3'];
      chosen = fallbacks[stepIndex.clamp(0, 3)];
    }
    await driveManualFocus(chosen);
  }

  void _syncDerivedStatusFromTree() {
    String manufacturer = identity.manufacturer;
    String model = identity.model;
    String version = identity.version;
    String serialNumber = identity.serialNumber;
    String eosSerialNumber = identity.eosSerialNumber;
    String vendorExtension = identity.vendorExtension;
    String ptpVersion = identity.ptpVersion;
    String dpofVersion = identity.dpofVersion;

    for (final node in configNodes) {
      switch (node.path) {
        case '/main/status/manufacturer':
          if (node.displayValue.isNotEmpty) manufacturer = node.displayValue;
          break;
        case '/main/status/cameramodel':
          if (node.displayValue.isNotEmpty) model = node.displayValue;
          break;
        case '/main/status/deviceversion':
          if (node.displayValue.isNotEmpty) version = node.displayValue;
          break;
        case '/main/status/serialnumber':
          if (node.displayValue.isNotEmpty) serialNumber = node.displayValue;
          break;
        case '/main/status/eosserialnumber':
          if (node.displayValue.isNotEmpty) eosSerialNumber = node.displayValue;
          break;
        case '/main/status/vendorextension':
          if (node.displayValue.isNotEmpty) vendorExtension = node.displayValue;
          break;
        case '/main/status/ptpversion':
          if (node.displayValue.isNotEmpty) ptpVersion = node.displayValue;
          break;
        case '/main/status/dpofversion':
          if (node.displayValue.isNotEmpty) dpofVersion = node.displayValue;
          break;
        case '/main/status/shuttercounter':
          shutterCounter = int.tryParse(node.value.toString()) ?? shutterCounter;
          break;
        case '/main/status/availableshots':
          availableShots = int.tryParse(node.value.toString()) ?? availableShots;
          break;
        case '/main/status/batterylevel':
          batteryPercent =
              int.tryParse(node.value.toString().replaceAll(RegExp(r'[^0-9]'), '')) ??
                  batteryPercent;
          break;
        case '/main/settings/capturetarget':
          captureTarget = node.displayValue;
          break;
        case '/main/settings/datetime':
          if (node.value is num) {
            cameraClock = DateTime.fromMillisecondsSinceEpoch((node.value as num).toInt() * 1000);
          }
          break;
      }
    }

    identity = CameraIdentity(
      manufacturer: manufacturer,
      model: model,
      version: version,
      serialNumber: serialNumber,
      eosSerialNumber: eosSerialNumber,
      vendorExtension: vendorExtension,
      ptpVersion: ptpVersion,
      dpofVersion: dpofVersion,
      captureFormats: identity.captureFormats,
      displayFormats: identity.displayFormats,
      capabilities: identity.capabilities,
    );
  }

  ConfigNode? findNode(String path) {
    for (final n in configNodes) {
      if (n.path == path) return n;
    }
    return null;
  }

  Future<bool> setConfigString(String path, String value) async {
    final node = findNode(path);
    if (node != null && node.readonly) {
      _addLog('[RO] Ignorado $path (solo lectura)');
      return false;
    }
    if (connected && bridge.isLoaded) {
      final rc = bridge.setConfigString(path, value);
      if (rc != CameraBridgeFfi.cbOk) {
        final err = bridge.getLastError();
        _addLog('[ERROR $rc] set $path=$value -> ${err['message']}');
        notifyListeners();
        return false;
      }
    }
    _updateLocalNodeValue(path, value);
    _addLog('set-config $path -> $value');
    notifyListeners();
    return true;
  }

  Future<bool> setConfigInt(String path, int value) async {
    final node = findNode(path);
    if (node != null && node.readonly) {
      _addLog('[RO] Ignorado $path (solo lectura)');
      return false;
    }
    if (connected && bridge.isLoaded) {
      final rc = bridge.setConfigInt(path, value);
      if (rc != CameraBridgeFfi.cbOk) {
        final err = bridge.getLastError();
        _addLog('[ERROR $rc] set $path=$value -> ${err['message']}');
        notifyListeners();
        return false;
      }
    }
    _updateLocalNodeValue(path, value);
    _addLog('set-config $path -> $value');
    notifyListeners();
    return true;
  }

  void _updateLocalNodeValue(String path, dynamic value) {
    configNodes = [
      for (final n in configNodes) n.path == path ? n.copyWith(value: value) : n,
    ];
    if (path == '/main/settings/capturetarget') {
      captureTarget = value.toString();
    }
  }

  void setClockSyncMode(ClockSyncMode mode) {
    clockSyncMode = mode;
    notifyListeners();
  }

  Future<void> syncClockNow() async {
    final now = DateTime.now();
    final epoch = now.millisecondsSinceEpoch ~/ 1000;
    if (connected && bridge.isLoaded) {
      final rc = bridge.syncDatetime(clockSyncMode, epochSeconds: epoch);
      if (rc == CameraBridgeFfi.cbOk) {
        cameraClock = clockSyncMode == ClockSyncMode.utc ? now.toUtc() : now;
        _addLog(
          clockSyncMode == ClockSyncMode.utc
              ? '[OK] /main/actions/syncdatetime=1 (modo UTC)'
              : '[OK] /main/settings/datetime=$epoch (hora local directa sin offset manual)',
        );
      } else {
        final err = bridge.getLastError();
        _addLog('[ERROR $rc] Sincronización de reloj: ${err['message']}');
      }
    } else {
      cameraClock = clockSyncMode == ClockSyncMode.utc ? now.toUtc() : now;
      _addLog(
        clockSyncMode == ClockSyncMode.utc
            ? '[SIM] /main/actions/syncdatetime=1 (UTC)'
            : '[SIM] /main/settings/datetime=$epoch (Local)',
      );
    }
    notifyListeners();
  }

  Future<void> triggerAutofocus() async {
    if (autoFocusBusy || busy) return;
    autoFocusBusy = true;
    _lvPaused = true;
    notifyListeners();
    try {
      if (connected && bridge.isLoaded) {
        final rcOn = bridge.setConfigInt('/main/actions/autofocusdrive', 1);
        if (rcOn == CameraBridgeFfi.cbOk) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          bridge.setConfigInt('/main/actions/autofocusdrive', 0);
          _addLog(
            liveViewActive
                ? '[OK] autofocusdrive=1→0 (usa <<< < > >>> para enfocar en Live View)'
                : '[OK] autofocusdrive=1→0',
          );
        } else {
          final err = bridge.getLastError();
          _addLog('[ERROR $rcOn] autofocusdrive: ${err['message']}');
        }
      } else {
        _addLog('[AVISO] Cámara no conectada para autofocus.');
      }
    } finally {
      _lvPaused = false;
      autoFocusBusy = false;
      notifyListeners();
    }
  }

  Future<void> driveManualFocus(String step) async {
    _lvPaused = true;
    try {
      if (connected && bridge.isLoaded) {
        final rc = bridge.driveManualFocus(step);
        if (rc == CameraBridgeFfi.cbOk) {
          _addLog('[OK] manualfocusdrive="$step"');
        } else {
          final err = bridge.getLastError();
          _addLog('[ERROR $rc] manualfocusdrive: ${err['message']}');
        }
      } else {
        _addLog('[AVISO] Cámara no conectada para enfoque manual.');
      }
    } finally {
      _lvPaused = false;
      notifyListeners();
    }
  }

  Future<void> captureImage() async {
    if (busy) {
      _addLog('[AVISO] Hay otra operación PTP en curso.');
      return;
    }
    if (!connected || !bridge.isLoaded) {
      _addLog('[AVISO] Conecta la cámara antes de disparar.');
      return;
    }

    final wasLiveView = liveViewActive;
    final downloadToPc = captureTarget.toLowerCase().contains('ram');
    final targetDir = saveDirectory;

    busy = true;
    _lvPaused = true;
    captureStage = CaptureStage.capturing;
    captureStatusText = 'Disparando…';
    notifyListeners();

    try {
      // Phase 1 (red LED): trigger shutter off the UI thread to keep UI responsive.
      final shot = await Isolate.run(() {
        final b = CameraBridgeFfi();
        return b.captureOnly();
      });

      if (shot == null) {
        final err = bridge.getLastError();
        captureStage = CaptureStage.error;
        captureStatusText = (err['message'] ?? 'Error al disparar').toString();
        _addLog('[ERROR] capture: $captureStatusText');
        return;
      }

      final folder = (shot['folder'] ?? '').toString();
      final name = (shot['name'] ?? '').toString();
      shutterCounter++;
      availableShots = (availableShots - 1).clamp(0, 999999);

      if (downloadToPc) {
        // Phase 2 (orange LED): download from camera RAM to PC off the UI thread.
        captureStage = CaptureStage.transferring;
        captureStatusText = 'Copiando de RAM a PC ($name)…';
        notifyListeners();

        final dl = await Isolate.run(() {
          final b = CameraBridgeFfi();
          return b.downloadFile(
            folder: folder,
            name: name,
            saveDir: targetDir,
            keepOnCamera: false,
          );
        });

        if (dl == null) {
          final err = bridge.getLastError();
          captureStage = CaptureStage.error;
          captureStatusText = 'Error al copiar $name';
          _addLog('[ERROR] download: ${err['message']}');
          return;
        }

        final savedPath = (dl['local_path'] ?? '').toString();
        captureStage = CaptureStage.saved;
        captureStatusText = 'En PC: $name';
        _addLog('[OK] Foto guardada en $savedPath (shuttercounter=$shutterCounter)');
      } else {
        captureStage = CaptureStage.saved;
        captureStatusText = 'En tarjeta SD: $name';
        _addLog('[OK] Foto guardada en tarjeta: $name (shuttercounter=$shutterCounter)');
      }

      // Let libgphoto2 reactivate Live View natively on the next capturePreview
      // without manually overriding output/evfmode/viewfinder.
      if (wasLiveView && liveViewActive) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    } finally {
      _lvPaused = false;
      busy = false;
      notifyListeners();
    }
  }

  void _releaseLiveViewHardware() {
    if (connected && bridge.isLoaded && viewfinderOn) {
      viewfinderOn = false;
      Isolate.run(() {
        final b = CameraBridgeFfi();
        b.setConfigInt('/main/actions/viewfinder', 0);
        b.setConfigString('/main/settings/output', 'TFT');
      });
    }
  }

  static const Set<String> _modesWithoutLiveView = {
    'Green',
    'Auto',
    'Portrait',
    'Landscape',
    'Closeup',
    'Sports',
    'Night Portrait',
    'Flash Off',
  };

  /// Returns the incompatible mode name if Live View is not allowed,
  /// or `null` when the dial is in a compatible mode (`P`, `TV`, `AV`, `Manual`, `A_DEP`).
  String? getUnsupportedLiveViewMode() {
    if (!connected || !bridge.isLoaded) return null;
    final modeNode = bridge.getConfigValue('/main/capturesettings/autoexposuremode');
    final currentMode = modeNode?.displayValue ?? '';
    if (_modesWithoutLiveView.contains(currentMode)) {
      return currentMode;
    }
    return null;
  }

  Future<void> toggleLiveView() async {
    if (!connected || !bridge.isLoaded) {
      _addLog('[AVISO] Conecta la cámara antes de iniciar Live View.');
      notifyListeners();
      return;
    }

    liveViewActive = !liveViewActive;
    _lvErrorLogged = false;
    notifyListeners();

    if (liveViewActive) {
      final badMode = getUnsupportedLiveViewMode();
      if (badMode != null) {
        liveViewActive = false;
        _addLog(
          '[LV] Live View no disponible en modo "$badMode". Gira el dial físico a P, TV, AV, M o A_DEP.',
        );
        notifyListeners();
        return;
      }

      final modeNode = bridge.getConfigValue('/main/capturesettings/autoexposuremode');
      final currentMode = modeNode?.displayValue ?? '';
      // Let libgphoto2 manage the mirror/EVF state internally
      // (matches `gphoto2 --capture-preview` and avoids PTP 0xa102).
      _addLog('[LV] Live View iniciado (modo=$currentMode, gestión nativa libgphoto2)');
      _startLiveViewLoop();
    } else {
      _addLog('[LV] Live View detenido');
      liveViewJpeg = null;
      viewfinderOn = false;
    }
    notifyListeners();
  }

  Future<void> _startLiveViewLoop() async {
    if (_lvLoopRunning) return;
    _lvLoopRunning = true;
    int consecutiveFailures = 0;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      while (liveViewActive && connected && bridge.isLoaded) {
        if (!_lvPaused && !busy) {
          final frame = await Isolate.run(() {
            final b = CameraBridgeFfi();
            return b.capturePreview();
          });
          if (frame != null && frame.isNotEmpty) {
            liveViewJpeg = frame;
            consecutiveFailures = 0;
            _lvErrorLogged = false;
            notifyListeners();
          } else {
            consecutiveFailures++;
            if (consecutiveFailures >= 5) {
              if (!_lvErrorLogged) {
                _lvErrorLogged = true;
                final err = bridge.getLastError();
                _addLog('[LV DETENIDO] Error consecutivo (${err['message']}). Cámara liberada.');
              }
              liveViewActive = false;
              liveViewJpeg = null;
              _releaseLiveViewHardware();
              notifyListeners();
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 250));
            continue;
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }
    } finally {
      _lvLoopRunning = false;
    }
  }

  void toggleQuick(String key) {
    switch (key) {
      case 'bulb':
        bulbActive = !bulbActive;
        setConfigInt('/main/actions/bulb', bulbActive ? 1 : 0);
        break;
      case 'uilock':
        uiLocked = !uiLocked;
        setConfigInt('/main/actions/uilock', uiLocked ? 1 : 0);
        break;
      case 'viewfinder':
        viewfinderOn = !viewfinderOn;
        setConfigInt('/main/actions/viewfinder', viewfinderOn ? 1 : 0);
        break;
    }
    notifyListeners();
  }

  static const String verboseLogPath = '/tmp/canon_eos_manager.log';

  void _addLog(String line) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final ms = now.millisecond.toString().padLeft(3, '0');
    final entry = '[$hh:$mm:$ss] $line';
    ptpLogs.add(entry);
    if (ptpLogs.length > 200) {
      ptpLogs.removeAt(0);
    }
    try {
      File(verboseLogPath).writeAsStringSync(
        '[$hh:$mm:$ss.$ms] $line\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    liveViewActive = false;
    liveViewJpeg = null;
    _releaseLiveViewHardware();
    bridge.shutdown();
    if (_pausedGvfsForSession) {
      checker.restoreGvfsService();
    }
    super.dispose();
  }
}
