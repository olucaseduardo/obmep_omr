import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/core/utils/date_formatter.dart';
import 'package:ommc_gabaritos/services/debug_pdf_report_service.dart';
import 'package:ommc_gabaritos/services/omr_answer_reader_service.dart';
import 'package:ommc_gabaritos/services/yolo_tflite_service.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

/// Debug-only panel (`kDebugMode`) to validate loading and running inference
/// on `assets/models/best_custom.tflite` (Ultralytics YOLO26n).
class YoloDebugTesterCard extends StatefulWidget {
  const YoloDebugTesterCard({super.key});

  @override
  State<YoloDebugTesterCard> createState() => _YoloDebugTesterCardState();
}

class _YoloDebugTesterCardState extends State<YoloDebugTesterCard> {
  final _picker = ImagePicker();

  bool _running = false;
  bool _exportingPdf = false;
  double _confidenceThreshold = 0.25;
  YoloModelMetadata? _metadata;
  Uint8List? _lastImageBytes;
  String _lastSourceLabel = 'Folha de teste';
  SheetAnalysisResult? _lastResult;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _testLoadOnly() async {
    final yolo = context.read<AppController>().yoloService;
    setState(() {
      _running = true;
      _errorMessage = null;
      _statusMessage = 'Carregando assets/models/best_custom.tflite...';
    });
    try {
      final meta = await yolo.ensureLoaded();
      if (!mounted) return;
      setState(() {
        _metadata = meta;
        _statusMessage =
            'Modelo carregado em ${meta.loadTimeMs} ms • Entrada ${meta.inputShape} • Saída ${meta.outputShape}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Falha ao carregar TFLite: $e';
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runInferenceOnBytes(Uint8List bytes, String sourceLabel) async {
    final yolo = context.read<AppController>().yoloService;
    setState(() {
      _running = true;
      _errorMessage = null;
      _lastImageBytes = bytes;
      _lastSourceLabel = sourceLabel;
      _statusMessage = 'Executando inferência YOLO26n ($sourceLabel)...';
    });
    try {
      final result = await yolo.analyzeSheetBytes(
        bytes,
        confidenceThreshold: _confidenceThreshold,
      );
      if (!mounted) return;
      setState(() {
        _metadata = result.metadata;
        _lastResult = result;
        final omr = result.omrReading;
        final omrNote = omr == null
            ? ''
            : ' • OMR: ${omr.markedCount}/${omr.questions.length} lidas (${omr.processingTimeMs} ms)';
        final tsNote = result.analyzedAt != null
            ? '\nLeitura em ${AppDateFormatter.withSeconds(result.analyzedAt!)}'
            : '';
        _statusMessage =
            'Concluído em ${result.totalTimeMs} ms (pré: ${result.preprocessTimeMs} ms, YOLO: ${result.inferenceTimeMs} ms)$omrNote$tsNote';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erro na inferência TFLite: $e';
      });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runSyntheticSmokeTest() async {
    final syntheticPng = YoloTfliteService.generateSyntheticTestSheetPng();
    await _runInferenceOnBytes(syntheticPng, 'Folha sintética 640×840');
  }

  Future<void> _pickAndTest(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _runInferenceOnBytes(bytes, picked.name);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Não foi possível abrir a imagem: $e';
      });
    }
  }

  Future<void> _exportDebugPdf() async {
    final result = _lastResult;
    final imageBytes = _lastImageBytes;
    if (result == null || imageBytes == null) return;

    final exam = context.read<AppController>().editingExam;
    setState(() {
      _exportingPdf = true;
      _errorMessage = null;
    });

    try {
      final pdfBytes = await DebugPdfReportService.buildPdf(
        sourceImageBytes: imageBytes,
        result: result,
        officialAnswers: exam.officialAnswers,
        examLabel: exam.levelLabel,
        sourceLabel: _lastSourceLabel,
        generatedAt: result.analyzedAt,
      );
      final ts = DateTime.now().millisecondsSinceEpoch;
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'ommc_debug_omr_$ts.pdf',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            'PDF do teste gerado (${(pdfBytes.length / 1024).toStringAsFixed(1)} KB).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erro ao gerar/exportar PDF: $e';
      });
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  static Color _colorForClass(int classIndex) {
    return switch (classIndex) {
      0 => AppColors.primary, // answer_region
      1 => const Color(0xFF1D4ED8), // sheet_id_region
      2 => AppColors.warning, // personal_data
      3 => AppColors.error, // sign
      _ => AppColors.inkPrimary,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();

    final isMobilePlatform =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return OmmcCard(
      padding: const EdgeInsets.all(20),
      borderColor: AppColors.primary,
      borderWidth: 1.2,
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
                      'Teste Debug — Modelo TFLite (YOLO26n)',
                      style: AppTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'assets/models/best_custom.tflite • Visível somente em modo Debug',
                      style: AppTypography.mono(
                        fontSize: 11,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const OmmcStatusBadge(
                label: 'DEBUG',
                tone: BadgeTone.warning,
                monospace: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 14),

          // Action buttons
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OmmcOutlineButton(
                label: 'Carregar modelo',
                fontSize: 12,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                onPressed: _running ? null : _testLoadOnly,
              ),
              OmmcPrimaryButton(
                label: 'Smoke Test (Sintético)',
                fontSize: 12,
                loading: _running,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onPressed: _running ? null : _runSyntheticSmokeTest,
              ),
              OmmcOutlineButton(
                label: 'Testar com foto',
                fontSize: 12,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                onPressed:
                    _running ? null : () => _pickAndTest(ImageSource.gallery),
              ),
              if (isMobilePlatform)
                OmmcOutlineButton(
                  label: 'Usar câmera',
                  fontSize: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  onPressed:
                      _running ? null : () => _pickAndTest(ImageSource.camera),
                ),
              OmmcPrimaryButton(
                label: 'Exportar PDF',
                fontSize: 12,
                backgroundColor: AppColors.success,
                loading: _exportingPdf,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                onPressed: (_running ||
                        _exportingPdf ||
                        _lastResult == null ||
                        _lastImageBytes == null)
                    ? null
                    : _exportDebugPdf,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Confidence threshold slider
          Row(
            children: [
              Text(
                'Confiança mínima:',
                style: AppTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(_confidenceThreshold * 100).round()}%',
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              Expanded(
                child: Slider(
                  value: _confidenceThreshold,
                  min: 0.10,
                  max: 0.90,
                  divisions: 16,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _confidenceThreshold = v),
                  onChangeEnd: (_) {
                    if (_lastImageBytes != null && !_running) {
                      _runInferenceOnBytes(_lastImageBytes!, 'Reavaliação');
                    }
                  },
                ),
              ),
            ],
          ),

          // Status or Error feedback
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorSoft,
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                border: Border.all(color: AppColors.error),
              ),
              child: Text(
                _errorMessage!,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.errorDark,
                ),
              ),
            ),
          ] else if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.sidebar,
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                _statusMessage!,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.inkPrimary,
                ),
              ),
            ),
          ],

          // Tensor metadata summary
          if (_metadata != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OmmcStatusBadge(
                  label: 'Input ${_metadata!.inputShape}',
                  tone: BadgeTone.primarySoft,
                  monospace: true,
                ),
                OmmcStatusBadge(
                  label: 'Output ${_metadata!.outputShape}',
                  tone: BadgeTone.primarySoft,
                  monospace: true,
                ),
                OmmcStatusBadge(
                  label: 'Load ${_metadata!.loadTimeMs}ms',
                  tone: BadgeTone.neutral,
                  monospace: true,
                ),
              ],
            ),
          ],

          // Visual bounding box preview + detections list
          if (_lastResult != null && _lastImageBytes != null) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _RegionCheckChip(
                  label: 'answer_region',
                  detected: _lastResult!.hasAnswerRegion,
                ),
                _RegionCheckChip(
                  label: 'sheet_id_region',
                  detected: _lastResult!.hasSheetIdRegion,
                ),
                _RegionCheckChip(
                  label: 'personal_data',
                  detected: _lastResult!.hasPersonalData,
                ),
                _RegionCheckChip(
                  label: 'sign',
                  detected: _lastResult!.hasSignature,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340, maxWidth: 420),
                child: AspectRatio(
                  aspectRatio: _lastResult!.imageWidth /
                      (_lastResult!.imageHeight > 0
                          ? _lastResult!.imageHeight
                          : 1),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(_lastImageBytes!, fit: BoxFit.fill),
                        CustomPaint(
                          painter: _YoloBoxesPainter(
                            detections: _lastResult!.detections,
                            omrReading: _lastResult!.omrReading,
                            colorForClass: _colorForClass,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_lastResult!.detections.isEmpty)
              Text(
                'Nenhuma região detectada acima de ${(_confidenceThreshold * 100).round()}% de confiança. Teste com uma foto real de folha de gabarito ou reduza o limiar.',
                style: AppTypography.body(
                  fontSize: 12,
                  color: AppColors.inkSecondary,
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detecções (${_lastResult!.detections.length})',
                    style: AppTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final det in _lastResult!.detections) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(
                          color: _colorForClass(det.classIndex),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _colorForClass(det.classIndex),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${det.displayLabel} (${det.className})',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            det.formattedConfidence,
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _colorForClass(det.classIndex),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            if (_lastResult!.omrReading != null) ...[
              const SizedBox(height: 16),
              const Divider(color: AppColors.divider),
              const SizedBox(height: 14),
              _OmrDebugResultsSection(
                reading: _lastResult!.omrReading!,
                officialAnswers:
                    context.watch<AppController>().editingExam.officialAnswers,
                examTitle: context.watch<AppController>().editingExam.levelLabel,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _OmrDebugResultsSection extends StatelessWidget {
  const _OmrDebugResultsSection({
    required this.reading,
    required this.officialAnswers,
    required this.examTitle,
  });

  final OmrSheetReading reading;
  final Map<int, String> officialAnswers;
  final String examTitle;

  @override
  Widget build(BuildContext context) {
    final grading = reading.gradeAgainst(officialAnswers);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Leitura OMR da Região de Respostas (${reading.questions.length} questões)',
                style: AppTypography.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            OmmcStatusBadge(
              label: '${reading.processingTimeMs} ms',
              tone: BadgeTone.primarySoft,
              monospace: true,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OmmcStatusBadge(
              label: '${reading.markedCount} marcadas',
              tone: BadgeTone.success,
              monospace: true,
            ),
            OmmcStatusBadge(
              label: '${reading.ambiguousCount} rasuras',
              tone: reading.ambiguousCount > 0
                  ? BadgeTone.warning
                  : BadgeTone.neutral,
              monospace: true,
            ),
            OmmcStatusBadge(
              label: '${reading.blankCount} em branco',
              tone: BadgeTone.neutral,
              monospace: true,
            ),
            OmmcStatusBadge(
              label:
                  'vs $examTitle: ${grading.correctCount}/${grading.maxScore} acertos',
              tone: BadgeTone.primarySoft,
              monospace: true,
            ),
            OmmcStatusBadge(
              label: 'Otsu ${reading.otsuThreshold} / Ink ${reading.inkThreshold}',
              tone: BadgeTone.neutral,
              monospace: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final q in reading.questions) _OmrQuestionChip(reading: q),
          ],
        ),
      ],
    );
  }
}

class _OmrQuestionChip extends StatelessWidget {
  const _OmrQuestionChip({required this.reading});
  final OmrQuestionReading reading;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (reading.status) {
      OmrQuestionStatus.marked => (
          AppColors.successSoft,
          AppColors.success,
          AppColors.primaryDark,
        ),
      OmrQuestionStatus.ambiguous => (
          AppColors.warningSoft,
          AppColors.warning,
          AppColors.warningDark,
        ),
      OmrQuestionStatus.blank => (
          AppColors.surfaceVariant,
          AppColors.border,
          AppColors.inkSecondary,
        ),
    };

    return Container(
      width: 68,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Text(
            reading.formattedNumber,
            style: AppTypography.mono(
              fontSize: 10,
              color: AppColors.inkSecondary,
            ),
          ),
          Text(
            reading.displayAnswer,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          Text(
            '${(reading.topConfidence * 100).round()}%',
            style: AppTypography.mono(
              fontSize: 9,
              color: AppColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _RegionCheckChip extends StatelessWidget {
  const _RegionCheckChip({required this.label, required this.detected});

  final String label;
  final bool detected;

  @override
  Widget build(BuildContext context) {
    return OmmcStatusBadge(
      label: '${detected ? '✓' : '✕'} $label',
      tone: detected ? BadgeTone.success : BadgeTone.neutral,
      monospace: true,
    );
  }
}

class _YoloBoxesPainter extends CustomPainter {
  const _YoloBoxesPainter({
    required this.detections,
    required this.colorForClass,
    this.omrReading,
  });

  final List<YoloDetection> detections;
  final OmrSheetReading? omrReading;
  final Color Function(int classIndex) colorForClass;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw detected OMR bubbles first so YOLO labels stay crisp on top
    final omr = omrReading;
    if (omr != null) {
      final gridRect = Rect.fromLTRB(
        omr.gridNormalized.left * size.width,
        omr.gridNormalized.top * size.height,
        omr.gridNormalized.right * size.width,
        omr.gridNormalized.bottom * size.height,
      );
      canvas.drawRect(
        gridRect,
        Paint()
          ..color = AppColors.success.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      for (final b in omr.bubbles) {
        if (!b.isSelected && !b.isAmbiguous) continue;
        final center = Offset(
          b.normalizedCenter.dx * size.width,
          b.normalizedCenter.dy * size.height,
        );
        final radius = (b.normalizedRadius * size.width).clamp(3.0, 12.0);
        final bubbleColor = b.isAmbiguous
            ? AppColors.warning
            : const Color(0xFF16A34A);
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = bubbleColor.withValues(alpha: 0.35)
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = bubbleColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }

    for (final det in detections) {
      final color = colorForClass(det.classIndex);
      final rect = Rect.fromLTRB(
        det.normalizedBox.left * size.width,
        det.normalizedBox.top * size.height,
        det.normalizedBox.right * size.width,
        det.normalizedBox.bottom * size.height,
      );

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawRect(rect, paint);

      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, fillPaint);

      final textSpan = TextSpan(
        text: ' ${det.className} ${det.formattedConfidence} ',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      );
      final tp = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      final labelTop = (rect.top - tp.height - 2).clamp(0.0, size.height - tp.height);
      final labelRect = Rect.fromLTWH(
        rect.left.clamp(0.0, (size.width - tp.width).clamp(0.0, size.width)),
        labelTop,
        tp.width + 4,
        tp.height + 2,
      );
      canvas.drawRect(labelRect, Paint()..color = color);
      tp.paint(canvas, Offset(labelRect.left + 2, labelRect.top + 1));
    }
  }

  @override
  bool shouldRepaint(covariant _YoloBoxesPainter oldDelegate) {
    return oldDelegate.detections != detections;
  }
}
