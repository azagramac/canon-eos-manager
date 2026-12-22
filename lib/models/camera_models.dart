enum ClockSyncMode { local, utc }

class DetectedCamera {
  final String model;
  final String port;
  final bool isEos450d;

  const DetectedCamera({
    required this.model,
    required this.port,
    required this.isEos450d,
  });

  factory DetectedCamera.fromJson(Map<String, dynamic> json) => DetectedCamera(
        model: (json['model'] ?? '').toString(),
        port: (json['port'] ?? '').toString(),
        isEos450d: json['is_eos_450d'] == true,
      );
}

class StorageInfo {
  final String id;
  final String label;
  final String basedir;
  final String description;
  final int access;
  final int capacityBytes;
  final int freeBytes;
  final int freeImages;

  const StorageInfo({
    required this.id,
    required this.label,
    required this.basedir,
    required this.description,
    required this.access,
    required this.capacityBytes,
    required this.freeBytes,
    required this.freeImages,
  });

  int get capacityMb => capacityBytes ~/ (1024 * 1024);
  int get freeMb => freeBytes ~/ (1024 * 1024);
  int get usedBytes => (capacityBytes - freeBytes).clamp(0, capacityBytes);
  double get usedRatio => capacityBytes > 0 ? usedBytes / capacityBytes : 0;
  String get accessLabel => access == 0 ? 'Lectura-Escritura' : 'Solo lectura';

  factory StorageInfo.fromJson(Map<String, dynamic> json, int idx) => StorageInfo(
        id: 'store_0002000${idx + 1}',
        label: (json['label'] ?? 'SD').toString(),
        basedir: (json['basedir'] ?? '/DCIM').toString(),
        description: (json['description'] ?? 'SD').toString(),
        access: (json['access'] as num?)?.toInt() ?? 0,
        capacityBytes: (json['capacity_bytes'] as num?)?.toInt() ?? 0,
        freeBytes: (json['free_bytes'] as num?)?.toInt() ?? 0,
        freeImages: (json['free_images'] as num?)?.toInt() ?? -1,
      );

  static const empty = StorageInfo(
    id: '—',
    label: 'Sin tarjeta',
    basedir: '—',
    description: 'Sin conexión',
    access: 1,
    capacityBytes: 0,
    freeBytes: 0,
    freeImages: -1,
  );

  static const demo = StorageInfo(
    id: 'store_00020001',
    label: 'SD',
    basedir: '/DCIM',
    description: 'SD',
    access: 0,
    capacityBytes: 1947893760,
    freeBytes: 1936195584,
    freeImages: -1,
  );
}

class ConfigNode {
  final String path;
  final String name;
  final String label;
  final String type; // TOGGLE, RADIO, TEXT, DATE, RANGE, MENU
  final bool readonly;
  final dynamic value;
  final List<String> choices;

  const ConfigNode({
    required this.path,
    required this.name,
    required this.label,
    required this.type,
    required this.readonly,
    required this.value,
    this.choices = const [],
  });

