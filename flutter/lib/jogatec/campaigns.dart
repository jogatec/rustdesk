import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

Uri? safeHttps(Object? value) {
  if (value is! String || value.length > 2048) return null;
  final u = Uri.tryParse(value);
  return u != null && u.scheme == 'https' && u.host.isNotEmpty &&
      u.userInfo.isEmpty && (!u.hasPort || u.port == 443) ? u : null;
}

Future<Uint8List> boundedGet(Uri uri, int maxBytes) async {
  if (safeHttps(uri.toString()) == null) throw const FormatException('HTTPS required');
  final client = http.Client();
  try {
    return await (() async {
      final response = await client.send(http.Request('GET', uri)..followRedirects = false);
      if (response.statusCode != 200 || (response.contentLength ?? 0) > maxBytes) {
        throw const FormatException('Invalid HTTP response');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > maxBytes) throw const FormatException('Response too large');
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    })().timeout(const Duration(seconds: 5));
  } finally { client.close(); }
}

class Campaign {
  final String id, text;
  final Set<String> placements, platforms;
  final Uri? image, link;
  final DateTime starts, ends;
  final int frequency, duration;
  Campaign({required this.id, required this.text, required this.placements,
    required this.platforms, this.image, this.link, required this.starts,
    required this.ends, required this.frequency, required this.duration});
  static Campaign? parse(dynamic value) {
    try {
      if (value is! Map || value['enabled'] == false) return null;
      final id = value['id'] as String;
      final text = value['text'] as String? ?? '';
      if (id.isEmpty || id.length > 80 || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id) || text.length > 500) return null;
      final starts = DateTime.parse(value['starts_at'] as String).toUtc();
      final ends = DateTime.parse(value['ends_at'] as String).toUtc();
      if (!ends.isAfter(starts)) return null;
      return Campaign(id: id, text: text,
        placements: Set<String>.from(value['placements'] as List),
        platforms: Set<String>.from(value['platforms'] as List? ?? ['desktop','mobile','tv']),
        image: safeHttps(value['image_url']), link: safeHttps(value['link_url']),
        starts: starts, ends: ends,
        frequency: ((value['frequency_seconds'] as num?)?.toInt() ?? 3600).clamp(30, 604800).toInt(),
        duration: ((value['duration_seconds'] as num?)?.toInt() ?? 8).clamp(1, 15).toInt());
    } catch (_) { return null; }
  }
  bool active(DateTime now, String platform) => !now.isBefore(starts) && now.isBefore(ends) && platforms.contains(platform);
}

class CampaignDocument {
  final List<Campaign> campaigns;
  final DateTime expires;
  final int refreshSeconds;
  CampaignDocument(this.campaigns, this.expires, this.refreshSeconds);
  factory CampaignDocument.parse(String text) {
    final data = jsonDecode(text);
    if (data is! Map || data['schema_version'] != 1 || data['campaigns'] is! List || (data['campaigns'] as List).length > 30) {
      throw const FormatException('Invalid campaign schema');
    }
    final expires = DateTime.parse(data['expires_at'] as String).toUtc();
    if (expires.isAfter(DateTime.now().toUtc().add(const Duration(days: 7)))) throw const FormatException('Excessive cache lifetime');
    return CampaignDocument((data['campaigns'] as List).map(Campaign.parse).whereType<Campaign>().toList(),
      expires, ((data['refresh_seconds'] as num?)?.toInt() ?? 900).clamp(60,3600).toInt());
  }
}

