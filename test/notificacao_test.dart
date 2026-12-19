import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tea_rotina_app/config/api_config.dart';
import 'package:tea_rotina_app/services/canais_notificacao.dart';
import 'package:tea_rotina_app/services/dispositivo_service.dart';
import 'package:tea_rotina_app/services/preferencias_notificacao.dart';

void main() {
  group('Canais e sons de notificação', () {
    test('mapeia cada som válido para o canal tarefas_<id>', () {
      expect(canalParaSom('suave'), 'tarefas_suave');
      expect(canalParaSom('sino'), 'tarefas_sino');
      expect(canalParaSom('gota'), 'tarefas_gota');
      expect(canalParaSom('silencioso'), 'tarefas_silencioso');
    });

    test('valida ids conhecidos e aplica fallback suave para inválidos', () {
      expect(somNotificacaoValido('suave'), isTrue);
      expect(somNotificacaoValido('sino'), isTrue);
      expect(somNotificacaoValido('gota'), isTrue);
      expect(somNotificacaoValido('silencioso'), isTrue);

      expect(somNotificacaoValido('alerta'), isFalse);
      expect(somNotificacaoValido(''), isFalse);
      expect(somNotificacaoValido(null), isFalse);

      expect(normalizarSomNotificacao('desconhecido'), 'suave');
      expect(canalParaSom('desconhecido'), 'tarefas_suave');
    });

    test('resolve opção pelo channelId com fallback para som salvo', () {
      expect(obterOpcaoPorCanal('tarefas_gota').id, 'gota');
      expect(
        obterOpcaoPorCanal('canal_invalido', somFallback: 'sino').id,
        'sino',
      );
      expect(obterOpcaoPorCanal(null, somFallback: 'silencioso').silencioso, isTrue);
    });
  });

  group('Parsing do payload de navegação', () {
    test('extrai tipo, tarefa_id e estudante_id de mapa FCM', () {
      final payload = parsePayloadNotificacao({
        'tipo': 'lembrete_tarefa',
        'tarefa_id': 'tar-123',
        'estudante_id': 'est-456',
      });

      expect(payload.tipo, 'lembrete_tarefa');
      expect(payload.tarefaId, 'tar-123');
      expect(payload.estudanteId, 'est-456');
      expect(payload.temEstudante, isTrue);
    });

    test('extrai payload de JSON serializado de notificação local', () {
      final jsonStr = jsonEncode({
        'tipo': 'teste',
        'tarefa_id': '',
        'estudante_id': 'est-999',
      });

      final payload = parsePayloadNotificacaoJson(jsonStr);
      expect(payload, isNotNull);
      expect(payload!.tipo, 'teste');
      expect(payload.tarefaId, isNull);
      expect(payload.estudanteId, 'est-999');
    });

    test('retorna null para payload vazio ou JSON inválido', () {
      expect(parsePayloadNotificacaoJson(null), isNull);
      expect(parsePayloadNotificacaoJson(''), isNull);
      expect(parsePayloadNotificacaoJson('{invalido'), isNull);
    });
  });

  group('DispositivoService', () {
    test('registrar envia POST /dispositivos com JWT, plataforma e som', () async {
      late http.Request capturada;

      final client = MockClient((request) async {
        capturada = request;
        return http.Response(
          jsonEncode({'id': 'disp-1', 'plataforma': 'android', 'som': 'sino'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = DispositivoService(
        client: client,
        lerToken: () async => 'jwt-teste',
      );

      final resposta = await service.registrar('fcm-token-abc', 'sino');

      expect(capturada.method, 'POST');
      expect(capturada.url.toString(), '${ApiConfig.baseUrl}/dispositivos');
      expect(capturada.headers['Authorization'], 'Bearer jwt-teste');
      expect(capturada.headers['Content-Type'], contains('application/json'));
      expect(
        jsonDecode(capturada.body),
        {'token': 'fcm-token-abc', 'plataforma': 'android', 'som': 'sino'},
      );
      expect(resposta['som'], 'sino');
    });

    test('remover envia DELETE /dispositivos/{token} com Uri.encodeComponent', () async {
      late http.Request capturada;
      const tokenComCaracteres = 'abc:123/def+ghi=';

      final client = MockClient((request) async {
        capturada = request;
        return http.Response('', 204);
      });

      final service = DispositivoService(
        client: client,
        lerToken: () async => 'jwt-teste',
      );

      await service.remover(tokenComCaracteres);

      expect(capturada.method, 'DELETE');
      expect(
        capturada.url.toString(),
        '${ApiConfig.baseUrl}/dispositivos/${Uri.encodeComponent(tokenComCaracteres)}',
      );
      expect(capturada.headers['Authorization'], 'Bearer jwt-teste');
    });

    test('enviarTeste retorna quantidade de enviados em 200', () async {
      late http.Request capturada;

      final client = MockClient((request) async {
        capturada = request;
        return http.Response(jsonEncode({'enviados': 1}), 200);
      });

      final service = DispositivoService(
        client: client,
        lerToken: () async => 'jwt-teste',
      );

      final enviados = await service.enviarTeste();

      expect(capturada.method, 'POST');
      expect(
        capturada.url.toString(),
        '${ApiConfig.baseUrl}/dispositivos/teste',
      );
      expect(capturada.headers['Authorization'], 'Bearer jwt-teste');
      expect(enviados, 1);
    });

    test('enviarTeste lança DispositivoApiException clara para 429 e 503', () async {
      final service429 = DispositivoService(
        client: MockClient((_) async => http.Response('', 429)),
        lerToken: () async => 'jwt-teste',
      );
      await expectLater(
        service429.enviarTeste(),
        throwsA(
          isA<DispositivoApiException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );

      final service503 = DispositivoService(
        client: MockClient((_) async => http.Response('', 503)),
        lerToken: () async => 'jwt-teste',
      );
      await expectLater(
        service503.enviarTeste(),
        throwsA(
          isA<DispositivoApiException>().having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });

  group('PreferenciasNotificacao', () {
    test('retorna "suave" como padrão quando não há valor salvo', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferenciasNotificacao();

      expect(await prefs.lerSom(), 'suave');
    });

    test('salva e lê a preferência de som corretamente', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferenciasNotificacao();

      await prefs.salvarSom('gota');
      expect(await prefs.lerSom(), 'gota');

      await prefs.salvarSom('invalido');
      expect(await prefs.lerSom(), 'suave');
    });
  });
}