  String get section {
    final parts = path.split('/').where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) return '/${parts[0]}/${parts[1]}';
    return '/main/other';
  }

  String get displayValue {
    if (value == null) return '-';
    if (type == 'TOGGLE') return (value == 1 || value == true) ? 'Activado' : 'Desactivado';
    if (type == 'DATE' && value is num) {
      final dt = DateTime.fromMillisecondsSinceEpoch((value as num).toInt() * 1000);
      return dt.toIso8601String().replaceFirst('T', ' ').substring(0, 19);
    }
    return value.toString();
  }

  bool get isUnknownVendorValue => displayValue.contains('desconocido');

  ConfigNode copyWith({dynamic value}) => ConfigNode(
        path: path,
        name: name,
        label: label,
        type: type,
        readonly: readonly,
        value: value ?? this.value,
        choices: choices,
      );

  factory ConfigNode.fromJson(Map<String, dynamic> json) => ConfigNode(
        path: (json['path'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        type: (json['type'] ?? 'TEXT').toString(),
        readonly: (json['readonly'] as num?)?.toInt() == 1,
        value: json['value'],
        choices: (json['choices'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class NtpStatus {
  final bool synced;
  final int state;
  final double offsetMs;
  final int epochSeconds;
  final String timezone;

  const NtpStatus({
    required this.synced,
    required this.state,
    required this.offsetMs,
    required this.epochSeconds,
    required this.timezone,
  });

  factory NtpStatus.fromJson(Map<String, dynamic> json) => NtpStatus(
        synced: json['synced'] == true,
        state: (json['state'] as num?)?.toInt() ?? -1,
        offsetMs: (json['offset_ms'] as num?)?.toDouble() ?? 0.0,
        epochSeconds: (json['epoch_seconds'] as num?)?.toInt() ?? 0,
        timezone: (json['timezone'] ?? 'CET (+0100)').toString(),
      );

  static NtpStatus fallback() => NtpStatus(
        synced: false,
        state: -1,
        offsetMs: 0,
        epochSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        timezone: 'Local',
      );
}

class SystemCheckResult {
  final bool libgphoto2Ok;
  final String libgphoto2Detail;
  final bool gphoto2CliOk;
  final String gphoto2CliDetail;
  final bool udevRuleOk;
  final String udevRuleDetail;
  final bool plugdevMember;
  final String plugdevDetail;
  final List<String> conflictingProcesses;
  final DateTime checkedAt;

  const SystemCheckResult({
    required this.libgphoto2Ok,
    required this.libgphoto2Detail,
    required this.gphoto2CliOk,
    required this.gphoto2CliDetail,
    required this.udevRuleOk,
    required this.udevRuleDetail,
    required this.plugdevMember,
    required this.plugdevDetail,
    required this.conflictingProcesses,
    required this.checkedAt,
  });

  bool get needsAction =>
      !libgphoto2Ok || !udevRuleOk || !plugdevMember || conflictingProcesses.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'libgphoto2_ok': libgphoto2Ok,
        'libgphoto2_detail': libgphoto2Detail,
        'gphoto2_cli_ok': gphoto2CliOk,
        'gphoto2_cli_detail': gphoto2CliDetail,
        'udev_rule_ok': udevRuleOk,
        'udev_rule_detail': udevRuleDetail,
        'plugdev_member': plugdevMember,
        'plugdev_detail': plugdevDetail,
        'conflicting_processes': conflictingProcesses,
        'checked_at': checkedAt.toIso8601String(),
      };
}

class CameraIdentity {
  final String manufacturer;
  final String model;
  final String version;
  final String serialNumber;
  final String eosSerialNumber;
  final String vendorExtension;
  final String ptpVersion;
  final String dpofVersion;
  final String captureFormats;
  final String displayFormats;
  final List<String> capabilities;

  const CameraIdentity({
    required this.manufacturer,
    required this.model,
    required this.version,
    required this.serialNumber,
    required this.eosSerialNumber,
    required this.vendorExtension,
    required this.ptpVersion,
    required this.dpofVersion,
    required this.captureFormats,
    required this.displayFormats,
    required this.capabilities,
  });

  static const empty = CameraIdentity(
    manufacturer: '—',
    model: 'Sin cámara conectada',
    version: '—',
    serialNumber: '—',
    eosSerialNumber: '—',
    vendorExtension: '—',
    ptpVersion: '—',
    dpofVersion: '—',
    captureFormats: '—',
    displayFormats: '—',
    capabilities: [],
  );

  static const demo = CameraIdentity(
    manufacturer: 'Canon Inc.',
    model: 'Canon EOS 450D',
    version: '3-1.1.0',
    serialNumber: '98f9723afc4d46c0a9ac944099bdf898',
    eosSerialNumber: '680228000',
    vendorExtension: '0xb (2.0)',
    ptpVersion: '256',
    dpofVersion: '257',
    captureFormats: 'JPEG',
    displayFormats:
        'Association/Directory, Script, DPOF, MS AVI, MS Wave, JPEG, CRW, Unknown(b103), Unknown(bf02), Defined Type',
    capabilities: [
      'Descargar fichero',
      'Borrado del Fichero',
      'Carga de Fichero',
      'Sin Imagen Capturada',
      'Captura No Abierta',
      'Captura EOS Canon',
    ],
  );
}
