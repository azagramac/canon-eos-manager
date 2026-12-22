import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/camera_models.dart';

class SystemCheckerService {
  static const String udevRulePath = '/etc/udev/rules.d/99-canon-eos.rules';
  static const String udevRuleContent =
      '# Canon EOS USB/PTP cameras\n'
      'SUBSYSTEM=="usb", ATTR{idVendor}=="04a9", MODE="0660", GROUP="plugdev", TAG+="uaccess", ENV{GVFS_IGNORE}="1"\n';

  static String get stateFilePath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return p.join(home, '.config', 'canon_eos_manager', 'state.json');
  }

  static String get repairCommand {
    return "pkexec sh -c '"
        "apt-get update && (apt-get install -y libgphoto2-6t64 libgphoto2-port12t64 || apt-get install -y libgphoto2-6 libgphoto2-port12) && "
        "rm -f /etc/udev/rules.d/99-canon-eos-*.rules && "
        "cat <<\"EOF\" > $udevRulePath\n"
        "$udevRuleContent"
        "EOF\n"
        "udevadm control --reload-rules && "
        "udevadm trigger --action=add --attr-match=idVendor=04a9"
        "'";
  }

  Future<bool> hasCompletedOnboarding() async {
    try {
      final f = File(stateFilePath);
      if (!f.existsSync()) return false;
      final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return data['onboarding_checked'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveState(SystemCheckResult result, {bool onboardingChecked = true}) async {
    try {
      final f = File(stateFilePath);
      await f.parent.create(recursive: true);
      final payload = {
        'onboarding_checked': onboardingChecked,
        'last_check': result.toJson(),
      };
      await f.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    } catch (_) {
      // Do not block the UI if HOME is read-only.
    }
  }

  Future<SystemCheckResult> runCheck() async {
    final libOk = await _checkLibraries();
    final cliOk = await _checkGphoto2Cli();
    final udevOk = await _checkUdevRule();
    final plugdevOk = await _checkPlugdev();
    final conflicts = await _findConflictingProcesses();

    final result = SystemCheckResult(
      libgphoto2Ok: libOk.$1,
      libgphoto2Detail: libOk.$2,
      gphoto2CliOk: cliOk.$1,
      gphoto2CliDetail: cliOk.$2,
      udevRuleOk: udevOk.$1,
      udevRuleDetail: udevOk.$2,
      plugdevMember: plugdevOk.$1,
      plugdevDetail: plugdevOk.$2,
      conflictingProcesses: conflicts,
      checkedAt: DateTime.now(),
    );
    await saveState(result);
    return result;
  }

  Future<(bool, String)> _checkLibraries() async {
    try {
      final ldconfigBin = File('/sbin/ldconfig').existsSync() ? '/sbin/ldconfig' : 'ldconfig';
      final res = await Process.run(ldconfigBin, ['-p']);
      final out = res.stdout.toString();
      final hasMain = out.contains('libgphoto2.so');
      final hasPort = out.contains('libgphoto2_port.so');
      if (hasMain && hasPort) {
        return (true, 'libgphoto2 y libgphoto2_port disponibles');
      }
      final missing = <String>[];
      if (!hasMain) missing.add('libgphoto2-6t64 / libgphoto2-6');
      if (!hasPort) missing.add('libgphoto2-port12t64 / libgphoto2-port12');
      return (false, 'Faltan: ${missing.join(', ')}');
    } catch (e) {
      return (false, 'No se pudo verificar ldconfig: $e');
    }
  }

  Future<(bool, String)> _checkGphoto2Cli() async {
    try {
      final res = await Process.run('which', ['gphoto2']);
      if (res.exitCode == 0) {
        return (true, res.stdout.toString().trim());
      }
      return (false, 'Opcional para respaldo de diagnóstico (apt install gphoto2)');
    } catch (_) {
      return (false, 'No disponible');
    }
  }

  Future<(bool, String)> _checkUdevRule() async {
    try {
      final f = File(udevRulePath);
      if (!f.existsSync()) {
        return (false, 'No existe $udevRulePath');
      }
      final content = await f.readAsString();
      final ok = content.contains('04a9') && content.contains('ENV{GVFS_IGNORE}="1"');
      if (ok) {
        return (true, 'Regla instalada y activa (Canon USB 04a9, GVFS_IGNORE=1)');
      }
      return (false, 'La regla existe pero le faltan atributos 04a9 o GVFS_IGNORE="1"');
    } catch (e) {
      return (false, 'Error leyendo regla udev: $e');
    }
  }

  Future<(bool, String)> _checkPlugdev() async {
    try {
      final res = await Process.run('id', ['-nG']);
      final groups = res.stdout.toString().trim().split(RegExp(r'\s+'));
      if (groups.contains('plugdev')) {
        return (true, 'El usuario pertenece al grupo plugdev');
      }
      return (false, 'Añade tu usuario con: sudo usermod -aG plugdev \$USER');
    } catch (e) {
      return (false, 'No se pudo consultar los grupos: $e');
    }
  }

  Future<List<String>> _findConflictingProcesses() async {
    final found = <String>[];
    for (final proc in ['gvfsd-gphoto2', 'gvfs-gphoto2-volume-monitor']) {
      try {
        // Use -f with full binary path because /proc/<pid>/comm truncates at 15 chars
        // (gvfs-gphoto2-volume-monitor appears as "gvfs-gphoto2-vo").
        final res = await Process.run('pgrep', ['-f', '/usr/libexec/$proc']);
        if (res.exitCode == 0 && res.stdout.toString().trim().isNotEmpty) {
          found.add(proc);
        }
      } catch (_) {}
    }
    return found;
  }

  Future<void> unmountGphotoMounts() async {
    try {
      final res = await Process.run('gio', ['mount', '-l']);
      final out = res.stdout.toString();
      final matches = RegExp(r'gphoto2://\S+').allMatches(out);
      final uris = {for (final m in matches) m.group(0)!};
      for (final uri in uris) {
        await Process.run('gio', ['mount', '-u', uri]);
      }
    } catch (_) {}
  }

  Future<(bool, String)> stopConflictingGvfs() async {
    try {
      // Unmount with gio first to avoid orphan icons in the GNOME dock.
      await unmountGphotoMounts();
      await Process.run('systemctl', ['--user', 'stop', 'gvfs-gphoto2-volume-monitor.service']);
      await Process.run('pkill', ['-f', '/usr/libexec/gvfsd-gphoto2']);
      await Process.run('pkill', ['-f', '/usr/libexec/gvfs-gphoto2-volume-monitor']);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return (true, 'Procesos gvfs-gphoto2 liberados sin montajes residuales.');
    } catch (e) {
      return (false, 'No se pudieron detener los procesos gvfs: $e');
    }
  }

  Future<void> restoreGvfsService() async {
    try {
      await Process.run('systemctl', ['--user', 'start', 'gvfs-gphoto2-volume-monitor.service']);
    } catch (_) {}
  }

  Future<(bool, String)> installUdevAndDepsWithPkexec({SystemCheckResult? current}) async {
    try {
      final user = Platform.environment['USER'] ?? '';
      final cmds = <String>[];
      if (current == null || !current.libgphoto2Ok) {
        cmds.add(
          '(apt-get install -y libgphoto2-6t64 libgphoto2-port12t64 || apt-get install -y libgphoto2-6 libgphoto2-port12)',
        );
      }
      if (current == null || !current.udevRuleOk) {
        cmds.add(
          'rm -f /etc/udev/rules.d/99-canon-eos-*.rules && '
          "cat <<'EOF' > $udevRulePath\n$udevRuleContent\nEOF\n"
          'udevadm control --reload-rules && '
          'udevadm trigger --action=add --attr-match=idVendor=04a9',
        );
      }
      if ((current == null || !current.plugdevMember) && user.isNotEmpty) {
        cmds.add('usermod -aG plugdev $user');
      }
      if (cmds.isEmpty) {
        return (true, 'Todo está ya instalado y configurado.');
      }

      final script = cmds.join(' && ');
      final res = await Process.run('pkexec', ['sh', '-c', script]);
      if (res.exitCode == 0) {
        final note = (current != null && !current.plugdevMember)
            ? ' Si te acabas de añadir a plugdev, cierra sesión y vuelve a entrar.'
            : '';
        return (true, 'Reparación aplicada correctamente.$note');
      }
      return (false, 'Falló pkexec (${res.exitCode}): ${res.stderr.toString().trim()}');
    } catch (e) {
      return (false, 'No se pudo ejecutar pkexec: $e. Usa el comando en terminal.');
    }
  }
}
