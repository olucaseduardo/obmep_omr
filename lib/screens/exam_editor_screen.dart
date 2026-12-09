import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_icons.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/app_shell.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

/// Implements Figma nodes:
/// - Desktop: 1:556 ("Cadastro de Prova e Gabarito — OMMC")
/// - Mobile:  1:987 ("Cadastro de Prova Mobile — OMMC")
///
/// Persists exam metadata and official answer key (Q01..QN) to Cloud Firestore.
class ExamEditorScreen extends StatefulWidget {
  const ExamEditorScreen({super.key});

  @override
  State<ExamEditorScreen> createState() => _ExamEditorScreenState();
}

class _ExamEditorScreenState extends State<ExamEditorScreen> {
  late TextEditingController _titleController;
  late TextEditingController _dateController;
  late TextEditingController _questionsController;
  late TextEditingController _pointsController;
  late int _selectedLevel;
  late int _optionsCount;
  late Map<int, String> _answers;
  String? _loadedExamId;
  bool _saving = false;

  static const _levelAudiences = {
    1: 'Nível 1 (6º e 7º anos)',
    2: 'Nível 2 (8º e 9º anos)',
    3: 'Nível 3 (Ensino Médio)',
  };

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _dateController = TextEditingController();
    _questionsController = TextEditingController();
    _pointsController = TextEditingController();
    _selectedLevel = 2;
    _optionsCount = 5;
    _answers = {};
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final exam = context.read<AppController>().editingExam;
    if (_loadedExamId != exam.id) {
      _loadExam(exam);
    }
  }

  void _loadExam(ExamModel exam) {
    _loadedExamId = exam.id;
    _titleController.text = exam.title;
    _dateController.text = exam.applicationDate;
    _questionsController.text = '${exam.totalQuestions}';
    _pointsController.text =
        '${exam.pointsPerCorrect.toStringAsFixed(1).replaceAll('.', ',')} ponto';
    _selectedLevel = exam.level;
    _optionsCount = exam.optionsCount;
    _answers = Map<int, String>.from(exam.officialAnswers);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _dateController.dispose();
    _questionsController.dispose();
    _pointsController.dispose();
    super.dispose();
  }

  int get _totalQuestions {
    final parsed = int.tryParse(_questionsController.text.trim()) ?? 20;
    return parsed.clamp(5, 40);
  }

  List<String> get _optionLetters =>
      List.generate(_optionsCount, (i) => String.fromCharCode(65 + i));

  int get _filledCount {
    var count = 0;
    for (var q = 1; q <= _totalQuestions; q++) {
      if (_answers[q] != null && _optionLetters.contains(_answers[q])) {
        count++;
      }
    }
    return count;
  }

  Future<void> _handleSave() async {
    final controller = context.read<AppController>();
    final baseExam = controller.editingExam;
    final rawPoints = _pointsController.text
        .replaceAll('pontos', '')
        .replaceAll('ponto', '')
        .replaceAll(',', '.')
        .trim();
    final pts = double.tryParse(rawPoints) ?? 1.0;

    final audienceShort = switch (_selectedLevel) {
      1 => '6º e 7º anos',
      2 => '8º e 9º anos',
      _ => 'Ensino Médio',
    };

    final trimmedAnswers = <int, String>{};
    for (var q = 1; q <= _totalQuestions; q++) {
      if (_answers[q] != null) {
        trimmedAnswers[q] = _answers[q]!;
      }
    }

    setState(() => _saving = true);
    final updated = baseExam.copyWith(
      id: 'exam_nivel_$_selectedLevel',
      title: _titleController.text.trim().isEmpty
          ? 'OMMC 2026 — 1ª Fase (Nível $_selectedLevel)'
          : _titleController.text.trim(),
      level: _selectedLevel,
      audience: audienceShort,
      applicationDate: _dateController.text.trim(),
      totalQuestions: _totalQuestions,
      optionsCount: _optionsCount,
      pointsPerCorrect: pts,
      officialAnswers: trimmedAnswers,
    );

    final error = await controller.saveExam(updated);
    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error != null ? AppColors.error : AppColors.primary,
        content: Text(
          error ??
              (controller.firebaseEnabled
                  ? 'Prova e gabarito oficial salvos no Cloud Firestore!'
                  : 'Prova e gabarito oficial salvos (${trimmedAnswers.length}/$_totalQuestions questões).'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    return AppShell(
      currentRoute: AppRoute.exams,
      mobileTopBar: MobileTopHeader(
        title: 'Cadastrar prova',
        subtitle: 'IFMA • OMMC 2026',
        onBack: () => controller.navigateTo(AppRoute.home),
      ),
      desktopBody: _buildDesktop(controller),
      mobileBody: _buildMobile(controller),
    );
  }

  Widget _buildDesktop(AppController controller) {
    final total = _totalQuestions;
    final filled = _filledCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header
        Row(
          children: [
            Expanded(
              child: Text(
                'Cadastro de prova e gabarito oficial',
                style: AppTypography.display(fontSize: 28),
              ),
            ),
            OmmcOutlineButton(
              label: 'Cancelar',
              onPressed: () => controller.navigateTo(AppRoute.home),
            ),
            const SizedBox(width: 12),
            OmmcPrimaryButton(
              label: 'Salvar prova e gabarito',
              iconAsset: AppIcons.checkWhite,
              loading: _saving,
              onPressed: _handleSave,
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.border),
        const SizedBox(height: 22),

        // 2-Column Content
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: Dados da prova
            Expanded(
              flex: 4,
              child: _buildMetadataCard(isDesktop: true),
            ),
            const SizedBox(width: 20),

            // Right: Gabarito oficial (2-column Q01..Q20 grid)
            Expanded(
              flex: 6,
              child: OmmcCard(
                padding: const EdgeInsets.all(22),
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
                                'Gabarito oficial (Q01 a Q${total.toString().padLeft(2, '0')})',
                                style: AppTypography.display(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Clique em uma alternativa para alterar a resposta oficial',
                                style: AppTypography.body(
                                  fontSize: 12,
                                  color: AppColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OmmcStatusBadge(
                          label: '$filled / $total preenchidas',
                          tone: BadgeTone.primarySoft,
                          monospace: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: AppColors.divider),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (ctx, box) {
                        final itemWidth = (box.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            for (var q = 1; q <= total; q++)
                              SizedBox(
                                width: itemWidth,
                                child: _QuestionBubbleRow(
                                  questionNumber: q,
                                  options: _optionLetters,
                                  selected: _answers[q],
                                  onSelect: (letter) =>
                                      setState(() => _answers[q] = letter),
                                ),
                              ),
                          ],
                        );
                      },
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

  Widget _buildMobile(AppController controller) {
    final total = _totalQuestions;
    final filled = _filledCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMetadataCard(isDesktop: false),
        const SizedBox(height: 16),

        // Gabarito oficial single-column
        OmmcCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Gabarito oficial',
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OmmcStatusBadge(
                    label: '$filled/$total',
                    tone: BadgeTone.primarySoft,
                    monospace: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(color: AppColors.divider),
              const SizedBox(height: 12),
              for (var q = 1; q <= total; q++) ...[
                _QuestionBubbleRow(
                  questionNumber: q,
                  options: _optionLetters,
                  selected: _answers[q],
                  onSelect: (letter) => setState(() => _answers[q] = letter),
                ),
                if (q < total) const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        OmmcPrimaryButton(
          label: 'Salvar prova e gabarito',
          iconAsset: AppIcons.checkWhite,
          expanded: true,
          loading: _saving,
          onPressed: _handleSave,
        ),
      ],
    );
  }

  Widget _buildMetadataCard({required bool isDesktop}) {
    final controller = context.read<AppController>();

    return OmmcCard(
      padding: EdgeInsets.all(isDesktop ? 22 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Dados da prova',
                style: AppTypography.display(
                  fontSize: isDesktop ? 18 : 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              const OmmcStatusBadge(
                label: 'RF01',
                tone: BadgeTone.primarySoft,
                monospace: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 16),

          _FieldLabel('Título da prova'),
          const SizedBox(height: 6),
          TextField(
            controller: _titleController,
            style: AppTypography.body(fontSize: 13),
          ),
          const SizedBox(height: 14),

          // Row: Nível + Data
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(isDesktop ? 'Nível / Público' : 'Nível'),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedLevel,
                      isExpanded: true,
                      icon: const FigmaIcon(AppIcons.chevronDown, size: 18),
                      style: AppTypography.body(fontSize: 13),
                      items: [1, 2, 3].map((lvl) {
                        return DropdownMenuItem(
                          value: lvl,
                          child: Text(
                            isDesktop ? _levelAudiences[lvl]! : 'Nível $lvl',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (lvl) {
                        if (lvl == null) return;
                        final existing = controller.exams
                            .where((e) => e.level == lvl)
                            .firstOrNull;
                        setState(() {
                          if (existing != null) {
                            _loadExam(existing);
                          } else {
                            _selectedLevel = lvl;
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(isDesktop ? 'Data da aplicação' : 'Data'),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _dateController,
                      style: AppTypography.mono(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Row: Total de questões + Alternativas
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(isDesktop ? 'Total de questões' : 'Questões'),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _questionsController,
                      keyboardType: TextInputType.number,
                      style: AppTypography.mono(fontSize: 13),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel(isDesktop ? 'Alternativas' : 'Opções'),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: _optionsCount,
                      isExpanded: true,
                      icon: const FigmaIcon(AppIcons.chevronDown, size: 18),
                      style: AppTypography.body(fontSize: 13),
                      items: [
                        DropdownMenuItem(
                          value: 5,
                          child: Text(
                            isDesktop ? '5 opções (A até E)' : 'A até E',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 4,
                          child: Text(
                            isDesktop ? '4 opções (A até D)' : 'A até D',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _optionsCount = v);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (isDesktop) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel('Identificação'),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppTheme.cardRadius),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          'QR Code por estudante',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(
                            fontSize: 13,
                            color: AppColors.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel('Pontos por acerto'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _pointsController,
                        style: AppTypography.mono(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 16),

          // YOLO26n compatibility notice
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.sidebar,
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: FigmaIcon(AppIcons.qrCodeCard, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isDesktop
                        ? 'Modelo de cartão compatível com YOLO26n ($_totalQuestions questões × $_optionsCount bolhas) e leitura automática do QR Code do aluno.'
                        : 'QR Code por estudante • 1.0 ponto/acerto',
                    style: AppTypography.body(
                      fontSize: 12,
                      color: AppColors.inkSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTypography.body(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.inkPrimary,
      ),
    );
  }
}

class _QuestionBubbleRow extends StatelessWidget {
  const _QuestionBubbleRow({
    required this.questionNumber,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final int questionNumber;
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              'Q${questionNumber.toString().padLeft(2, '0')}',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.inkPrimary,
              ),
            ),
          ),
          const Spacer(),
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _BubbleOption(
              letter: options[i],
              selected: selected == options[i],
              onTap: () => onSelect(options[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _BubbleOption extends StatelessWidget {
  const _BubbleOption({
    required this.letter,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          letter,
          style: AppTypography.body(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
