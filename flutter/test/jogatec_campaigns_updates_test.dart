import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/jogatec/campaign_widgets.dart';
import 'package:flutter_hbb/jogatec/campaigns.dart';
import 'package:flutter_hbb/jogatec/updates.dart';

void main() {
  test('Campaigns reject unsafe URLs and enforce placement frequency and expiration', () {
    expect(safeHttps('http://example.com/ad'), isNull);
    expect(safeHttps('https://user:pass@example.com/ad'), isNull);
    final now = DateTime.now().toUtc();
    final data = jsonEncode({'schema_version':1, 'expires_at':now.add(const Duration(hours:1)).toIso8601String(),
      'campaigns':[{'id':'pilot','text':'JOGATEC','starts_at':now.subtract(const Duration(days:1)).toIso8601String(),
        'ends_at':now.add(const Duration(hours:1)).toIso8601String(), 'placements':['connect'],
        'platforms':['desktop'],'frequency_seconds':60}]});
    final service = CampaignService()..document=CampaignDocument.parse(data);
    expect(service.take('banner', at:now), isNull);
    expect(service.take('connect', at:now)?.id, 'pilot');
    expect(service.take('connect', at:now.add(const Duration(seconds:10))), isNull);
    expect(service.take('connect', at:now.add(const Duration(seconds:61)))?.id, 'pilot');
    expect(service.take('connect', at:now.add(const Duration(hours:2))), isNull);
    expect(() => CampaignDocument.parse('{"schema_version":5}'), throwsFormatException);
  });
  testWidgets('Session routes keep full viewport without banner or update controls', (tester) async {
    final now=DateTime.now().toUtc();
    CampaignService.instance.document=CampaignDocument.parse(jsonEncode({
      'schema_version':1,'expires_at':now.add(const Duration(hours:1)).toIso8601String(),
      'campaigns':[{'id':'layout-test','text':'Sponsor test','starts_at':now.subtract(const Duration(days:1)).toIso8601String(),
        'ends_at':now.add(const Duration(hours:1)).toIso8601String(),'placements':['banner'],'platforms':['desktop','mobile','tv'],'duration_seconds':15}]}));
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      navigatorObservers:[JogatecCampaignObserver()],
      builder:(context,child)=>JogatecCampaignShell(navigatorKey:nav,child:child!),
      home:Builder(builder:(context)=>Scaffold(body:TextButton(
        child:const Text('Remote test'),onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(
          builder:(_)=>const Scaffold(body:Text('Session test')))))))));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Sponsor test'),findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remote test'));
    await tester.pumpAndSettle();
    expect(find.text('Session test'),findsOneWidget);
    expect(find.text('Sponsor test'),findsNothing);
    expect(find.text('Buscar actualizaciones'),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  test('Only signed unexpired JOGATEC releases on the trusted host are accepted', () async {
    final algorithm = Ed25519();
    final key = await algorithm.newKeyPair();
    final public = base64Encode((await key.extractPublicKey()).bytes);
    final manifest = {'schema_version':1,'app':'JogatecRemote','build':101,'version':'1.5.4',
      'expires_at':DateTime.now().toUtc().add(const Duration(hours:1)).toIso8601String(),
      'artifacts':[{'platform':'windows','arch':'x64','package_id':'JogatecRemote','format':'msi',
        'url':'https://remoto.jogatecsac.com/updates/101/JOGATEC-Windows.msi','file_name':'JOGATEC-Windows.msi','size':100,
        'sha256':List.filled(64,'a').join()}]};
    Future<String> sign(Map m) async {
      final bytes=utf8.encode(jsonEncode(m));
      final signature=await algorithm.sign(bytes,keyPair:key);
      return jsonEncode({'payload':base64Encode(bytes),'signature':base64Encode(signature.bytes)});
    }
    final good=await sign(manifest);
    expect((await JogatecUpdates.verify(good,public,platform:'windows',format:'msi',current:100,minimum:100))?.code,101);
    final corrupt=jsonDecode(good) as Map;
    corrupt['payload']=base64Encode(utf8.encode(jsonEncode({...manifest,'build':102})));
    await expectLater(JogatecUpdates.verify(jsonEncode(corrupt),public,platform:'windows',format:'msi',current:100,minimum:100),throwsFormatException);
    await expectLater(JogatecUpdates.verify(good,public,platform:'windows',format:'msi',current:100,minimum:102),throwsFormatException);
    final evil={...manifest,'artifacts':[{...((manifest['artifacts'] as List).first as Map),'url':'https://evil.example/JOGATEC-Windows.msi'}]};
    await expectLater(JogatecUpdates.verify(await sign(evil),public,platform:'windows',format:'msi',current:100,minimum:100),throwsFormatException);
    await expectLater(JogatecUpdates.verify(await sign({...manifest,'expires_at':'2020-01-01T00:00:00Z'}),public,platform:'windows',format:'msi',current:100,minimum:100),throwsFormatException);
  });
}
