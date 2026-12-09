import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/core/utils/date_formatter.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/app_shell.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

enum _ReviewFilter { todas, rasuras, emBranco }

/// Implements Figma nodes:
/// - Desktop: 1:1369 ("Revisão de Marcações Ambíguas — OMMC")
/// - Mobile:  1:1595 ("Revisão Mobile — OMMC")
///
/// Saves human audit resolutions directly to Cloud Firestore (`reviews` collection).
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  _ReviewFilter _filter = _ReviewFilter.todas;
  String? _selectedReviewId;
  String _chosenAnswer = 'B';

  List<ReviewItemModel> _filteredQueue(List<ReviewItemModel> pending) {
    return switch (_filter) {
      _ReviewFilter.todas => pending,
      _ReviewFilter.rasuras =>
        pending.where((r) => r.issueType == ReviewIssueType.rasura).toList(),
      _ReviewFilter.emBranco =>
        pending.where((r) => r.issueType == ReviewIssueType.emBranco).toList(),
    };
  }

  ReviewItemModel? _resolveSelected(List<ReviewItemModel> queue) {
    if (queue.isEmpty) return null;
    final found = queue.where((r) => r.id == _selectedReviewId).firstOrNull;
    if (found != null) return found;
    final first = queue.first;
    _selectedReviewId = first.id;
    _chosenAnswer = first.suggestedAnswer;
    return first;
  }

  void _selectItem(ReviewItemModel item) {
    setState(() {
      _selectedReviewId = item.id;
      _chosenAnswer = item.suggestedAnswer;
    });
  }

  void _skipItem(List<ReviewItemModel> queue, ReviewItemModel current) {
    if (queue.length <= 1) return;
    final idx = queue.indexWhere((r) => r.id == current.id);
    final next = queue[(idx + 1) % queue.length];
    _selectItem(next);
  }

  Future<void> _confirmItem(
    AppController controller,
    List<ReviewItemModel> queue,
    ReviewItemModel current,
  ) async {
    final idx = queue.indexWhere((r) => r.id == current.id);
    final nextId = queue.length > 1
        ? queue[(idx + 1) % queue.length].id
        : null;

    final error = await controller.resolveReviewItem(
      item: current,
      finalAnswer: _chosenAnswer,
    );

    if (!mounted) return;
    setState(() {
      _selectedReviewId = nextId;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error != null ? AppColors.error : AppColors.primary,
        content: Text(
          error ??
              '${current.studentName} (${current.formattedQuestion}) confirmada como '
                  '${_chosenAnswer == 'ANULAR' ? 'Anulada / Em branco' : 'alternativa $_chosenAnswer'}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final queue = _filteredQueue(controller.pendingReviews);
    final active = _resolveSelected(queue);

    return AppShell(
      currentRoute: AppRoute.review,
      mobileTopBar: MobileTopHeader(
        title: 'Revisão de rasuras',
        subtitle: '${controller.totalAmbiguousCount} pendentes • YOLO26n',
        onBack: () => controller.navigateTo(AppRoute.home),
      ),
      desktopBody: _buildDesktop(controller, queue, active),
      mobileBody: _buildMobile(controller, queue, active),
    );
  }

  Widget _buildDesktop(
    AppController controller,
    List<ReviewItemModel> queue,
    ReviewItemModel? active,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Revisão de marcações ambíguas',
                style: AppTypography.display(fontSize: 28),
              ),
            ),
            OmmcFilterPill(
              label: 'Todas (${controller.totalAmbiguousCount})',
              selected: _filter == _ReviewFilter.todas,
              onTap: () => setState(() => _filter = _ReviewFilter.todas),
            ),
            const SizedBox(width: 8),
            OmmcFilterPill(
              label: 'Rasuras (${controller.rasurasCount})',
              selected: _filter == _ReviewFilter.rasuras,
              onTap: () => setState(() => _filter = _ReviewFilter.rasuras),
            ),
            const SizedBox(width: 8),
            OmmcFilterPill(
              label: 'Em branco (${controller.emBrancoCount})',
              selected: _filter == _ReviewFilter.emBranco,
              onTap: () => setState(() => _filter = _ReviewFilter.emBranco),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        if (active == null)
          _buildEmptyState(controller)
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Queue Card
              Expanded(
                flex: 4,
                child: OmmcCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Fila de revisão',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${controller.totalAmbiguousCount} pendentes',
                            style: AppTypography.mono(
                              fontSize: 12,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 14),
                      for (var i = 0; i < queue.length; i++) ...[
                        _QueueItemCard(
                          item: queue[i],
                          selected: queue[i].id == active.id,
                          onTap: () => _selectItem(queue[i]),
                        ),
                        if (i < queue.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),

              // Right Detail Panel
              Expanded(
                flex: 6,
                child: OmmcCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${active.studentName} — Questão ${active.questionNumber.toString().padLeft(2, '0')}',
                        style: AppTypography.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'QR ${active.qrCode} • Lote ${active.batchCode} • Nível ${active.level}'
                        '${active.createdAt != null ? ' • ${AppDateFormatter.compact(active.createdAt)}' : ''}',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OmmcStatusBadge(
                        label: active.alertLabel,
                        tone: active.issueType == ReviewIssueType.rasura
                            ? BadgeTone.warning
                            : BadgeTone.neutral,
                        leadingIconAsset:
                            active.issueType == ReviewIssueType.rasura
                                ? AppIcons.warningTriangleSmall
                                : null,
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 16),

                      // OMR Crop Box
                      _OmrCropViewer(item: active, compact: false),
                      const SizedBox(height: 20),

                      // Decision Header
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Definir resposta final do estudante',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Gabarito oficial: ${active.officialAnswer}',
                            style: AppTypography.mono(
                              fontSize: 12,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // A B C D E + Anular / Em branco
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final letter in const ['A', 'B', 'C', 'D', 'E'])
                            _ChoiceTile(
                              label: letter,
                              selected: _chosenAnswer == letter,
                              width: 48,
                              onTap: () =>
                                  setState(() => _chosenAnswer = letter),
                            ),
                          _ChoiceTile(
                            label: 'Anular / Em branco',
                            selected: _chosenAnswer == 'ANULAR',
                            isNeutralFill: true,
                            onTap: () =>
                                setState(() => _chosenAnswer = 'ANULAR'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(color: AppColors.divider),
                      const SizedBox(height: 16),

                      // Footer Actions
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            OmmcOutlineButton(
                              label: 'Pular item',
                              onPressed: () => _skipItem(queue, active),
                            ),
                            OmmcPrimaryButton(
                              label: 'Confirmar e ir para próxima',
                              iconAsset: AppIcons.checkWhite,
                              onPressed: () =>
                                  _confirmItem(controller, queue, active),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildMobile(
    AppController controller,
    List<ReviewItemModel> queue,
    ReviewItemModel? active,
  ) {
    final upcoming =
        active == null ? const <ReviewItemModel>[] : queue.where((q) => q.id != active.id).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              OmmcFilterPill(
                label: 'Todas (${controller.totalAmbiguousCount})',
                selected: _filter == _ReviewFilter.todas,
                onTap: () => setState(() => _filter = _ReviewFilter.todas),
              ),
              const SizedBox(width: 8),
              OmmcFilterPill(
                label: 'Rasuras (${controller.rasurasCount})',
                selected: _filter == _ReviewFilter.rasuras,
                onTap: () => setState(() => _filter = _ReviewFilter.rasuras),
              ),
              const SizedBox(width: 8),
              OmmcFilterPill(
                label: 'Em branco (${controller.emBrancoCount})',
                selected: _filter == _ReviewFilter.emBranco,
                onTap: () => setState(() => _filter = _ReviewFilter.emBranco),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (active == null)
          _buildEmptyState(controller)
        else ...[
          OmmcCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${active.studentName} • ${active.formattedQuestion}',
                            style: AppTypography.display(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'QR ${active.qrCode} • Nível ${active.level}'
                            '${active.createdAt != null ? ' • ${AppDateFormatter.compact(active.createdAt)}' : ''}',
                            style: AppTypography.mono(
                              fontSize: 11,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OmmcStatusBadge(
                      label: active.issueLabel,
                      tone: active.issueType == ReviewIssueType.rasura
                          ? BadgeTone.warning
                          : BadgeTone.neutral,
                      showDot: active.issueType == ReviewIssueType.rasura,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 14),

                _OmrCropViewer(item: active, compact: true),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Text(
                      'Resposta final',
                      style: AppTypography.body(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Oficial: ${active.officialAnswer}',
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    for (var i = 0; i < 5; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoiceTile(
                          label: String.fromCharCode(65 + i),
                          selected:
                              _chosenAnswer == String.fromCharCode(65 + i),
                          onTap: () => setState(
                            () => _chosenAnswer = String.fromCharCode(65 + i),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  child: _ChoiceTile(
                    label: 'Confirmar em branco / Anular',
                    selected: _chosenAnswer == 'ANULAR',
                    isNeutralFill: true,
                    onTap: () => setState(() => _chosenAnswer = 'ANULAR'),
                  ),
                ),
                const SizedBox(height: 14),

                OmmcPrimaryButton(
                  label: 'Confirmar e próxima',
                  iconAsset: AppIcons.checkWhite,
                  expanded: true,
                  onPressed: () => _confirmItem(controller, queue, active),
                ),
              ],
            ),
          ),

          if (upcoming.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Próximas na fila',
              style: AppTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            for (final next in upcoming) ...[
              InkWell(
                onTap: () => _selectItem(next),
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                child: OmmcCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              next.studentName,
                              style: AppTypography.body(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${next.school} • ${next.formattedQuestion}',
                              style: AppTypography.body(
                                fontSize: 12,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OmmcStatusBadge(
                        label: next.issueLabel,
                        tone: next.issueType == ReviewIssueType.rasura
                            ? BadgeTone.warning
                            : BadgeTone.neutral,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ],
    );
  }

  Widget _buildEmptyState(AppController controller) {
    return OmmcCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const FigmaIcon(AppIcons.emptyInbox, size: 22),
            ),
            const SizedBox(height: 14),
            Text(
              'Nenhuma marcação ambígua pendente',
              textAlign: TextAlign.center,
              style: AppTypography.display(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Todos os gabaritos enviados até agora já foram auditados.',
              textAlign: TextAlign.center,
              style: AppTypography.body(
                fontSize: 13,
                color: AppColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 18),
            OmmcPrimaryButton(
              label: 'Enviar novo lote',
              onPressed: () => controller.navigateTo(AppRoute.uploadStates),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueItemCard extends StatelessWidget {
  const _QueueItemCard({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ReviewItemModel item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.studentName,
                    style: AppTypography.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OmmcStatusBadge(
                  label: item.issueLabel,
                  tone: item.issueType == ReviewIssueType.rasura
                      ? BadgeTone.warning
                      : BadgeTone.neutral,
                  showDot: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.school} • Nível ${item.level}',
                    style: AppTypography.body(
                      fontSize: 11,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                ),
                Text(
                  '${item.formattedQuestion} • ${item.confidencePercent}%',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.primary : AppColors.inkSecondary,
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

class _OmrCropViewer extends StatelessWidget {
  const _OmrCropViewer({
    required this.item,
    required this.compact,
  });

  final ReviewItemModel item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final rowsToShow =
        compact ? item.cropRows.take(2).toList() : item.cropRows;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  compact ? 'Recorte YOLO26n' : 'Recorte da folha de respostas',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  compact
                      ? item.yoloDetectionSummary
                      : 'YOLO26n: ${item.yoloDetectionSummary}',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 11,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < rowsToShow.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _OmrCropRow(row: rowsToShow[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OmrCropRow extends StatelessWidget {
  const _OmrCropRow({required this.row});

  final BubbleRowCrop row;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: row.isHighlighted ? AppColors.warningSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: row.isHighlighted
            ? Border.all(color: AppColors.warning, width: 1.5)
            : null,
      ),
      child: Row(
        children: [
          Text(
            row.questionNumber.toString().padLeft(2, '0'),
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight:
                  row.isHighlighted ? FontWeight.w700 : FontWeight.w500,
              color: row.isHighlighted
                  ? AppColors.warningDark
                  : AppColors.inkSecondary,
            ),
          ),
          const Spacer(),
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _buildCropBubble(String.fromCharCode(65 + i)),
          ],
        ],
      ),
    );
  }

  Widget _buildCropBubble(String letter) {
    final isMarked = row.markedLetters.contains(letter);
    final isAmbiguous = row.ambiguousLetters.contains(letter);

    Color bg = AppColors.surface;
    Color border = AppColors.inkSecondary;
    Color text = AppColors.inkSecondary;

    if (isMarked && row.isHighlighted) {
      bg = AppColors.inkPrimary;
      border = AppColors.warning;
      text = Colors.white;
    } else if (isMarked) {
      bg = AppColors.inkBubble;
      border = AppColors.inkBubble;
      text = Colors.white;
    } else if (isAmbiguous) {
      bg = AppColors.warning;
      border = AppColors.warning;
      text = Colors.white;
    }

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: isMarked && row.isHighlighted ? 2 : 1),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: AppTypography.body(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.width,
    this.isNeutralFill = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double? width;
  final bool isNeutralFill;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? AppColors.primary
        : (isNeutralFill ? AppColors.surfaceVariant : AppColors.surface);
    final fg = selected ? Colors.white : AppColors.inkPrimary;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.body(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
