import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'canais_notificacao.dart';
import 'token_storage.dart';

class DispositivoApiException implements Exception {
  const DispositivoApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class DispositivoService {
  DispositivoService({
    http.Client? client,
    Future<String?> Function()? lerToken,
  })  : _client = client ?? http.Client(),
        _lerToken = lerToken ?? TokenStorage.lerToken;

  final http.Client _client;
  final Future<String?> Function() _lerToken;

  Future<Map<String, dynamic>> registrar(String token, String som) async {
    final jwt = await _lerToken();
    if (jwt == null || jwt.isEmpty) {
      throw const DispositivoApiException(
        401,
        'Sessão não encontrada para registrar o aparelho.',
      );
    }

    final url = Uri.parse('${ApiConfig.baseUrl}/dispositivos');
    final resposta = await _client.post(
      url,
      headers: {
        'Authorization': 'Bearer $jwt',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'token': token,
        'plataforma': 'android',
        'som': normalizarSomNotificacao(som),
      }),
    );

    if (resposta.statusCode == 200) {
      final corpo = jsonDecode(utf8.decode(resposta.bodyBytes));
      return Map<String, dynamic>.from(corpo as Map);
    }

    throw DispositivoApiException(
      resposta.statusCode,
      _extrairErro(
        resposta,
        'Não foi possível salvar a preferência no servidor (${resposta.statusCode}).',
      ),
    );
  }

  Future<void> remover(String token) async {
    final jwt = await _lerToken();
    if (jwt == null || jwt.isEmpty) return;

    final tokenCodificado = Uri.encodeComponent(token);
    final url = Uri.parse('${ApiConfig.baseUrl}/dispositivos/$tokenCodificado');

    final resposta = await _client.delete(
      url,
      headers: {'Authorization': 'Bearer $jwt'},
    );

    if (resposta.statusCode == 204) {
      return;
    }

    throw DispositivoApiException(
      resposta.statusCode,
      _extrairErro(
        resposta,
        'Não foi possível remover o aparelho no servidor (${resposta.statusCode}).',
      ),
    );
  }

  Future<int> enviarTeste() async {
    final jwt = await _lerToken();
    if (jwt == null || jwt.isEmpty) {
      throw const DispositivoApiException(
        401,
        'Faça login novamente para testar as notificações.',
      );
    }

    final url = Uri.parse('${ApiConfig.baseUrl}/dispositivos/teste');
    final resposta = await _client.post(
      url,
      headers: {'Authorization': 'Bearer $jwt'},
    );

    if (resposta.statusCode == 200) {
      final corpo = jsonDecode(utf8.decode(resposta.bodyBytes)) as Map;
      final enviados = corpo['enviados'];
      return enviados is int ? enviados : int.tryParse('$enviados') ?? 0;
    }

    if (resposta.statusCode == 429) {
      throw const DispositivoApiException(
        429,
        'Aguarde 30 segundos antes de enviar outro aviso de teste.',
      );
    }

    if (resposta.statusCode == 503) {
      throw const DispositivoApiException(
        503,
        'O servidor ainda não está configurado para enviar avisos.',
      );
    }

    throw DispositivoApiException(
      resposta.statusCode,
      _extrairErro(
        resposta,
        'Não foi possível enviar o aviso de teste (${resposta.statusCode}).',
      ),
    );
  }

  String _extrairErro(http.Response resposta, String fallback) {
    try {
      final corpo = jsonDecode(utf8.decode(resposta.bodyBytes));
      if (corpo is Map && corpo['detail'] != null) {
        return corpo['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }
}
