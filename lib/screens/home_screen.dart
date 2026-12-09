import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/core/utils/date_formatter.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/app_shell.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

/// Implements Figma nodes:
/// - Desktop: 1:50 ("Home — Painel de Correção OMMC")
/// - Mobile:  1:379 ("Home Mobile — Painel de Correção OMMC")
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatPtInt(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final posFromRight = s.length - i;
      buf.write(s[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write('.');
      }
    }
    return buf.toString();
  }

  List<BatchModel> _filteredBatches(List<BatchModel> batches) {
    if (_searchQuery.trim().isEmpty) return batches;
    final q = _searchQuery.trim().toLowerCase();
    return batches.where((b) {
      return b.code.toLowerCase().contains(q) ||
          b.school.toLowerCase().contains(q) ||
          'nível ${b.level}'.contains(q);
    }).toList();
  }

  void _handleBatchAction(AppController controller, BatchModel batch) {
    switch (batch.status) {
      case BatchStatus.pendente:
        controller.navigateTo(AppRoute.review);
      case BatchStatus.corrigido:
        controller.setRankingLevel(batch.level);
        controller.navigateTo(AppRoute.ranking);
      case BatchStatus.qrIlegivel:
      case BatchStatus.processando:
        controller.navigateTo(AppRoute.uploadStates);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final batches = _filteredBatches(controller.batches);

    return AppShell(
      currentRoute: AppRoute.home,
      brandSubtitle: 'Caxias • Edição 2026',
      showBrandRedDot: false,
      mobileTopBar: const MobileTopHeader(
        title: 'OMMC Gabaritos',
        subtitle: 'IFMA • Caxias 2026',
        showLogo: true,
      ),
      desktopBody: _buildDesktop(context, controller, batches),
      mobileBody: _buildMobile(context, controller, batches),
    );
  }

  Widget _buildDesktop(
    BuildContext context,
    AppController controller,
    List<BatchModel> batches,
  ) {
    final pctStr =
        controller.correctedPercent.toStringAsFixed(1).replaceAll('.', ',');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header
        Row(
          children: [
            Expanded(
              child: Text(
                'Visão Geral',
                style: AppTypography.display(fontSize: 28),
              ),
            ),
            OmmcOutlineButton(
              label: 'Cadastrar prova',
              iconAsset: AppIcons.plus,
              onPressed: () => controller.navigateTo(AppRoute.exams),
            ),
            const SizedBox(width: 12),
            OmmcPrimaryButton(
              label: 'Enviar fotos de gabaritos',
              iconAsset: AppIcons.uploadDocWhite,
              onPressed: () => controller.navigateTo(AppRoute.uploadStates),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        // 3 KPI Cards
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Gabaritos corrigidos',
                iconAsset: AppIcons.checkCircleGreen,
                value: _formatPtInt(controller.totalCorrectedCards),
                trailingText:
                    '$pctStr% de ${_formatPtInt(controller.totalExpectedCards)}',
                trailingColor: AppColors.success,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _KpiCard(
                label: 'Marcações ambíguas',
                iconAsset: AppIcons.warningTriangleAmber,
                value: '${controller.totalAmbiguousCount}',
                trailingText: 'Revisar agora',
                trailingColor: AppColors.primary,
                onTrailingTap: () => controller.navigateTo(AppRoute.review),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _KpiCard(
                label: 'Escolas com QR Code lido',
                iconAsset: AppIcons.qrCodeRed,
                value:
                    '${controller.schoolsWithQrRead}/${controller.totalSchools}',
                trailingText: 'Leitura por QR Code ativa',
                trailingColor: AppColors.inkSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),

        // Provas ativas
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Provas ativas — OMMC 2026',
              style: AppTypography.display(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            InkWell(
              onTap: () => controller.navigateTo(AppRoute.exams),
              child: Text(
                'Gerenciar gabaritos oficiais',
                style: AppTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (controller.exams.isEmpty)
          OmmcCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nenhuma prova cadastrada ainda',
                        style: AppTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cadastre uma prova e seu gabarito oficial para começar a corrigir lotes.',
                        style: AppTypography.body(
                          fontSize: 13,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                OmmcPrimaryButton(
                  label: 'Cadastrar primeira prova',
                  onPressed: () => controller.navigateTo(AppRoute.exams),
                ),
              ],
            ),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < controller.exams.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(
                  child: _ExamLevelCardDesktop(
                    exam: controller.exams[i],
                    onUpload: () => controller.navigateTo(AppRoute.uploadStates),
                    onReview: () => controller.navigateTo(AppRoute.review),
                    onTapCard: () => controller.navigateTo(
                      AppRoute.exams,
                      examToEdit: controller.exams[i],
                    ),
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: 28),

        // Lotes recentes header + search
        Row(
          children: [
            Expanded(
              child: Text(
                'Lotes de gabaritos enviados recentemente',
                style: AppTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmmcSearchField(
              controller: _searchController,
              hintText: 'Filtrar por escola ou lote',
              width: 248,
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Batches Table
        OmmcCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              // Table Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                decoration: const BoxDecoration(
                  color: AppColors.sidebar,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppTheme.cardRadius - 1),
                  ),
                  border: Border(
                    bottom: BorderSide(color: AppColors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text('Lote', style: _tableHeaderStyle),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text('Escola / Nível', style: _tableHeaderStyle),
                    ),
                    SizedBox(
                      width: 80,
                      child: Text(
                        'Cartões',
                        textAlign: TextAlign.right,
                        style: _tableHeaderStyle,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        'Ambíguas',
                        textAlign: TextAlign.right,
                        style: _tableHeaderStyle,
                      ),
                    ),
                    const SizedBox(width: 24),
                    SizedBox(
                      width: 130,
                      child: Text('Status', style: _tableHeaderStyle),
                    ),
                    SizedBox(
                      width: 80,
                      child: Text(
                        'Ação',
                        textAlign: TextAlign.right,
                        style: _tableHeaderStyle,
                      ),
                    ),
                  ],
                ),
              ),
              if (batches.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _searchQuery.trim().isEmpty
                        ? 'Nenhum lote de gabaritos enviado ainda.'
                        : 'Nenhum lote encontrado para "$_searchQuery".',
                    style: AppTypography.body(color: AppColors.inkSecondary),
                  ),
                )
              else
                for (var i = 0; i < batches.length; i++) ...[
                  if (i > 0) const Divider(color: AppColors.divider),
                  _BatchTableRow(
                    batch: batches[i],
                    onAction: () => _handleBatchAction(controller, batches[i]),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobile(
    BuildContext context,
    AppController controller,
    List<BatchModel> batches,
  ) {
    final pctStr =
        controller.correctedPercent.toStringAsFixed(1).replaceAll('.', ',');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Visão geral da correção',
          style: AppTypography.display(fontSize: 22),
        ),
        const SizedBox(height: 14),

        // Stacked CTA buttons
        OmmcPrimaryButton(
          label: 'Enviar fotos de gabaritos',
          iconAsset: AppIcons.uploadDocWhite,
          expanded: true,
          onPressed: () => controller.navigateTo(AppRoute.uploadStates),
        ),
        const SizedBox(height: 10),
        OmmcOutlineButton(
          label: 'Cadastrar prova',
          iconAsset: AppIcons.plus,
          expanded: true,
          onPressed: () => controller.navigateTo(AppRoute.exams),
        ),
        const SizedBox(height: 16),

        // Full-width main KPI
        _KpiCard(
          label: 'Gabaritos corrigidos',
          iconAsset: AppIcons.checkCircleGreen,
          value: _formatPtInt(controller.totalCorrectedCards),
          trailingText:
              '$pctStr% de ${_formatPtInt(controller.totalExpectedCards)}',
          trailingColor: AppColors.success,
        ),
        const SizedBox(height: 12),

        // 2 Half-width KPIs
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Ambíguas',
                iconAsset: AppIcons.warningTriangleAmber,
                value: '${controller.totalAmbiguousCount}',
                trailingText: 'Revisar',
                trailingColor: AppColors.primary,
                compact: true,
                onTrailingTap: () => controller.navigateTo(AppRoute.review),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Escolas',
                iconAsset: AppIcons.qrCodeGreen,
                value:
                    '${controller.schoolsWithQrRead}/${controller.totalSchools}',
                trailingText: controller.totalSchools > 0
                    ? '${((controller.schoolsWithQrRead / controller.totalSchools) * 100).toStringAsFixed(1).replaceAll('.', ',')}%'
                    : '0,0%',
                trailingColor: AppColors.inkMuted,
                compact: true,
                monospaceTrailing: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // Provas ativas
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Provas ativas',
              style: AppTypography.display(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            InkWell(
              onTap: () => controller.navigateTo(AppRoute.exams),
              child: Text(
                'Gabaritos',
                style: AppTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (controller.exams.isEmpty)
          OmmcCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nenhuma prova cadastrada',
                  style: AppTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Toque em "Cadastrar prova" acima para registrar seu primeiro gabarito oficial.',
                  style: AppTypography.body(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          for (final exam in controller.exams) ...[
            _ExamLevelCardMobile(
              exam: exam,
              onUpload: () => controller.navigateTo(AppRoute.uploadStates),
              onReview: () => controller.navigateTo(AppRoute.review),
              onTapCard: () =>
                  controller.navigateTo(AppRoute.exams, examToEdit: exam),
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 10),

        // Lotes recentes
        Row(
          children: [
            Expanded(
              child: Text(
                'Lotes recentes',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${batches.length} pacotes',
              style: AppTypography.body(
                fontSize: 12,
                color: AppColors.inkSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (batches.isEmpty)
          OmmcCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Nenhum lote enviado ainda.',
              style: AppTypography.body(
                fontSize: 13,
                color: AppColors.inkSecondary,
              ),
            ),
          )
        else
          for (final batch in batches) ...[
            _BatchMobileCard(
              batch: batch,
              onAction: () => _handleBatchAction(controller, batch),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  TextStyle get _tableHeaderStyle => AppTypography.body(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.inkSecondary,
      );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.iconAsset,
    required this.value,
    required this.trailingText,
    required this.trailingColor,
    this.compact = false,
    this.monospaceTrailing = false,
    this.onTrailingTap,
  });

  final String label;
  final String iconAsset;
  final String value;
  final String trailingText;
  final Color trailingColor;
  final bool compact;
  final bool monospaceTrailing;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return OmmcCard(
      padding: EdgeInsets.all(compact ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
              FigmaIcon(iconAsset, size: compact ? 18 : 20),
            ],
          ),
          SizedBox(height: compact ? 10 : 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: AppTypography.display(
                  fontSize: compact ? 22 : 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Flexible(
                child: InkWell(
                  onTap: onTrailingTap,
                  child: Text(
                    trailingText,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: monospaceTrailing
                        ? AppTypography.mono(
                            fontSize: 12,
                            color: trailingColor,
                          )
                        : AppTypography.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: trailingColor,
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

class _ExamLevelCardDesktop extends StatelessWidget {
  const _ExamLevelCardDesktop({
    required this.exam,
    required this.onUpload,
    required this.onReview,
    required this.onTapCard,
  });

  final ExamModel exam;
  final VoidCallback onUpload;
  final VoidCallback onReview;
  final VoidCallback onTapCard;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTapCard,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: OmmcCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  exam.levelLabel,
                  style: AppTypography.display(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${exam.totalQuestions} questões',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${exam.audience} • Gabarito oficial cadastrado'
              '${exam.updatedAt != null ? ' • ${AppDateFormatter.compact(exam.updatedAt)}' : ''}',
              style: AppTypography.body(
                fontSize: 12,
                color: AppColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Progresso de leitura',
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      fontSize: 12,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${exam.readCount} / ${exam.expectedCount}',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OmmcProgressBar(value: exam.progress),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OmmcPrimaryButton(
                  label: 'Enviar fotos',
                  fontSize: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  onPressed: onUpload,
                ),
                OmmcOutlineButton(
                  label: 'Revisar (${exam.pendingReviewCount})',
                  fontSize: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  onPressed: onReview,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExamLevelCardMobile extends StatelessWidget {
  const _ExamLevelCardMobile({
    required this.exam,
    required this.onUpload,
    required this.onReview,
    required this.onTapCard,
  });

  final ExamModel exam;
  final VoidCallback onUpload;
  final VoidCallback onReview;
  final VoidCallback onTapCard;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTapCard,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: OmmcCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.levelLabel,
                        style: AppTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${exam.audience} • ${exam.totalQuestions} questões',
                        style: AppTypography.body(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${exam.readCount}/${exam.expectedCount}',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OmmcProgressBar(value: exam.progress),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OmmcPrimaryButton(
                    label: 'Enviar fotos',
                    fontSize: 13,
                    expanded: true,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    onPressed: onUpload,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OmmcOutlineButton(
                    label: 'Revisar (${exam.pendingReviewCount})',
                    fontSize: 13,
                    expanded: true,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: onReview,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchTableRow extends StatelessWidget {
  const _BatchTableRow({
    required this.batch,
    required this.onAction,
  });

  final BatchModel batch;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final tone = switch (batch.status) {
      BatchStatus.pendente => BadgeTone.warning,
      BatchStatus.corrigido => BadgeTone.success,
      BatchStatus.qrIlegivel => BadgeTone.error,
      BatchStatus.processando => BadgeTone.primarySoft,
    };

    final ambiguousColor = switch (batch.status) {
      BatchStatus.qrIlegivel => AppColors.error,
      BatchStatus.pendente => AppColors.warning,
      _ => AppColors.inkSecondary,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch.code,
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary,
                  ),
                ),
                if (batch.createdAt != null)
                  Text(
                    AppDateFormatter.compact(batch.createdAt),
                    style: AppTypography.mono(
                      fontSize: 10,
                      color: AppColors.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              batch.schoolAndLevel,
              style: AppTypography.body(fontSize: 13),
            ),
          ),
          SizedBox(
            width: 80,
            child: Text(
              '${batch.cardsCount}',
              textAlign: TextAlign.right,
              style: AppTypography.mono(fontSize: 13),
            ),
          ),
          SizedBox(
            width: 96,
            child: Text(
              '${batch.ambiguousCount}',
              textAlign: TextAlign.right,
              style: AppTypography.mono(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ambiguousColor,
              ),
            ),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 130,
            child: Align(
              alignment: Alignment.centerLeft,
              child: OmmcStatusBadge(
                label: batch.statusLabel,
                tone: tone,
                showDot: true,
              ),
            ),
          ),
          SizedBox(
            width: 80,
            child: Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: onAction,
                child: Text(
                  batch.actionLabel,
                  style: AppTypography.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BatchMobileCard extends StatelessWidget {
  const _BatchMobileCard({
    required this.batch,
    required this.onAction,
  });

  final BatchModel batch;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final tone = switch (batch.status) {
      BatchStatus.pendente => BadgeTone.warning,
      BatchStatus.corrigido => BadgeTone.success,
      BatchStatus.qrIlegivel => BadgeTone.error,
      BatchStatus.processando => BadgeTone.primarySoft,
    };

    final meta = switch (batch.status) {
      BatchStatus.pendente =>
        '${batch.cardsCount} cartões • ${batch.ambiguousCount} ambíguas',
      BatchStatus.corrigido =>
        '${batch.cardsCount} cartões • ${batch.accuracyPercent.toStringAsFixed(1).replaceAll('.', ',')}%',
      BatchStatus.qrIlegivel =>
        '${batch.cardsCount} cartões • ${batch.qrErrorsCount} erros QR',
      BatchStatus.processando =>
        '${batch.processedCount}/${batch.cardsCount} cartões',
    };

    return OmmcCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                batch.code,
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              OmmcStatusBadge(
                label: batch.statusLabel,
                tone: tone,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            batch.schoolAndLevel,
            style: AppTypography.body(fontSize: 13, color: AppColors.inkPrimary),
          ),
          if (batch.createdAt != null) ...[
            const SizedBox(height: 3),
            Text(
              'Leitura em ${AppDateFormatter.full(batch.createdAt)}',
              style: AppTypography.mono(
                fontSize: 11,
                color: AppColors.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  meta,
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
              InkWell(
                onTap: onAction,
                child: Text(
                  batch.actionLabel,
                  style: AppTypography.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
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
