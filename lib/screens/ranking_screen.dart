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
/// - Desktop: 1:1735 ("Ranking Geral — OMMC")
/// - Mobile:  1:1976 ("Ranking Mobile — OMMC")
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final level = controller.selectedRankingLevel;
    final allInLevel = controller.rankingForLevel(level);
    final filtered = controller.rankingForLevel(level, query: _searchQuery);
    final totalCount = controller.totalStudentsForLevel(level);

    return AppShell(
      currentRoute: AppRoute.ranking,
      mobileTopBar: MobileTopHeader(
        title: 'Ranking geral',
        subtitle: 'OMMC 2026 • IFMA Caxias',
        onBack: () => controller.navigateTo(AppRoute.home),
      ),
      desktopBody: _buildDesktop(controller, level, allInLevel, filtered, totalCount),
      mobileBody: _buildMobile(controller, level, allInLevel, filtered, totalCount),
    );
  }

  Widget _buildDesktop(
    AppController controller,
    int level,
    List<StudentResultModel> podiumPool,
    List<StudentResultModel> filtered,
    int totalCount,
  ) {
    final podium = podiumPool.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header + Level Pills
        Row(
          children: [
            Expanded(
              child: Text(
                'Ranking geral de pontuação',
                style: AppTypography.display(fontSize: 28),
              ),
            ),
            for (final lvl in const [1, 2, 3]) ...[
              if (lvl > 1) const SizedBox(width: 8),
              OmmcFilterPill(
                label: 'Nível $lvl',
                selected: level == lvl,
                onTap: () => controller.setRankingLevel(lvl),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        // Top 3 Podium Cards
        if (podium.isNotEmpty) ...[
          Row(
            children: [
              for (var i = 0; i < podium.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(
                  child: _PodiumCardDesktop(
                    rank: i + 1,
                    student: podium[i],
                    onOpen: () => controller.openStudentResult(podium[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 28),
        ],

        // Classification Header + Search
        Row(
          children: [
            Expanded(
              child: Text(
                'Classificação — Nível $level ($totalCount estudantes)',
                style: AppTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmmcSearchField(
              controller: _searchController,
              hintText: 'Buscar estudante ou escola',
              width: 248,
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Ranking Table
        OmmcCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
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
                    SizedBox(width: 64, child: Text('Pos.', style: _thStyle)),
                    Expanded(
                      flex: 3,
                      child: Text('Estudante', style: _thStyle),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text('Escola', style: _thStyle),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        'Acertos',
                        textAlign: TextAlign.right,
                        style: _thStyle,
                      ),
                    ),
                    SizedBox(
                      width: 64,
                      child: Text(
                        'Erros',
                        textAlign: TextAlign.right,
                        style: _thStyle,
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        'Branco',
                        textAlign: TextAlign.right,
                        style: _thStyle,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        'Pontuação',
                        textAlign: TextAlign.right,
                        style: _thStyle,
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: Text(
                        'Detalhes',
                        textAlign: TextAlign.right,
                        style: _thStyle,
                      ),
                    ),
                  ],
                ),
              ),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _searchQuery.trim().isEmpty
                        ? 'Nenhum estudante classificado neste nível ainda.'
                        : 'Nenhum estudante encontrado para "$_searchQuery".',
                    style: AppTypography.body(color: AppColors.inkSecondary),
                  ),
                )
              else
                for (var i = 0; i < filtered.length; i++) ...[
                  if (i > 0) const Divider(color: AppColors.divider),
                  _RankingTableRow(
                    rank: podiumPool.indexOf(filtered[i]) + 1,
                    student: filtered[i],
                    onOpen: () => controller.openStudentResult(filtered[i]),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobile(
    AppController controller,
    int level,
    List<StudentResultModel> podiumPool,
    List<StudentResultModel> filtered,
    int totalCount,
  ) {
    final leader = filtered.isNotEmpty ? filtered.first : null;
    final rest = filtered.length > 1 ? filtered.sublist(1) : const <StudentResultModel>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Level Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final lvl in const [1, 2, 3]) ...[
                if (lvl > 1) const SizedBox(width: 8),
                OmmcFilterPill(
                  label: 'Nível $lvl',
                  selected: level == lvl,
                  onTap: () => controller.setRankingLevel(lvl),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Search input
        OmmcSearchField(
          controller: _searchController,
          hintText: 'Buscar estudante ou escola',
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 14),

        // 1st Place Highlight Card
        if (leader != null) ...[
          OmmcCard(
            padding: const EdgeInsets.all(16),
            borderColor: AppColors.primary,
            borderWidth: 1.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: OmmcStatusBadge(
                        label: '1º Lugar • Nível $level',
                        tone: BadgeTone.primarySoft,
                        leadingIconAsset: AppIcons.trophyGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${leader.formattedScore} pts',
                      style: AppTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  leader.studentName,
                  style: AppTypography.display(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${leader.school} • ${leader.correctCount} acertos, ${leader.errorCount} ${leader.errorCount == 1 ? 'erro' : 'erros'}',
                  style: AppTypography.body(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '${leader.formattedAccuracy} de acerto',
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => controller.openStudentResult(leader),
                      child: Text(
                        'Ver prova',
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
          ),
          const SizedBox(height: 20),
        ],

        Text(
          'Classificação geral ($totalCount)',
          style: AppTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),

        if (filtered.isEmpty)
          OmmcCard(
            child: Center(
              child: Text(
                'Nenhum estudante encontrado.',
                style: AppTypography.body(color: AppColors.inkSecondary),
              ),
            ),
          )
        else
          for (final student in rest) ...[
            InkWell(
              onTap: () => controller.openStudentResult(student),
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              child: OmmcCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 38,
                      child: Text(
                        '#${(podiumPool.indexOf(student) + 1).toString().padLeft(2, '0')}',
                        style: AppTypography.mono(
                          fontSize: 13,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.studentName,
                            style: AppTypography.body(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${student.school} • ${student.correctCount}/${student.maxScore}'
                            '${student.createdAt != null ? ' • ${AppDateFormatter.compact(student.createdAt)}' : ''}',
                            style: AppTypography.body(
                              fontSize: 12,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      student.formattedScore,
                      style: AppTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  TextStyle get _thStyle => AppTypography.body(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.inkSecondary,
      );
}

class _PodiumCardDesktop extends StatelessWidget {
  const _PodiumCardDesktop({
    required this.rank,
    required this.student,
    required this.onOpen,
  });

  final int rank;
  final StudentResultModel student;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isFirst = rank == 1;
    return OmmcCard(
      padding: const EdgeInsets.all(20),
      borderColor: isFirst ? AppColors.primary : AppColors.border,
      borderWidth: isFirst ? 1.5 : 1.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OmmcStatusBadge(
                label: '$rankº Lugar',
                tone: isFirst ? BadgeTone.primarySoft : BadgeTone.neutral,
                leadingIconAsset: isFirst ? AppIcons.trophyGreen : null,
              ),
              const Spacer(),
              Text(
                student.formattedAccuracy,
                style: AppTypography.mono(
                  fontSize: 12,
                  color: AppColors.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            student.studentName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.display(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${student.school} • ${student.grade}',
            style: AppTypography.body(
              fontSize: 12,
              color: AppColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${student.correctCount} / ${student.maxScore} pts',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.display(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: isFirst ? AppColors.primary : AppColors.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onOpen,
                child: Text(
                  'Ver prova',
                  style: AppTypography.body(
                    fontSize: 12,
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

class _RankingTableRow extends StatelessWidget {
  const _RankingTableRow({
    required this.rank,
    required this.student,
    required this.onOpen,
  });

  final int rank;
  final StudentResultModel student;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isFirst = rank == 1;
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                '#${rank.toString().padLeft(2, '0')}',
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: isFirst ? FontWeight.w700 : FontWeight.w500,
                  color: isFirst ? AppColors.primary : AppColors.inkPrimary,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                student.studentName,
                style: AppTypography.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                student.school,
                style: AppTypography.body(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                '${student.correctCount}',
                textAlign: TextAlign.right,
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.success,
                ),
              ),
            ),
            SizedBox(
              width: 64,
              child: Text(
                '${student.errorCount}',
                textAlign: TextAlign.right,
                style: AppTypography.mono(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                '${student.blankCount}',
                textAlign: TextAlign.right,
                style: AppTypography.mono(
                  fontSize: 13,
                  color: AppColors.inkSecondary,
                ),
              ),
            ),
            SizedBox(
              width: 96,
              child: Text(
                student.formattedScore,
                textAlign: TextAlign.right,
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkPrimary,
                ),
              ),
            ),
            SizedBox(
              width: 80,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Abrir',
                  style: AppTypography.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
