import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificacaoService {
  /// Pede permissão de notificação e mostra o token do aparelho no terminal.
  /// Qualquer falha aqui é só registrada: nunca pode impedir o app de abrir.
  static Future<void> iniciar() async {
    try {
      final messaging = FirebaseMessaging.instance;

      final permissao = await messaging.requestPermission();
      debugPrint('Permissão de notificação: ${permissao.authorizationStatus}');

      final token = await messaging.getToken();
      debugPrint('FCM_TOKEN: $token');

      messaging.onTokenRefresh.listen((novo) {
        debugPrint('FCM_TOKEN (renovado): $novo');
      });
    } catch (e) {
      debugPrint('Erro ao iniciar notificações: $e');
    }
  }
}