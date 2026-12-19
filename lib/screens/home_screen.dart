import 'dart:async';
import 'package:flutter/material.dart';
import '../services/estudante_service.dart';
import '../services/notificacao_service.dart';
import '../services/tarefa_service.dart';
import '../services/token_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_state_card.dart';
import '../widgets/tarefa_card.dart';
import 'configuracoes_notificacao_screen.dart';
import 'login_screen.dart';
import 'vincular_codigo_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.estudanteIdInicial,
  });

  final String? estudanteIdInicial;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _estudanteService = EstudanteService();
  final _tarefaService = TarefaService();

  bool _carregando = true;
  String? _erro;
  String? _tarefaConcluindoId;
  List<Map<String, dynamic>> _estudantes = [];
  Map<String, dynamic>? _estudanteSelecionado;
  List<Map<String, dynamic>> _tarefas = [];

  @override
  void initState() {
    super.initState();
    _carregarEstudantes();
    unawaited(NotificacaoService.sincronizarDispositivo());
  }

  Future<void> _carregarEstudantes() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      final estudantes = await _estudanteService.listarMeusEstudantes();

      if (!mounted) return;
      if (estudantes.isEmpty) {
        setState(() {
          _estudantes = [];
          _estudanteSelecionado = null;
          _tarefas = [];
          _carregando = false;
        });
        return;
      }

      final idPreferido =
          _estudanteSelecionado?['id']?.toString() ?? widget.estudanteIdInicial;
      final selecionado = idPreferido != null
          ? estudantes.firstWhere(
              (e) => e['id']?.toString() == idPreferido,
              orElse: () => estudantes.first,
            )
          : estudantes.first;

      setState(() {
        _estudantes = estudantes;
        _estudanteSelecionado = selecionado;
      });

      await _carregarTarefas(selecionado['id']);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = 'Erro ao carregar estudantes: $e';
        _carregando = false;
      });
    }
  }

  Future<void> _carregarTarefas(String estudanteId) async {
    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      final tarefas = await _tarefaService.listarTarefasDoDia(estudanteId);

      if (!mounted) return;
      setState(() {
        _tarefas = tarefas;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = 'Erro ao carregar tarefas: $e';
        _carregando = false;
      });
    }
  }

  Future<void> _concluirTarefa(String tarefaId) async {
    setState(() => _tarefaConcluindoId = tarefaId);
    try {
      await _tarefaService.concluirTarefa(tarefaId);

      if (_estudanteSelecionado != null) {
        await _carregarTarefas(_estudanteSelecionado!['id']);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao concluir: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _tarefaConcluindoId = null);
      }
    }
  }

  Future<void> _abrirTelaDeCodigo() async {
    final sucesso = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const VincularCodigoScreen(),
      ),
    );

    if (sucesso == true) {
      _carregarEstudantes();
    }
  }

  Future<void> _selecionarEstudante(Map<String, dynamic> estudante) async {
    setState(() => _estudanteSelecionado = estudante);
    await _carregarTarefas(estudante['id']);
  }

  Future<void> _abrirConfiguracoesNotificacao() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ConfiguracoesNotificacaoScreen(),
      ),
    );
  }

  Future<void> _sair() async {
    await NotificacaoService.desregistrarAoSair();
    await TokenStorage.apagarToken();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tituloAppBar = _estudanteSelecionado != null
        ? 'Rotina de ${_estudanteSelecionado!['nome']}'
        : 'Minhas Tarefas';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          tituloAppBar,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_estudantes.length > 1)
            PopupMenuButton<Map<String, dynamic>>(
              icon: const Icon(Icons.people_outline_rounded),
              tooltip: 'Trocar estudante',
              onSelected: _selecionarEstudante,
              itemBuilder: (context) => _estudantes.map((estudante) {
                final selecionado =
                    estudante['id'] == _estudanteSelecionado?['id'];

                return PopupMenuItem<Map<String, dynamic>>(
                  value: estudante,
                  child: Row(
                    children: [
                      Icon(
                        selecionado
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: selecionado
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          estudante['nome'],
                          style: TextStyle(
                            fontWeight: selecionado
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Configurar avisos',
            onPressed: _abrirConfiguracoesNotificacao,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Atualizar tarefas',
            onPressed: _carregarEstudantes,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sair',
            onPressed: _sair,
          ),
        ],
      ),
      body: SafeArea(
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_carregando) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Carregando rotina...',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    if (_estudantes.isEmpty && _erro == null) {
      return EmptyStateCard(
        icon: Icons.qr_code_2_rounded,
        title: 'Nenhum estudante vinculado ainda',
        description:
            'Use o código enviado pela escola para acompanhar as tarefas do dia por aqui.',
        actionLabel: 'Inserir código de vínculo',
        actionIcon: Icons.qr_code_rounded,
        onAction: _abrirTelaDeCodigo,
      );
    }

    if (_erro != null) {
      return EmptyStateCard(
        icon: Icons.cloud_off_rounded,
        title: 'Não foi possível carregar',
        description: _erro!,
        actionLabel: 'Tentar novamente',
        actionIcon: Icons.refresh_rounded,
        onAction: _carregarEstudantes,
        isError: true,
      );
    }

    if (_tarefas.isEmpty) {
      return EmptyStateCard(
        icon: Icons.wb_sunny_outlined,
        title: 'Nenhuma tarefa prevista para hoje',
        description:
            'Quando houver tarefas cadastradas para hoje, elas vão aparecer organizadas aqui.',
        actionLabel: 'Atualizar',
        actionIcon: Icons.refresh_rounded,
        onAction: _carregarEstudantes,
      );
    }

    final total = _tarefas.length;
    final concluidas =
        _tarefas.where((t) => t['status'] == 'concluida').length;

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        if (_estudanteSelecionado != null) {
          await _carregarTarefas(_estudanteSelecionado!['id']);
        } else {
          await _carregarEstudantes();
        }
      },
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            itemCount: _tarefas.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _ResumoRotinaCard(
                  total: total,
                  concluidas: concluidas,
                );
              }

              final tarefa = _tarefas[index - 1];
              final tarefaId = tarefa['tarefa_id'] as String;
              final status = tarefa['status'] as String;

              return TarefaCard(
                titulo: tarefa['titulo'] as String,
                horarioPrevisto: tarefa['horario_previsto'] as String,
                status: status,
                concluindo: _tarefaConcluindoId == tarefaId,
                onConcluir: () => _concluirTarefa(tarefaId),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ResumoRotinaCard extends StatelessWidget {
  const _ResumoRotinaCard({
    required this.total,
    required this.concluidas,
  });

  final int total;
  final int concluidas;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final progresso = total == 0 ? 0.0 : concluidas / total;
    final todasConcluidas = total > 0 && concluidas == total;

    return Semantics(
      container: true,
      label: 'Progresso do dia: $concluidas de $total tarefas concluídas',
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.lg),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: todasConcluidas ? AppColors.positiveSurface : AppColors.mintLight,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: todasConcluidas ? AppColors.positive : AppColors.secondary,
            width: 1.3,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(
                    todasConcluidas
                        ? Icons.emoji_events_rounded
                        : Icons.today_rounded,
                    color: todasConcluidas
                        ? AppColors.positiveText
                        : AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        todasConcluidas
                            ? 'Rotina de hoje concluída!'
                            : 'Tarefas de hoje',
                        style: textTheme.titleMedium?.copyWith(
                          color: todasConcluidas
                              ? AppColors.positiveText
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$concluidas de $total concluídas',
                        style: textTheme.bodyMedium?.copyWith(
                          color: todasConcluidas
                              ? AppColors.positiveText
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progresso,
                minHeight: 10,
                backgroundColor: AppColors.surface,
                valueColor: AlwaysStoppedAnimation<Color>(
                  todasConcluidas ? AppColors.positive : AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
