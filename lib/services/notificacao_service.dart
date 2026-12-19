import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../screens/home_screen.dart';
import '../theme/app_theme.dart';
import 'canais_notificacao.dart';
import 'dispositivo_service.dart';
import 'preferencias_notificacao.dart';
import 'token_storage.dart';

class NotificacaoService {
  NotificacaoService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const String _iconeNotificacao = 'ic_stat_rotina';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static final PreferenciasNotificacao _preferencias =
      PreferenciasNotificacao();
  static final DispositivoService _dispositivoService = DispositivoService();

  static bool _inicializado = false;
  static String? _tokenAtual;
  static int _proximoIdLocal = 100;

  /// Inicializa canais locais, permissões, listeners de primeiro plano e toque.
  /// Qualquer falha é registrada apenas no log e nunca impede o app de abrir.
  static Future<void> iniciar() async {
    if (_inicializado) return;
    _inicializado = true;

    try {
      await _inicializarNotificacoesLocais();
      await _criarCanaisAndroid();
      await _pedirPermissao();
      _escutarMensagensPrimeiroPlano();
      _escutarAberturaPorNotificacao();
      _escutarAtualizacaoDeToken();
      await _tratarAberturaInicial();
      await sincronizarDispositivo();
    } catch (e) {
      debugPrint('Erro ao iniciar notificações: $e');
    }
  }