class CampaignService extends ChangeNotifier {
  static final instance = CampaignService();
  static final endpoint = Uri.parse('https://remoto.jogatecsac.com/ads/campaigns.json');
  CampaignDocument? document;
  Directory? _dir;
  final Map<String, DateTime> _shown = {};
  Timer? _refresh;
  bool _started = false, _fetching = false;
  bool homeVisible = true;
  bool _foreground = true;
  void home(bool value) {
    if (homeVisible == value) return;
    homeVisible = value;
    if (!value) _refresh?.cancel();
    else if (_foreground && _started && !_fetching) unawaited(refresh());
    notifyListeners();
  }
  Future<void> _historyWrite = Future<void>.value();
  String platform = 'desktop';
  void foreground(bool value) {
    _foreground = value;
    if (!value) { _refresh?.cancel(); }
    else if (homeVisible && _started && !_fetching) { unawaited(refresh()); }
  }
  Campaign? notice;
  final Map<Uri, Future<Uint8List?>> _images = {};
  Future<void> start(String target) async {
    if (_started) return;
    _started = true; platform = target;
    try {
      _dir = Directory('${(await getApplicationSupportDirectory()).path}/jogatec-campaigns');
      await _dir!.create(recursive: true);
      final cache = File('${_dir!.path}/campaigns.json');
      if (await cache.exists() && await cache.length() <= 262144) {
        document = CampaignDocument.parse(await cache.readAsString());
      }
      final history = File('${_dir!.path}/frequency.json');
      if (await history.exists() && await history.length() <= 32768) {
        final h = jsonDecode(await history.readAsString()) as Map;
        h.forEach((k,v) { final d = DateTime.tryParse(v.toString()); if (d != null) _shown[k.toString()] = d; });
      }
    } catch (_) { /* Cache is optional; networking and support continue. */ }
    notifyListeners();
    unawaited(refresh());
  }
  Future<void> refresh() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final bytes = await boundedGet(endpoint, 262144);
      final text = utf8.decode(bytes);
      final candidate = CampaignDocument.parse(text);
      if (!candidate.expires.isAfter(DateTime.now().toUtc())) throw const FormatException('Expired campaigns');
      document = candidate;
      _images.clear();
      if (_dir != null) {
        final temp = File('${_dir!.path}/campaigns.tmp');
        await temp.writeAsString(text, flush: true);
        await temp.rename('${_dir!.path}/campaigns.json');
        final allowed = candidate.campaigns.where((c) => c.image != null).map((c) =>
          '${c.id}-${sha256.convert(utf8.encode(c.image.toString()))}.image').toSet();
        await for (final file in _dir!.list()) {
          if (file is File && file.path.endsWith('.image') && !allowed.contains(file.uri.pathSegments.last)) await file.delete();
        }
      }
      notifyListeners();
    } catch (_) { /* Keep only the last valid, unexpired document. */ }
    finally {
      _fetching = false;
      _refresh?.cancel();
      if (_foreground && homeVisible) _refresh = Timer(Duration(seconds: document?.refreshSeconds ?? 900), () => unawaited(refresh()));
    }
  }
  Campaign? take(String placement, {DateTime? at}) {
    final now = at ?? DateTime.now().toUtc();
    final d = document;
    if (d == null || !now.isBefore(d.expires)) return null;
    for (final campaign in d.campaigns) {
      final key = '${campaign.id}:$placement';
      if (!campaign.active(now, platform) || !campaign.placements.contains(placement)) continue;
      final last = _shown[key];
      if (last != null && now.difference(last).inSeconds < campaign.frequency) continue;
      _shown[key] = now;
      if (_dir != null) _historyWrite = _historyWrite.then((_) => _saveHistory());
      return campaign;
    }
    return null;
  }
  Future<void> _saveHistory() async {
    try {
      final limit = DateTime.now().toUtc().subtract(const Duration(days: 7));
      _shown.removeWhere((_,v) => v.isBefore(limit));
      final current = <String>{};
      for (final c in document?.campaigns ?? <Campaign>[]) {
        for (final placement in ['splash','banner','connect']) { current.add('${c.id}:$placement'); }
      }
      final old = _shown.entries.where((e) => !current.contains(e.key)).toList()
        ..sort((a,b) => a.value.compareTo(b.value));
      for (final entry in old) { if (_shown.length <= 128) break; _shown.remove(entry.key); }

      await File('${_dir!.path}/frequency.json').writeAsString(jsonEncode(_shown.map((k,v) => MapEntry(k,v.toIso8601String()))));
    } catch (_) { }
  }
  void connecting() {
    notice = take('connect');
    if (notice != null) notifyListeners();
  }
  Future<Uint8List?> image(Campaign campaign) {
    if (campaign.image == null) return Future.value(null);
    return _images.putIfAbsent(campaign.image!, () => _loadImage(campaign));
  }
  Future<Uint8List?> _loadImage(Campaign campaign) async {
    if (campaign.image == null) return null;
    final file = _dir == null ? null : File('${_dir!.path}/${campaign.id}-${sha256.convert(utf8.encode(campaign.image.toString()))}.image');
    try {
      if (file != null && await file.exists() && await file.length() <= 2097152) return file.readAsBytes();
      final bytes = await boundedGet(campaign.image!, 2097152);
      if (file != null) await file.writeAsBytes(bytes);
      return bytes;
    } catch (_) { return null; }
  }
}
