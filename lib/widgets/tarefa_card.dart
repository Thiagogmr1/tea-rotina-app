import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_primary_button.dart';

class TarefaCard extends StatelessWidget {
  const TarefaCard({
    super.key,
    required this.titulo,
    required this.horarioPrevisto,
    required this.status,
    required this.onConcluir,
    this.concluindo = false,
  });

  final String titulo;
  final String horarioPrevisto;
  final String status;
  final VoidCallback onConcluir;
  final bool concluindo;

  bool get _concluida => status == 'concluida';
  bool get _naoRealizada => status == 'nao_realizada';

  String get _rotuloStatus {
    if (_concluida) return 'Concluída';
    if (_naoRealizada) return 'Não realizada';
    return 'A fazer';
  }

  IconData get _iconeStatus {
    if (_concluida) return Icons.check_circle_rounded;
    if (_naoRealizada) return Icons.event_busy_rounded;
    return Icons.radio_button_unchecked_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final Color cardBg = _concluida ? AppColors.mintLight : AppColors.surface;
    final Color cardBorder = _concluida
        ? AppColors.secondary
        : (_naoRealizada ? AppColors.errorBorder : AppColors.border);

    final Color statusBg = _concluida
        ? AppColors.positiveSurface
        : (_naoRealizada ? AppColors.errorSurface : AppColors.background);
    final Color statusBorder = _concluida
        ? AppColors.positive
        : (_naoRealizada ? AppColors.errorBorder : AppColors.border);
    final Color statusFg = _concluida
        ? AppColors.positiveText
        : (_naoRealizada ? AppColors.error : AppColors.textSecondary);

    return Semantics(
      container: true,
      label: 'Tarefa $titulo, horário $horarioPrevisto, estado $_rotuloStatus',
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: cardBorder, width: 1.4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _concluida ? AppColors.surface : AppColors.mintLight,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        horarioPrevisto,
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.primary,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: statusBorder, width: 1.1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _iconeStatus,
                        size: 18,
                        color: statusFg,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _rotuloStatus,
                        style: textTheme.labelLarge?.copyWith(
                          color: statusFg,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              titulo,
              style: textTheme.titleLarge?.copyWith(
                color: AppColors.textPrimary,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_concluida)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.positiveSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.positive, width: 1.2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: AppColors.positiveText,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Tarefa concluída',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.positiveText,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              AppPrimaryButton(
                label: 'Concluí esta tarefa',
                icon: Icons.check_circle_outline_rounded,
                isLoading: concluindo,
                onPressed: onConcluir,
              ),
          ],
        ),
      ),
    );
  }
}