  static Future<void> _inicializarNotificacoesLocais() async {
    const androidInit = AndroidInitializationSettings(_iconeNotificacao);
    const settings = InitializationSettings(android: androidInit);

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final payload = parsePayloadNotificacaoJson(response.payload);
        _navegarComPayload(payload);
      },
    );
  }

  static Future<void> _criarCanaisAndroid() async {
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) return;

    for (final opcao in opcoesSomNotificacao) {
      final canal = AndroidNotificationChannel(
        opcao.canalId,
        opcao.nomeCanal,
        description: opcao.descricaoCanal,
        importance: Importance.high,
        playSound: !opcao.silencioso,
        enableVibration: !opcao.silencioso,
        sound: opcao.rawResource != null
            ? RawResourceAndroidNotificationSound(opcao.rawResource!)
            : null,
      );
      await androidPlugin.createNotificationChannel(canal);
    }
  }

  static Future<void> _pedirPermissao() async {
    try {
      final permissao = await FirebaseMessaging.instance.requestPermission();
      debugPrint('Permissão de notificação: ${permissao.authorizationStatus}');
    } catch (e) {
      debugPrint('Erro ao solicitar permissão de notificação: $e');
    }
  }

  static void _escutarMensagensPrimeiroPlano() {
    FirebaseMessaging.onMessage.listen((message) async {
      try {
        final notificacao = message.notification;
        final titulo = notificacao?.title ?? 'Lembrete da rotina';
        final corpo = notificacao?.body ?? '';
        if (notificacao == null && corpo.isEmpty) return;

        final somSalvo = await _preferencias.lerSom();
        final opcao = obterOpcaoPorCanal(
          notificacao?.android?.channelId,
          somFallback: somSalvo,
        );

        await mostrarNotificacaoLocal(
          titulo: titulo,
          corpo: corpo,
          opcaoSom: opcao,
          payloadJson: jsonEncode(message.data),
        );
      } catch (e) {
        debugPrint('Erro ao exibir notificação em primeiro plano: $e');
      }
    });
  }

  static void _escutarAberturaPorNotificacao() {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final payload = parsePayloadNotificacao(message.data);
      _navegarComPayload(payload);
    });
  }

  static void _escutarAtualizacaoDeToken() {
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen((novoToken) async {
      _tokenAtual = novoToken;
      debugPrint('FCM_TOKEN (renovado): $novoToken');
      await sincronizarDispositivo(tokenOverride: novoToken);
    });
  }

  static Future<void> _tratarAberturaInicial() async {
    try {
      final mensagemInicial = await FirebaseMessaging.instance
          .getInitialMessage();
      if (mensagemInicial != null) {
        _navegarComPayload(parsePayloadNotificacao(mensagemInicial.data));
        return;
      }

      final detalhesLocais = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (detalhesLocais?.didNotificationLaunchApp == true) {
        final payload = parsePayloadNotificacaoJson(
          detalhesLocais?.notificationResponse?.payload,
        );
        _navegarComPayload(payload);
      }
    } catch (e) {
      debugPrint('Erro ao verificar notificação de abertura: $e');
    }
  }

  /// Envia o token FCM e o som atual para o backend se o usuário estiver logado.
  /// Falhas são apenas registradas no log.
  static Future<void> sincronizarDispositivo({
    String? somOverride,
    String? tokenOverride,
  }) async {
    try {
      final jwt = await TokenStorage.lerToken();
      if (jwt == null || jwt.isEmpty) return;

      final token = tokenOverride ?? await obterTokenFcm();
      if (token == null || token.isEmpty) return;

      final som = somOverride != null
          ? normalizarSomNotificacao(somOverride)
          : await _preferencias.lerSom();

      await _dispositivoService.registrar(token, som);
      debugPrint('Dispositivo sincronizado com sucesso (som: $som).');
    } catch (e) {
      debugPrint('Falha ao sincronizar dispositivo no servidor: $e');
    }
  }

  /// Obtém o token FCM atual (ou null em caso de indisponibilidade).
  static Future<String?> obterTokenFcm() async {
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        _tokenAtual = token;
        debugPrint('FCM_TOKEN: $token');
      }
      return _tokenAtual;
    } catch (e) {
      debugPrint('Não foi possível obter o token FCM: $e');
      return _tokenAtual;
    }
  }

  /// Remove o token do backend e do Firebase antes de apagar o JWT no logout.
  static Future<void> desregistrarAoSair() async {
    try {
      final token =
          _tokenAtual ??
          await FirebaseMessaging.instance
              // ignore: deprecated_member_use
              .getToken()
              .timeout(const Duration(seconds: 3));
      if (token != null && token.isNotEmpty) {
        await _dispositivoService
            .remover(token)
            .timeout(const Duration(seconds: 4));
      }
    } catch (e) {
      debugPrint('Aviso ao remover dispositivo no logout (ignorado): $e');
    }

    try {
      await FirebaseMessaging.instance
          // ignore: deprecated_member_use
          .deleteToken()
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('Aviso ao apagar token FCM no logout (ignorado): $e');
    } finally {
      _tokenAtual = null;
    }
  }

  /// Exibe uma notificação local no canal da opção escolhida.
  static Future<void> mostrarNotificacaoLocal({
    required String titulo,
    required String corpo,
    required SomNotificacao opcaoSom,
    String? payloadJson,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      opcaoSom.canalId,
      opcaoSom.nomeCanal,
      channelDescription: opcaoSom.descricaoCanal,
      icon: _iconeNotificacao,
      color: AppColors.primary,
      importance: Importance.high,
      priority: Priority.high,
      playSound: !opcaoSom.silencioso,
      enableVibration: !opcaoSom.silencioso,
      sound: opcaoSom.rawResource != null
          ? RawResourceAndroidNotificationSound(opcaoSom.rawResource!)
          : null,
    );

    final detalhes = NotificationDetails(android: androidDetails);
    await _localNotifications.show(
      id: _proximoIdLocal++,
      title: titulo,
      body: corpo,
      notificationDetails: detalhes,
      payload: payloadJson,
    );
  }

  /// Dispara uma notificação local para testar o som selecionado.
  static Future<void> testarSomLocal(String somId) async {
    final opcao = obterOpcaoSom(somId);
    await mostrarNotificacaoLocal(
      titulo: 'Teste de aviso — ${opcao.rotulo}',
      corpo: opcao.silencioso
          ? 'Aviso visual silencioso da Rotina TEA.'
          : 'Assim você ouvirá os lembretes de tarefas.',
      opcaoSom: opcao,
      payloadJson: jsonEncode({'tipo': 'teste'}),
    );
  }

  static Future<void> _navegarComPayload(PayloadNotificacao? payload) async {
    try {
      final jwt = await TokenStorage.lerToken();
      if (jwt == null || jwt.isEmpty) return;

      void abrirHome() {
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => HomeScreen(
              estudanteIdInicial: payload?.estudanteId,
            ),
          ),
          (route) => false,
        );
      }

      if (navigatorKey.currentState != null) {
        abrirHome();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => abrirHome());
      }
    } catch (e) {
      debugPrint('Erro ao navegar após toque na notificação: $e');
    }
  }
}
