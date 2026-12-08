import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../common.dart';
import '../common/widgets/jogatec_agreement.dart';
import '../mobile/pages/home_page.dart';
import '../mobile/pages/server_page.dart';
import '../mobile/pages/settings_page.dart';
import '../models/platform_model.dart';

class JogatecMobileHome extends StatefulWidget {
  const JogatecMobileHome({super.key});
  @override
  State<JogatecMobileHome> createState() => _MobileHomeState();
}
class _MobileHomeState extends State<JogatecMobileHome> {
  bool tv = false;
  @override
  void initState() {
    super.initState();
    const MethodChannel('jogatec/platform').invokeMethod<bool>('isTv').then((value) {
      if (mounted) setState(() => tv = value ?? false);
    }).catchError((_) {});
  }
  @override
  Widget build(BuildContext context) => tv ? const JogatecTvHome() : HomePage();
}
class JogatecTvHome extends StatefulWidget {
  const JogatecTvHome({super.key});
  @override
  State<JogatecTvHome> createState() => _TvState();
}
class _TvState extends State<JogatecTvHome> {
  final id = TextEditingController();
  @override
  void dispose() { id.dispose(); super.dispose(); }
  void open(Widget page, String title) => Navigator.push(context, MaterialPageRoute<void>(
    builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: page)));
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760), child: SingleChildScrollView(padding: const EdgeInsets.all(32),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('JOGATEC Remote Support', style: TextStyle(fontSize: 28)),
      const SizedBox(height: 12),
      FutureBuilder<String>(future: bind.mainGetMyId(), builder: (_,s) => Text('Su ID: ${s.data ?? "…"}', style: const TextStyle(fontSize: 22))),
      const SizedBox(height: 20),
      TextField(autofocus: false, controller: id, keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'ID del equipo remoto', border: OutlineInputBorder()),
        onSubmitted: (_) => connect(context, id.text)),
      const SizedBox(height: 12),
      ElevatedButton(autofocus: true, onPressed: () => connect(context, id.text), child: const Padding(padding: EdgeInsets.all(12), child: Text('Conectar'))),
      const SizedBox(height: 12),
      ElevatedButton(onPressed: () => open(ServerPage(), 'Compartir pantalla'), child: const Padding(padding: EdgeInsets.all(12), child: Text('Recibir soporte'))),
      const SizedBox(height: 12),
      ElevatedButton(onPressed: () => open(SettingsPage(), 'Configuración'), child: const Padding(padding: EdgeInsets.all(12), child: Text('Configuración'))),
      TextButton(onPressed: () => showJogatecAgreement(context), child: const Text('Acuerdo de uso y privacidad')),
      const Text('La captura requiere confirmación en el televisor. El control depende del servicio de accesibilidad y del fabricante.', style: TextStyle(fontSize: 14)),
    ])),
  ))));
}
