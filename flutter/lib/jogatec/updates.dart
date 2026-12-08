import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'campaigns.dart';

class VerifiedRelease {
  final int code;
  final String version, sha256Hex, fileName;
  final int size;
  final Uri url;
  VerifiedRelease(this.code, this.version, this.sha256Hex, this.fileName, this.size, this.url);
}
class JogatecUpdates {
  static const publicKey = String.fromEnvironment('JOGATEC_UPDATE_PUBLIC_KEY');
  static const currentCode = int.fromEnvironment('JOGATEC_BUILD', defaultValue: 100);
  static final manifestUrl = Uri.parse('https://remoto.jogatecsac.com/updates/manifest.json');
  static Future<VerifiedRelease?> verify(String envelope, String trustedKey,
      {required String platform, required String format, required int current, required int minimum}) async {
    final outer = jsonDecode(envelope) as Map;
    final bytes = base64Decode(outer['payload'] as String);
    if (bytes.length > 131072) throw const FormatException('Manifest too large');
    final key = base64Decode(trustedKey);
    final sig = base64Decode(outer['signature'] as String);
    if (key.length != 32 || sig.length != 64 || !await Ed25519().verify(bytes,
        signature: Signature(sig, publicKey: SimplePublicKey(key, type: KeyPairType.ed25519)))) {
      throw const FormatException('Invalid update signature');
    }
    final data = jsonDecode(utf8.decode(bytes)) as Map;
    final now = DateTime.now().toUtc();
    final expires = DateTime.parse(data['expires_at'] as String).toUtc();
    if (data['schema_version'] != 1 || data['app'] != 'JogatecRemote' ||
        !expires.isAfter(now) || expires.isAfter(now.add(const Duration(days: 30)))) {
      throw const FormatException('Invalid or expired release');
    }
    final code = data['build'] as int;
    if (code < minimum) throw const FormatException('Rollback rejected');
    if (code <= current) return null;
    final package = platform == 'android' ? 'com.jogatec.remotesupport' : 'JogatecRemote';
    final artifacts = data['artifacts'] as List;
    if (artifacts.length > 12) throw const FormatException('Too many artifacts');
    for (final dynamic a in artifacts) {
      if (a['platform'] != platform || a['format'] != format || a['package_id'] != package ||
          a['arch'] != (platform == 'android' ? 'universal' : 'x64')) continue;
      final url = safeHttps(a['url']);
      final file = a['file_name'] as String;
      final hash = a['sha256'] as String;
      final size = a['size'] as int;
      if (url == null || url.host != 'remoto.jogatecsac.com' || url.hasQuery || url.hasFragment ||
          url.pathSegments.last != file || !['JOGATEC-Windows.exe','JOGATEC-Windows.msi','JOGATEC-Android.apk','JOGATEC-TV.apk'].contains(file) ||
          !file.endsWith('.$format') || !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(hash) || size <= 0 || size > 536870912) {
        throw const FormatException('Invalid artifact');
      }
      return VerifiedRelease(code, data['version'] as String, hash.toLowerCase(), file, size, url);
    }
    throw const FormatException('No compatible update artifact');
  }
  static Future<VerifiedRelease?> check(String format) async {
    if (publicKey.isEmpty) throw StateError('Las actualizaciones aún no están habilitadas para esta compilación.');
    final dir = await getApplicationSupportDirectory();
    final marker = File('${dir.path}/jogatec-update-build');
    var minimum = currentCode;
    if (await marker.exists()) minimum = int.tryParse(await marker.readAsString()) ?? currentCode;
    final response = await boundedGet(manifestUrl, 262144);
    return verify(utf8.decode(response), publicKey, platform: Platform.isAndroid ? 'android' : 'windows',
      format: format, current: currentCode, minimum: minimum);
  }
  static Future<File> download(VerifiedRelease release) async {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/jogatec-updates');
    await dir.create(recursive: true);
    final output = File('${dir.path}/${release.code}-${release.fileName}');
    final temp = File('${output.path}.part');
    final client = http.Client();
    IOSink? sink;
    try {
      await (() async {
        final response = await client.send(http.Request('GET', release.url)..followRedirects = false);
        if (response.statusCode != 200 || (response.contentLength != null && response.contentLength != release.size)) throw const FormatException('Download rejected');
        sink = temp.openWrite();
        var count = 0;
        await for (final chunk in response.stream.timeout(const Duration(seconds: 20))) {
          count += chunk.length;
          if (count > release.size) throw const FormatException('Artifact exceeds signed size');
          sink!.add(chunk);
        }
        await sink!.flush(); await sink!.close(); sink = null;
        if (count != release.size || (await sha256.bind(temp.openRead()).first).toString() != release.sha256Hex) throw const FormatException('Artifact integrity mismatch');
      })().timeout(const Duration(minutes: 3));
      await temp.rename(output.path);
      final support = await getApplicationSupportDirectory();
      await File('${support.path}/jogatec-update-build').writeAsString('${release.code}', flush: true);
      return output;
    } finally {
      client.close(); await sink?.close();
      if (await temp.exists()) await temp.delete();
    }
  }
}

class JogatecUpdateButton extends StatefulWidget {
  final bool windowsInstalled;
  final GlobalKey<NavigatorState> navigatorKey;
  const JogatecUpdateButton({super.key, required this.navigatorKey, this.windowsInstalled = false});
  @override
  State<JogatecUpdateButton> createState() => _UpdateButtonState();
}
class _UpdateButtonState extends State<JogatecUpdateButton> {
  bool busy = false;
  Future<void> check() async {
    final uiContext = widget.navigatorKey.currentState?.overlay?.context;
    if (uiContext == null) return;
    setState(() => busy = true);
    String message;
    try {
      final release = await JogatecUpdates.check(Platform.isAndroid ? 'apk' : widget.windowsInstalled ? 'msi' : 'exe');
      if (release == null) { message = 'Ya tiene la versión disponible más reciente.'; }
      else {
        if (!mounted) return;
        final consent = await showDialog<bool>(context: uiContext, builder: (c) => AlertDialog(
          title: Text('Actualización ${release.version}'),
          content: const Text('Se descargará una actualización verificada. No se instalará automáticamente ni interrumpirá las sesiones.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ahora no')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Descargar'))]));
        if (consent != true) return;
        final file = await JogatecUpdates.download(release);
        message = 'Descarga verificada: ${file.path}\nCierre sus sesiones antes de instalar. No desinstale la aplicación: así conservará su ID, configuración y agenda.';
      }
    } catch (error) { message = error is StateError ? error.message.toString() : 'No se pudo verificar o descargar la actualización. Puede seguir trabajando.'; }
    finally { if (mounted) setState(() => busy = false); }
    if (!mounted || !uiContext.mounted) return;
    await showDialog<void>(context: uiContext, builder: (c) => AlertDialog(title: const Text('Actualizaciones JOGATEC'),
      content: SelectableText(message), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar'))]));
  }
  @override
  Widget build(BuildContext context) => Material(child: SizedBox(height: 44, child: Align(alignment: Alignment.centerRight,
    child: TextButton(onPressed: busy ? null : check, child: Text(busy ? 'Verificando…' : 'Buscar actualizaciones', style: TextStyle(fontSize: CampaignService.instance.platform == 'tv' ? 18 : 12))))));
}
