import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'campaigns.dart';
import 'updates.dart';

class CampaignCard extends StatelessWidget {
  final Campaign campaign;
  final VoidCallback? onClose;
  const CampaignCard({super.key, required this.campaign, this.onClose});
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff003844), borderRadius: BorderRadius.circular(8),
    child: Row(children: [
      if (campaign.image != null) FutureBuilder(
        future: CampaignService.instance.image(campaign),
        builder: (context, snapshot) => snapshot.hasData ? Image.memory(snapshot.data!, width: 100, height: 64, fit: BoxFit.contain,
          cacheWidth: 400, cacheHeight: 160, errorBuilder: (_,__,___) => const SizedBox.shrink()) : const SizedBox.shrink()),
      Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Text(campaign.text, maxLines: 3,
        overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: CampaignService.instance.platform == 'tv' ? 20 : 13)))),
      if (campaign.link != null) TextButton(onPressed: () => launchUrl(campaign.link!, mode: LaunchMode.externalApplication),
        child: const Text('Ver', style: TextStyle(color: Color(0xffffd18a)))),
      if (onClose != null) IconButton(tooltip: 'Cerrar aviso', onPressed: onClose,
        icon: const Icon(Icons.close, color: Colors.white)),
    ]),
  );
}

class JogatecCampaignShell extends StatefulWidget {
  final Widget child;
  final bool windowsInstalled;
  const JogatecCampaignShell({super.key, required this.child, this.windowsInstalled = false});
  @override
  State<JogatecCampaignShell> createState() => _ShellState();
}
class _ShellState extends State<JogatecCampaignShell> with WidgetsBindingObserver {
  final service = CampaignService.instance;
  Campaign? splash, banner, notice;
  Timer? _clock;
  DateTime? splashEnds, bannerEnds, noticeEnds;
  late DateTime splashDeadline;
  bool splashTaken = false, resumed = true;
  @override
  void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    splashDeadline = now.add(const Duration(seconds: 3));
    splashEnds = splashDeadline;
    splash = Campaign(id: 'jogatec-brand', text: 'JOGATEC Remote Support - TECH FOR ALL - SINCE 1999',
      placements: {'splash'}, platforms: {'desktop','mobile','tv'}, starts: now,
      ends: splashDeadline, frequency: 30, duration: 3);
    service.addListener(_changed);
    unawaited(_start());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _changed());
  }
  Future<void> _start() async {
    var tv = false;
    try { tv = await const MethodChannel('jogatec/platform').invokeMethod<bool>('isTv') ?? false; } catch (_) { }
    if (!mounted) return;
    await service.start(tv ? 'tv' : defaultTargetPlatform == TargetPlatform.android ? 'mobile' : 'desktop');
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    service.foreground(resumed);
    if (resumed) _changed();
  }
  void _changed() {
    if (!mounted || !resumed) return;
    final now = DateTime.now();
    if (!splashTaken && now.isBefore(splashDeadline)) {
      final dynamicSplash = service.take('splash');
      if (dynamicSplash != null) { splash = dynamicSplash; splashTaken = true; splashEnds = splashDeadline; }
    }
    if (splashEnds != null && !now.isBefore(splashEnds!)) splash = null;
    if (bannerEnds == null || !now.isBefore(bannerEnds!)) {
      banner = service.take('banner'); bannerEnds = now.add(Duration(seconds: banner?.duration ?? 5));
    }
    if (service.notice != null) {
      notice = service.notice; service.notice = null;
      noticeEnds = now.add(Duration(seconds: notice!.duration));
    }
    if (noticeEnds != null && !now.isBefore(noticeEnds!)) notice = null;
    setState(() {});
  }
  @override
  void dispose() { service.removeListener(_changed); WidgetsBinding.instance.removeObserver(this); _clock?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: ReadingOrderTraversalPolicy(),
    child: Column(children: [
      Expanded(child: Stack(children: [
        Positioned.fill(child: widget.child),
        if (splash != null) Positioned(top: 20, left: 20, right: 20, child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CampaignCard(campaign: splash!, onClose: () => setState(() => splash = null))))),
        if (notice != null) Positioned(bottom: 12, right: 12, left: 12, child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600), child: CampaignCard(campaign: notice!, onClose: () => setState(() => notice = null))))),
      ])),
      if (banner != null) SafeArea(top: false, child: SizedBox(height: service.platform == 'tv' ? 112 : 80, child: CampaignCard(campaign: banner!))),
      JogatecUpdateButton(windowsInstalled: widget.windowsInstalled),
    ]),
  );
}
