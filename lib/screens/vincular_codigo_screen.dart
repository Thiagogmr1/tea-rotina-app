import 'package:flutter/material.dart';
import '../services/vinculo_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_primary_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback_banner.dart';

class VincularCodigoScreen extends StatefulWidget {
  const VincularCodigoScreen({super.key});

  @override
  State<VincularCodigoScreen> createState() => _VincularCodigoScreenState();
}

class _VincularCodigoScreenState extends State<VincularCodigoScreen> {
  final _codigoController = TextEditingController();
  final _vinculoService = VinculoService();
  bool _carregando = false;
  String? _erro;

  @override
  void dispose() {
    _codigoController.dispose();
    super.dispose();
  }

  Future<void> _confirmarCodigo() async {
    if (_codigoController.text.trim().isEmpty) {
      setState(() => _erro = 'Digite o código recebido da escola.');
      return;
    }

    setState(() {
      _carregando = true;
      _erro = null;
    });

    final erro = await _vinculoService.usarCodigo(_codigoController.text);

    if (!mounted) return;
    setState(() => _carregando = false);

    if (erro == null) {
      Navigator.of(context).pop(true); // avisa a tela anterior que deu certo
    } else {
      setState(() => _erro = erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Vincular estudante')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border, width: 1.2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: AppColors.mintLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.secondary,
                            width: 1.4,
                          ),
                        ),
                        child: const Icon(
                          Icons.qr_code_rounded,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Código da escola',
                      style: textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Digite o código que a escola enviou para vincular o estudante à sua conta.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      controller: _codigoController,
                      label: 'Código',
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4,
                        color: AppColors.textPrimary,
                      ),
                      onSubmitted: (_) {
                        if (!_carregando) _confirmarCodigo();
                      },
                    ),
                    if (_erro != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      FeedbackBanner(message: _erro!),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppPrimaryButton(
                      label: 'Confirmar',
                      icon: Icons.check_rounded,
                      isLoading: _carregando,
                      onPressed: _confirmarCodigo,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
