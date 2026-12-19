import 'package:shared_preferences/shared_preferences.dart';
import 'canais_notificacao.dart';

class PreferenciasNotificacao {
  static const String _chaveSom = 'notificacao_som';

  Future<String> lerSom() async {
    final prefs = await SharedPreferences.getInstance();
    return normalizarSomNotificacao(prefs.getString(_chaveSom));
  }

  Future<void> salvarSom(String som) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveSom, normalizarSomNotificacao(som));
  }
}
