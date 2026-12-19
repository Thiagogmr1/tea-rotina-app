import 'dart:convert';

class SomNotificacao {
  const SomNotificacao({
    required this.id,
    required this.rotulo,
    required this.nomeCanal,
    required this.descricaoCanal,
    this.rawResource,
    this.silencioso = false,
  });

  final String id;
  final String rotulo;
  final String nomeCanal;
  final String descricaoCanal;
  final String? rawResource;
  final bool silencioso;

  String get canalId => 'tarefas_$id';
}

const String somNotificacaoPadrao = 'suave';

const List<SomNotificacao> opcoesSomNotificacao = [
  SomNotificacao(
    id: 'suave',
    rotulo: 'Suave (padrão)',
    nomeCanal: 'Lembretes de tarefas — Suave',
    descricaoCanal: 'Avisos de tarefas com som suave.',
    rawResource: 'som_suave',
  ),
  SomNotificacao(
    id: 'sino',
    rotulo: 'Sino',
    nomeCanal: 'Lembretes de tarefas — Sino',
    descricaoCanal: 'Avisos de tarefas com som de sino calmo.',
    rawResource: 'som_sino',
  ),
  SomNotificacao(
    id: 'gota',
    rotulo: 'Gota',
    nomeCanal: 'Lembretes de tarefas — Gota',
    descricaoCanal: 'Avisos de tarefas com som de gota.',
    rawResource: 'som_gota',
  ),
  SomNotificacao(
    id: 'silencioso',
    rotulo: 'Silencioso — só visual',
    nomeCanal: 'Lembretes de tarefas — Silencioso',
    descricaoCanal: 'Avisos visuais sem som e sem vibração.',
    silencioso: true,
  ),
];

bool somNotificacaoValido(String? id) {
  if (id == null) return false;
  return opcoesSomNotificacao.any((o) => o.id == id);
}

String normalizarSomNotificacao(String? id) {
  return somNotificacaoValido(id) ? id! : somNotificacaoPadrao;
}

String canalParaSom(String? som) {
  return 'tarefas_${normalizarSomNotificacao(som)}';
}

SomNotificacao obterOpcaoSom(String? id) {
  final normalizado = normalizarSomNotificacao(id);
  return opcoesSomNotificacao.firstWhere((o) => o.id == normalizado);
}

SomNotificacao obterOpcaoPorCanal(String? canalId, {String? somFallback}) {
  if (canalId != null) {
    for (final opcao in opcoesSomNotificacao) {
      if (opcao.canalId == canalId) return opcao;
    }
  }
  return obterOpcaoSom(somFallback);
}

class PayloadNotificacao {
  const PayloadNotificacao({
    this.tipo,
    this.tarefaId,
    this.estudanteId,
  });

  final String? tipo;
  final String? tarefaId;
  final String? estudanteId;

  bool get temEstudante => estudanteId != null && estudanteId!.isNotEmpty;
}

PayloadNotificacao parsePayloadNotificacao(Map<String, dynamic> data) {
  String? lerCampo(String chave) {
    final valor = data[chave];
    if (valor == null) return null;
    final texto = valor.toString().trim();
    return texto.isEmpty ? null : texto;
  }

  return PayloadNotificacao(
    tipo: lerCampo('tipo'),
    tarefaId: lerCampo('tarefa_id'),
    estudanteId: lerCampo('estudante_id'),
  );
}

PayloadNotificacao? parsePayloadNotificacaoJson(String? payloadJson) {
  if (payloadJson == null || payloadJson.trim().isEmpty) return null;
  try {
    final decodificado = jsonDecode(payloadJson);
    if (decodificado is Map<String, dynamic>) {
      return parsePayloadNotificacao(decodificado);
    }
    if (decodificado is Map) {
      return parsePayloadNotificacao(
        decodificado.map((k, v) => MapEntry(k.toString(), v)),
      );
    }
    return null;
  } catch (_) {
    return null;
  }
}
