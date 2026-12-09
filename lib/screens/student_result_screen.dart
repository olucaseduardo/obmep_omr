import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/core/utils/date_formatter.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/app_shell.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

enum _QuestionFilter { todas, acertos, erros }

/// Implements Figma nodes:
/// - Desktop: 1:2098 ("Resultado do Estudante / Ver Prova — OMMC")
/// - Mobile:  1:2475 ("Resultado do Estudante Mobile — OMMC")
class StudentResultScreen extends StatefulWidget {
  const StudentResultScreen({super.key});

  @override
  State<StudentResultScreen> createState() => _StudentResultScreenState();
}

class _StudentResultScreenState extends State<StudentResultScreen> {
  _QuestionFilter _filter = _QuestionFilter.todas;

  List<QuestionComparison> _filteredAnswers(List<QuestionComparison> answers) {
    return switch (_filter) {
      _QuestionFilter.todas => answers,
      _QuestionFilter.acertos => answers.where((a) => a.isCorrect).toList(),
      _QuestionFilter.erros => answers.where((a) => !a.isCorrect).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final fallbackList = controller.rankingForLevel(controller.selectedRankingLevel);
    final student = controller.selectedStudentResult ?? fallbackList.firstOrNull;

    if (student == null) {
      return AppShell(
        currentRoute: AppRoute.studentResult,
        mobileTopBar: MobileTopHeader(
          title: 'Resultado da prova',
          subtitle: 'OMMC 2026',
          onBack: () => controller.navigateTo(AppRoute.ranking),
        ),
        desktopBody: OmmcCard(
          child: Center(
            child: Text(
              'Nenhum resultado de estudante disponível para este nível.',
              style: AppTypography.body(color: AppColors.inkSecondary),
            ),
          ),
        ),
        mobileBody: OmmcCard(
          child: Center(
            child: Text(
              'Nenhum resultado de estudante disponível para este nível.',
              style: AppTypography.body(color: AppColors.inkSecondary),
            ),
          ),
        ),
      );
    }

    final levelRanking = controller.rankingForLevel(student.level);
    final rank = levelRanking.isEmpty
        ? 1
        : (levelRanking.indexWhere((s) => s.id == student.id) + 1)
            .clamp(1, levelRanking.length);
    final answers = _filteredAnswers(student.answers);

    return AppShell(
      currentRoute: AppRoute.studentResult,
      mobileTopBar: MobileTopHeader(
        title: 'Resultado da prova',
        subtitle: 'OMMC 2026 • Nível ${student.level}',
        onBack: () => controller.navigateTo(AppRoute.ranking),
        trailing: OmmcStatusBadge(
          label: '$rankº Lugar',
          tone: BadgeTone.primarySoft,
        ),
      ),
      desktopBody: _buildDesktop(controller, student, rank, answers),
      mobileBody: _buildMobile(controller, student, answers),
    );
  }

  Widget _buildDesktop(
    AppController controller,
    StudentResultModel student,
    int rank,
    List<QuestionComparison> answers,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Back link
        InkWell(
          onTap: () => controller.navigateTo(AppRoute.ranking),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FigmaIcon(AppIcons.arrowBackGreen, size: 18),
              const SizedBox(width: 6),
              Text(
                'Voltar para o ranking',
                style: AppTypography.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Student Title Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(
                        student.studentName,
                        style: AppTypography.display(fontSize: 28),
                      ),
                      OmmcStatusBadge(
                        label: '$rankº Lugar • Nível ${student.level}',
                        tone: BadgeTone.primarySoft,
                        leadingIconAsset: AppIcons.trophyGreen,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'QR ${student.qrCode} • ${student.school} (${student.grade}) • Lote ${student.batchCode}'
                    '${student.createdAt != null ? ' • Lida em ${AppDateFormatter.full(student.createdAt)}' : ''}',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${student.formattedScore} / ${student.maxScore} pts',
              style: AppTypography.display(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        // 4 Summary KPI Cards
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Acertos',
                value: '${student.correctCount}',
                valueColor: AppColors.success,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _StatCard(
                label: 'Erros',
                value: '${student.errorCount}',
                valueColor: AppColors.error,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _StatCard(
                label: 'Em branco',
                value: '${student.blankCount}',
                valueColor: AppColors.inkPrimary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _StatCard(
                label: 'Aproveitamento',
                value: student.formattedAccuracy,
                valueColor: AppColors.inkPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),

        // Comparison Header + Filter Pills
        Row(
          children: [
            Expanded(
              child: Text(
                'Comparativo questão a questão',
                style: AppTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmmcFilterPill(
              label: 'Todas (${student.answers.length})',
              selected: _filter == _QuestionFilter.todas,
              onTap: () => setState(() => _filter = _QuestionFilter.todas),
            ),
            const SizedBox(width: 8),
            OmmcFilterPill(
              label: 'Acertos (${student.correctCount})',
              selected: _filter == _QuestionFilter.acertos,
              onTap: () => setState(() => _filter = _QuestionFilter.acertos),
            ),
            const SizedBox(width: 8),
            OmmcFilterPill(
              label: 'Erros (${student.errorCount})',
              selected: _filter == _QuestionFilter.erros,
              onTap: () => setState(() => _filter = _QuestionFilter.erros),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 4-Column Question Cards Grid
        LayoutBuilder(
          builder: (ctx, box) {
            final cols = box.maxWidth >= 760 ? 4 : 2;
            const spacing = 12.0;
            final itemWidth = (box.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final item in answers)
                  SizedBox(
                    width: itemWidth,
                    child: _QuestionGridCard(item: item),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMobile(
    AppController controller,
    StudentResultModel student,
    List<QuestionComparison> answers,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Student Summary Card
        OmmcCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                student.studentName,
                style: AppTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${student.school} • ${student.grade}',
                style: AppTypography.body(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'QR ${student.qrCode}'
                '${student.createdAt != null ? ' • ${AppDateFormatter.compact(student.createdAt)}' : ''}',
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 14),
              const Divider(color: AppColors.divider),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MiniMetricBox(
                      value: '${student.correctCount}',
                      label: 'Acertos',
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniMetricBox(
                      value: '${student.errorCount}',
                      label: student.errorCount == 1 ? 'Erro' : 'Erros',
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniMetricBox(
                      value: student.formattedScore,
                      label: 'Pontos',
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              OmmcFilterPill(
                label: 'Todas (${student.answers.length})',
                selected: _filter == _QuestionFilter.todas,
                onTap: () => setState(() => _filter = _QuestionFilter.todas),
              ),
              const SizedBox(width: 8),
              OmmcFilterPill(
                label: 'Acertos (${student.correctCount})',
                selected: _filter == _QuestionFilter.acertos,
                onTap: () => setState(() => _filter = _QuestionFilter.acertos),
              ),
              const SizedBox(width: 8),
              OmmcFilterPill(
                label: 'Erros (${student.errorCount})',
                selected: _filter == _QuestionFilter.erros,
                onTap: () => setState(() => _filter = _QuestionFilter.erros),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Text(
          'Gabarito comparado (YOLO26n)',
          style: AppTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),

        // Single-column Q01..Q20 rows
        for (final item in answers) ...[
          OmmcCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            borderColor: item.isCorrect ? AppColors.border : AppColors.error,
            borderWidth: item.isCorrect ? 1.0 : 1.5,
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    item.formattedNumber,
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: AppTypography.body(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                      children: [
                        const TextSpan(text: 'Marcada: '),
                        TextSpan(
                          text: item.marked,
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkPrimary,
                          ),
                        ),
                        const TextSpan(text: '  •  Oficial: '),
                        TextSpan(
                          text: item.official,
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                OmmcStatusBadge(
                  label: item.isCorrect ? 'Acerto' : 'Erro',
                  tone: item.isCorrect ? BadgeTone.success : BadgeTone.error,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return OmmcCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.body(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: AppTypography.display(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetricBox extends StatelessWidget {
  const _MiniMetricBox({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.display(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.body(
              fontSize: 11,
              color: AppColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionGridCard extends StatelessWidget {
  const _QuestionGridCard({required this.item});

  final QuestionComparison item;

  @override
  Widget build(BuildContext context) {
    return OmmcCard(
      padding: const EdgeInsets.all(14),
      borderColor: item.isCorrect ? AppColors.border : AppColors.error,
      borderWidth: item.isCorrect ? 1.0 : 1.5,
      child: Column(
        children: [
          Row(
            children: [
              Text(
                item.formattedNumber,
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              OmmcStatusBadge(
                label: item.isCorrect ? 'Acerto' : 'Erro',
                tone: item.isCorrect ? BadgeTone.success : BadgeTone.error,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: AppTypography.body(
                      fontSize: 12,
                      color: AppColors.inkSecondary,
                    ),
                    children: [
                      const TextSpan(text: 'Marcada: '),
                      TextSpan(
                        text: item.marked,
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: AppTypography.body(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                      children: [
                        const TextSpan(text: 'Oficial: '),
                        TextSpan(
                          text: item.official,
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
