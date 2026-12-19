import 'dart:async';
import 'package:flutter/material.dart';
import '../services/canais_notificacao.dart';
import '../services/dispositivo_service.dart';
import '../services/notificacao_service.dart';
import '../services/preferencias_notificacao.dart';
import '../theme/app_theme.dart';
import '../widgets/app_primary_button.dart';
import '../widgets/feedback_banner.dart';

class ConfiguracoesNotificacaoScreen extends StatefulWidget {
  const ConfiguracoesNotificacaoScreen({super.key});

  @override
  State<ConfiguracoesNotificacaoScreen> createState() =>
      _ConfiguracoesNotificacaoScreenState();
}

class _ConfiguracoesNotificacaoScreenState
    extends State<ConfiguracoesNotificacaoScreen> {
  final _preferencias = PreferenciasNotificacao();
  final _dispositivoService = DispositivoService();

  String _somSelecionado = somNotificacaoPadrao;
  bool _carregando = true;
  bool _enviandoTesteServidor = false;
  String? _erro;
  String? _mensagemSucesso;

  @override
  void initState() {
    super.initState();
    _carregarPreferencia();
  }

  Future<void> _carregarPreferencia() async {
    final som = await _preferencias.lerSom();
    if (!mounted) return;
    setState(() {
      _somSelecionado = som;
      _carregando = false;
    });
  }

  Future<void> _selecionarSom(String somId) async {
    setState(() {
      _somSelecionado = somId;
      _erro = null;
      _mensagemSucesso = null;
    });

    await _preferencias.salvarSom(somId);
    unawaited(NotificacaoService.sincronizarDispositivo(somOverride: somId));

    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Som "${obterOpcaoSom(somId).rotulo}" selecionado.'),
      ),
    );
  }

  Future<void> _testarSomLocal() async {
    setState(() {
      _erro = null;
      _mensagemSucesso = null;
    });

    try {
      await NotificacaoService.testarSomLocal(_somSelecionado);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = 'Não foi possível mostrar o aviso de teste neste aparelho.';
      });
    }
  }

  Future<void> _enviarTesteServidor() async {
    setState(() {
      _enviandoTesteServidor = true;
      _erro = null;
      _mensagemSucesso = null;
    });

    try {
      // Garante que o som atual esteja registrado antes de disparar o teste.
      await NotificacaoService.sincronizarDispositivo(
        somOverride: _somSelecionado,
      );
      final enviados = await _dispositivoService.enviarTeste();
      if (!mounted) return;
      setState(() {
        _mensagemSucesso = enviados > 0
            ? 'Aviso de teste enviado pelo servidor. Ele deve chegar em instantes.'
            : 'Pedido enviado, mas nenhum aparelho ativo foi encontrado no servidor.';
      });
    } on DispositivoApiException catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erro =
            'Não foi possível conectar ao servidor para enviar o aviso de teste.';
      });
    } finally {
      if (mounted) {
        setState(() => _enviandoTesteServidor = false);
      }
    }
  }

  IconData _iconeDaOpcao(SomNotificacao opcao) {
    switch (opcao.id) {
      case 'sino':
        return Icons.notifications_active_outlined;
      case 'gota':
        return Icons.water_drop_outlined;
      case 'silencioso':
        return Icons.notifications_off_outlined;
      default:
        return Icons.music_note_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Avisos e sons')),
      body: SafeArea(
        child: _carregando
            ? const Center(child: CircularProgressIndicator())
            : Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Escolha o som dos lembretes',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Toque em uma opção para usar nos avisos das tarefas.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...opcoesSomNotificacao.map((opcao) {
                          final selecionado = opcao.id == _somSelecionado;
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: _OpcaoSomCard(
                              rotulo: opcao.rotulo,
                              icone: _iconeDaOpcao(opcao),
                              selecionado: selecionado,
                              onTap: () => _selecionarSom(opcao.id),
                            ),
                          );
                        }),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _testarSomLocal,
                          icon: const Icon(Icons.volume_up_outlined, size: 22),
                          label: const Text('Testar este som'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppPrimaryButton(
                          label: 'Enviar teste pelo servidor',
                          icon: Icons.send_outlined,
                          isLoading: _enviandoTesteServidor,
                          onPressed: _enviarTesteServidor,
                        ),
                        if (_erro != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          FeedbackBanner(message: _erro!),
                        ],
                        if (_mensagemSucesso != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          _SucessoBanner(message: _mensagemSucesso!),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.mintLight,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.secondary,
                              width: 1.1,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.battery_saver_rounded,
                                  color: AppColors.primary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Se os avisos não chegarem com o app fechado, libere o app nas configurações de bateria do celular e permita a inicialização automática.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _OpcaoSomCard extends StatelessWidget {
  const _OpcaoSomCard({
    required this.rotulo,
    required this.icone,
    required this.selecionado,
    required this.onTap,
  });

  final String rotulo;
  final IconData icone;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selecionado,
      label: rotulo,
      child: Material(
        color: selecionado ? AppColors.mintLight : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selecionado ? AppColors.primary : AppColors.border,
                width: selecionado ? 1.8 : 1.2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selecionado
                        ? AppColors.surface
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(
                    icone,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    rotulo,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: selecionado
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  selecionado
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selecionado
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SucessoBanner extends StatelessWidget {
  const _SucessoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: AppColors.positiveSurface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.positive, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.check_circle_outline_rounded,
                color: AppColors.positiveText,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.positiveText,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
