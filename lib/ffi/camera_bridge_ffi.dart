import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import '../models/camera_models.dart';

final class _CbByteBuffer extends ffi.Struct {
  external ffi.Pointer<ffi.Uint8> data;

  @ffi.Size()
  external int size;
}

typedef _CbVersionNative = ffi.Pointer<Utf8> Function();
typedef _CbVersionDart = ffi.Pointer<Utf8> Function();

typedef _CbInitNative = ffi.Int32 Function();
typedef _CbInitDart = int Function();

typedef _CbShutdownNative = ffi.Void Function();
typedef _CbShutdownDart = void Function();

typedef _CbGetLastErrorCodeNative = ffi.Int32 Function();
typedef _CbGetLastErrorCodeDart = int Function();

typedef _CbGetJsonNative = ffi.Pointer<Utf8> Function();
typedef _CbGetJsonDart = ffi.Pointer<Utf8> Function();

typedef _CbGetJsonByPathNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _CbGetJsonByPathDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _CbFreeStringNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _CbFreeStringDart = void Function(ffi.Pointer<Utf8>);

typedef _CbFreeBytesNative = ffi.Void Function(_CbByteBuffer);
typedef _CbFreeBytesDart = void Function(_CbByteBuffer);

typedef _CbConnectNative = ffi.Int32 Function(ffi.Pointer<Utf8>);
typedef _CbConnectDart = int Function(ffi.Pointer<Utf8>);

typedef _CbSetConfigStringNative = ffi.Int32 Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);
typedef _CbSetConfigStringDart = int Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _CbSetConfigIntNative = ffi.Int32 Function(ffi.Pointer<Utf8>, ffi.Int64);
typedef _CbSetConfigIntDart = int Function(ffi.Pointer<Utf8>, int);

typedef _CbSyncDatetimeNative = ffi.Int32 Function(ffi.Int32, ffi.Int64);
typedef _CbSyncDatetimeDart = int Function(int, int);

typedef _CbCapturePreviewNative = ffi.Int32 Function(ffi.Pointer<_CbByteBuffer>);
typedef _CbCapturePreviewDart = int Function(ffi.Pointer<_CbByteBuffer>);

typedef _CbCaptureImageNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, ffi.Int32);
typedef _CbCaptureImageDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, int);

typedef _CbDownloadFileNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Int32,
);
typedef _CbDownloadFileDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  int,
);

typedef _CbDriveMfNative = ffi.Int32 Function(ffi.Pointer<Utf8>);
typedef _CbDriveMfDart = int Function(ffi.Pointer<Utf8>);

/// Enlace `dart:ffi` hacia `libcamera_bridge.so` (C ABI sobre `libgphoto2`).
class CameraBridgeFfi {
  static const int cbOk = 0;
  static const int errUsbClaim = -53;
  static const int timeModeLocal = 0;
  static const int timeModeUtc = 1;

  late final ffi.DynamicLibrary _lib;
  bool _loaded = false;
  String? loadError;

  late final _CbVersionDart _version;
  late final _CbInitDart _init;
  late final _CbShutdownDart _shutdown;
  late final _CbGetLastErrorCodeDart _lastErrorCode;
  late final _CbGetJsonDart _lastErrorJson;
  late final _CbFreeStringDart _freeString;
  late final _CbFreeBytesDart _freeBytes;
  late final _CbGetJsonDart _listCamerasJson;
  late final _CbConnectDart _connect;
  late final _CbInitDart _disconnect;
  late final _CbInitDart _isConnected;
  late final _CbGetJsonDart _getSummaryJson;
  late final _CbGetJsonDart _getConfigTreeJson;
  late final _CbGetJsonByPathDart _getConfigValueJson;
  late final _CbSetConfigStringDart _setConfigString;
  late final _CbSetConfigIntDart _setConfigInt;
  late final _CbGetJsonDart _getNtpStatusJson;
  late final _CbSyncDatetimeDart _syncDatetime;
  late final _CbCapturePreviewDart _capturePreview;
  late final _CbCaptureImageDart _captureImageJson;
  late final _CbGetJsonDart _captureOnlyJson;
  late final _CbDownloadFileDart _downloadFileJson;
  late final _CbInitDart _triggerAutofocus;
  late final _CbDriveMfDart _driveManualFocus;
  late final _CbGetJsonDart _getGphoto2InfoJson;

  bool get isLoaded => _loaded;

  CameraBridgeFfi() {
    _tryLoad();
  }

  void _tryLoad() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final candidates = <String>[
      p.join(exeDir, 'lib', 'libcamera_bridge.so'),
      p.join(exeDir, 'libcamera_bridge.so'),
      p.join(Directory.current.path, 'native', 'build', 'libcamera_bridge.so'),
      'libcamera_bridge.so',
    ];

    for (final path in candidates) {
      try {
        if (path != 'libcamera_bridge.so' && !File(path).existsSync()) continue;
        _lib = ffi.DynamicLibrary.open(path);
        _bindSymbols();
        _loaded = true;
        loadError = null;
        return;
      } catch (e) {
        loadError = e.toString();
      }
    }
    _loaded = false;
  }

  void _bindSymbols() {
    _version = _lib.lookupFunction<_CbVersionNative, _CbVersionDart>('cb_version');
    _init = _lib.lookupFunction<_CbInitNative, _CbInitDart>('cb_init');
    _shutdown = _lib.lookupFunction<_CbShutdownNative, _CbShutdownDart>('cb_shutdown');
    _lastErrorCode =
        _lib.lookupFunction<_CbGetLastErrorCodeNative, _CbGetLastErrorCodeDart>('cb_get_last_error_code');
    _lastErrorJson = _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_get_last_error_json');
    _freeString = _lib.lookupFunction<_CbFreeStringNative, _CbFreeStringDart>('cb_free_string');
    _freeBytes = _lib.lookupFunction<_CbFreeBytesNative, _CbFreeBytesDart>('cb_free_bytes');
    _listCamerasJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_list_cameras_json');
    _connect = _lib.lookupFunction<_CbConnectNative, _CbConnectDart>('cb_connect');
    _disconnect = _lib.lookupFunction<_CbInitNative, _CbInitDart>('cb_disconnect');
    _isConnected = _lib.lookupFunction<_CbInitNative, _CbInitDart>('cb_is_connected');
    _getSummaryJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_get_summary_json');
    _getConfigTreeJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_get_config_tree_json');
    _getConfigValueJson =
        _lib.lookupFunction<_CbGetJsonByPathNative, _CbGetJsonByPathDart>('cb_get_config_value_json');
    _setConfigString =
        _lib.lookupFunction<_CbSetConfigStringNative, _CbSetConfigStringDart>('cb_set_config_string');
    _setConfigInt =
        _lib.lookupFunction<_CbSetConfigIntNative, _CbSetConfigIntDart>('cb_set_config_int');
    _getNtpStatusJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_get_ntp_status_json');
    _syncDatetime =
        _lib.lookupFunction<_CbSyncDatetimeNative, _CbSyncDatetimeDart>('cb_sync_datetime');
    _capturePreview =
        _lib.lookupFunction<_CbCapturePreviewNative, _CbCapturePreviewDart>('cb_capture_preview');
    _captureImageJson =
        _lib.lookupFunction<_CbCaptureImageNative, _CbCaptureImageDart>('cb_capture_image_json');
    _captureOnlyJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_capture_only_json');
    _downloadFileJson =
        _lib.lookupFunction<_CbDownloadFileNative, _CbDownloadFileDart>('cb_download_file_json');
    _triggerAutofocus =
        _lib.lookupFunction<_CbInitNative, _CbInitDart>('cb_trigger_autofocus');
    _driveManualFocus =
        _lib.lookupFunction<_CbDriveMfNative, _CbDriveMfDart>('cb_drive_manual_focus');
    _getGphoto2InfoJson =
        _lib.lookupFunction<_CbGetJsonNative, _CbGetJsonDart>('cb_get_gphoto2_info_json');
  }

  String _consumeString(ffi.Pointer<Utf8> ptr) {
    if (ptr == ffi.nullptr) return '';
    final value = ptr.toDartString();
    _freeString(ptr);
    return value;
  }

  String get version => _loaded ? _version().toDartString() : 'no-cargada';

  int init() => _loaded ? _init() : -1;

  void shutdown() {
    if (_loaded) _shutdown();
  }

  int get lastErrorCode => _loaded ? _lastErrorCode() : -1;

  Map<String, dynamic> getLastError() {
    if (!_loaded) return {'code': -1, 'message': loadError ?? 'Bridge FFI no cargado'};
    final raw = _consumeString(_lastErrorJson());
    if (raw.isEmpty) return {'code': 0, 'message': ''};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Map<String, dynamic> getGphoto2Info() {
    if (!_loaded) return {};
    final raw = _consumeString(_getGphoto2InfoJson());
    if (raw.isEmpty) return {};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  List<DetectedCamera> listCameras() {
    if (!_loaded) return const [];
    final raw = _consumeString(_listCamerasJson());
    if (raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => DetectedCamera.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  int connect({String port = ''}) {
    if (!_loaded) return -1;
    final pPort = port.toNativeUtf8();
    try {
      return _connect(pPort);
    } finally {
      calloc.free(pPort);
    }
  }

  int disconnect() => _loaded ? _disconnect() : 0;

  bool get isConnected => _loaded && _isConnected() == 1;

  Map<String, dynamic>? getSummary() {
    if (!_loaded) return null;
    final raw = _consumeString(_getSummaryJson());
    if (raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  List<ConfigNode> getConfigTree() {
    if (!_loaded) return const [];
    final raw = _consumeString(_getConfigTreeJson());
    if (raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ConfigNode.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  ConfigNode? getConfigValue(String path) {
    if (!_loaded) return null;
    final pPath = path.toNativeUtf8();
    try {
      final raw = _consumeString(_getConfigValueJson(pPath));
      if (raw.isEmpty) return null;
      return ConfigNode.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } finally {
      calloc.free(pPath);
    }
  }

  int setConfigString(String path, String value) {
    if (!_loaded) return -1;
    final pPath = path.toNativeUtf8();
    final pVal = value.toNativeUtf8();
    try {
      return _setConfigString(pPath, pVal);
    } finally {
      calloc.free(pPath);
      calloc.free(pVal);
    }
  }

  int setConfigInt(String path, int value) {
    if (!_loaded) return -1;
    final pPath = path.toNativeUtf8();
    try {
      return _setConfigInt(pPath, value);
    } finally {
      calloc.free(pPath);
    }
  }

  NtpStatus getNtpStatus() {
    if (!_loaded) return NtpStatus.fallback();
    final raw = _consumeString(_getNtpStatusJson());
    if (raw.isEmpty) return NtpStatus.fallback();
    return NtpStatus.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  int syncDatetime(ClockSyncMode mode, {int epochSeconds = 0}) {
    if (!_loaded) return -1;
    final m = mode == ClockSyncMode.utc ? timeModeUtc : timeModeLocal;
    return _syncDatetime(m, epochSeconds);
  }

  Uint8List? capturePreview() {
    if (!_loaded) return null;
    final bufPtr = calloc<_CbByteBuffer>();
    try {
      final rc = _capturePreview(bufPtr);
      if (rc != cbOk || bufPtr.ref.data == ffi.nullptr || bufPtr.ref.size == 0) {
        return null;
      }
      final bytes = Uint8List.fromList(bufPtr.ref.data.asTypedList(bufPtr.ref.size));
      _freeBytes(bufPtr.ref);
      return bytes;
    } finally {
      calloc.free(bufPtr);
    }
  }

  Map<String, dynamic>? captureImage({required String saveDir, bool keepOnCamera = false}) {
    if (!_loaded) return null;
    final pDir = saveDir.toNativeUtf8();
    try {
      final raw = _consumeString(_captureImageJson(pDir, keepOnCamera ? 1 : 0));
      if (raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } finally {
      calloc.free(pDir);
    }
  }

  Map<String, dynamic>? captureOnly() {
    if (!_loaded) return null;
    final raw = _consumeString(_captureOnlyJson());
    if (raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Map<String, dynamic>? downloadFile({
    required String folder,
    required String name,
    required String saveDir,
    bool keepOnCamera = false,
  }) {
    if (!_loaded) return null;
    final pFolder = folder.toNativeUtf8();
    final pName = name.toNativeUtf8();
    final pDir = saveDir.toNativeUtf8();
    try {
      final raw = _consumeString(_downloadFileJson(pFolder, pName, pDir, keepOnCamera ? 1 : 0));
      if (raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } finally {
      calloc.free(pFolder);
      calloc.free(pName);
      calloc.free(pDir);
    }
  }

  int triggerAutofocus() => _loaded ? _triggerAutofocus() : -1;

  int driveManualFocus(String stepLabel) {
    if (!_loaded) return -1;
    final pStep = stepLabel.toNativeUtf8();
    try {
      return _driveManualFocus(pStep);
    } finally {
      calloc.free(pStep);
    }
  }
}
