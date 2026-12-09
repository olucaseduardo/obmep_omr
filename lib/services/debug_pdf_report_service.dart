import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:ommc_gabaritos/services/omr_answer_reader_service.dart';
import 'package:ommc_gabaritos/services/yolo_tflite_service.dart';

/// Builds a downloadable A4 PDF report for the Debug YOLO26n + OMR test,
/// embedding the annotated image (bounding boxes + OMR bubbles), model tensor
/// metrics, detections table, and per-question OMR fill percentages.
class DebugPdfReportService {
  DebugPdfReportService._();

  static const PdfColor _primary = PdfColor.fromInt(0xFF00521E);
  static const PdfColor _primarySoft = PdfColor.fromInt(0xFFDBE6D7);
  static const PdfColor _surface = PdfColor.fromInt(0xFFF8FAF8);
  static const PdfColor _border = PdfColor.fromInt(0xFFBFC9BB);
  static const PdfColor _ink = PdfColor.fromInt(0xFF191C1B);
  static const PdfColor _inkSecondary = PdfColor.fromInt(0xFF40493F);
  static const PdfColor _successBg = PdfColor.fromInt(0xFFDCFCE7);
  static const PdfColor _successFg = PdfColor.fromInt(0xFF146C2E);
  static const PdfColor _warnBg = PdfColor.fromInt(0xFFFEF3C7);
  static const PdfColor _warnFg = PdfColor.fromInt(0xFF92400E);
  static const PdfColor _errBg = PdfColor.fromInt(0xFFFFDAD6);
  static const PdfColor _errFg = PdfColor.fromInt(0xFFBA1A1A);

  static Future<Uint8List> buildPdf({
    required Uint8List sourceImageBytes,
    required SheetAnalysisResult result,
    required Map<int, String> officialAnswers,
    required String examLabel,
    String sourceLabel = 'Foto de teste',
    DateTime? generatedAt,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final annotatedPng = _renderAnnotatedPng(
      sourceImageBytes: sourceImageBytes,
      result: result,
    );

    final pdf = pw.Document(
      title: 'Relatorio Debug YOLO26n + OMR - OMMC Gabaritos',
      author: 'OMMC Gabaritos (IFMA Caxias)',
    );

    final omr = result.omrReading;
    final grading = omr?.gradeAgainst(officialAnswers);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (_) => _buildHeader(now, sourceLabel, examLabel),
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'OMMC Gabaritos | Relatório Debug TFLite (best_custom.tflite)',
                style: const pw.TextStyle(fontSize: 8, color: _inkSecondary),
              ),
              pw.Text(
                'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _inkSecondary),
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.SizedBox(height: 12),

          // Summary KPIs
          pw.Row(
            children: [
              _kpiBox('Tempo total', '${result.totalTimeMs} ms'),
              pw.SizedBox(width: 8),
              _kpiBox('YOLO26n', '${result.inferenceTimeMs} ms'),
              pw.SizedBox(width: 8),
              _kpiBox(
                'OMR',
                omr != null ? '${omr.processingTimeMs} ms' : '-',
              ),
              pw.SizedBox(width: 8),
              _kpiBox('Detecções', '${result.detections.length}'),
              pw.SizedBox(width: 8),
              _kpiBox(
                'Acertos',
                grading != null
                    ? '${grading.correctCount}/${grading.maxScore}'
                    : '-',
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 10),

          // Tensor Metadata Bar
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: pw.BoxDecoration(
              color: _surface,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: _border, width: 0.7),
            ),
            child: pw.Text(
              'Modelo: best_custom.tflite  |  Input: ${result.metadata.inputShape}  |  '
              'Output: ${result.metadata.outputShape}  |  Load: ${result.metadata.loadTimeMs} ms  |  '
              'Imagem: ${result.imageWidth}x${result.imageHeight}px'
              '${omr != null ? '  |  Otsu: ${omr.otsuThreshold} / Ink: ${omr.inkThreshold}' : ''}',
              style: pw.TextStyle(
                fontSize: 8,
                font: pw.Font.courier(),
                color: _inkSecondary,
              ),
            ),
          ),
          pw.SizedBox(height: 14),

          // Annotated Image Preview
          if (annotatedPng != null) ...[
            pw.Text(
              'Visualização Anotada (YOLO26n + Bolhas OMR)',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: _border, width: 0.7),
              ),
              child: pw.Center(
                child: pw.ConstrainedBox(
                  constraints: const pw.BoxConstraints(maxHeight: 270),
                  child: pw.Image(
                    pw.MemoryImage(annotatedPng),
                    fit: pw.BoxFit.contain,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 14),
          ],

          // YOLO Detections Table
          pw.Text(
            'Detecções YOLO26n (${result.detections.length})',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primarySoft),
            cellStyle: const pw.TextStyle(fontSize: 8.5, color: _ink),
            border: pw.TableBorder.all(color: _border, width: 0.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            headers: const ['Classe', 'Descrição', 'Confiança', 'Bounding Box (norm.)'],
            data: [
              for (final d in result.detections)
                [
                  d.className,
                  d.displayLabel,
                  d.formattedConfidence,
                  '(${d.normalizedBox.left.toStringAsFixed(3)}, ${d.normalizedBox.top.toStringAsFixed(3)}) -> '
                      '(${d.normalizedBox.right.toStringAsFixed(3)}, ${d.normalizedBox.bottom.toStringAsFixed(3)})',
                ],
            ],
          ),

          // OMR Question-by-Question Table
          if (omr != null && grading != null) ...[
            pw.SizedBox(height: 16),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Leitura OMR - Questão a Questão (${omr.questions.length} questões)',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                pw.Text(
                  'Marcadas: ${omr.markedCount}  |  Rasuras: ${omr.ambiguousCount}  |  Em branco: ${omr.blankCount}',
                  style: const pw.TextStyle(fontSize: 8.5, color: _inkSecondary),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder.all(color: _border, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.0),
                1: pw.FlexColumnWidth(1.1),
                2: pw.FlexColumnWidth(1.0),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(0.9),
                5: pw.FlexColumnWidth(0.9),
                6: pw.FlexColumnWidth(0.9),
                7: pw.FlexColumnWidth(0.9),
                8: pw.FlexColumnWidth(0.9),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _primarySoft),
                  children: [
                    for (final h in const [
                      'Questão',
                      'OMR',
                      'Oficial',
                      'Status',
                      'A',
                      'B',
                      'C',
                      'D',
                      'E',
                    ])
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 5,
                        ),
                        child: pw.Text(
                          h,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                      ),
                  ],
                ),
                for (var i = 0; i < omr.questions.length; i++)
                  _buildOmrRow(
                    omr.questions[i],
                    officialAnswers[omr.questions[i].questionNumber] ?? '-',
                  ),
              ],
            ),
          ],
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeader(
    DateTime now,
    String sourceLabel,
    String examLabel,
  ) {
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');

    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _primary, width: 1.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'OMMC Gabaritos - Relatório de Teste Debug',
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: _primary,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'IFMA Caxias | Validação YOLO26n (TFLite) + Leitor OMR | Comparativo: $examLabel',
                style: const pw.TextStyle(fontSize: 8.5, color: _inkSecondary),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                '$dd/$mm/${now.year} $hh:$min',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  font: pw.Font.courier(),
                  color: _ink,
                ),
              ),
              pw.Text(
                'Fonte: $sourceLabel',
                style: const pw.TextStyle(fontSize: 8, color: _inkSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _kpiBox(String label, String value, {bool highlight = false}) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: pw.BoxDecoration(
          color: highlight ? _primarySoft : PdfColors.white,
          borderRadius: pw.BorderRadius.circular(4),
          border: pw.Border.all(
            color: highlight ? _primary : _border,
            width: highlight ? 1.0 : 0.7,
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 7.5, color: _inkSecondary),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: highlight ? _primary : _ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.TableRow _buildOmrRow(OmrQuestionReading q, String official) {
    final String statusText;
    final PdfColor statusBg;
    final PdfColor statusFg;

    if (q.status == OmrQuestionStatus.ambiguous) {
      statusText = 'Rasura';
      statusBg = _warnBg;
      statusFg = _warnFg;
    } else if (q.status == OmrQuestionStatus.blank) {
      statusText = 'Em branco';
      statusBg = _surface;
      statusFg = _inkSecondary;
    } else if (q.selectedLetter == official) {
      statusText = 'Acerto';
      statusBg = _successBg;
      statusFg = _successFg;
    } else {
      statusText = 'Erro';
      statusBg = _errBg;
      statusFg = _errFg;
    }

    String pct(String letter) {
      final v = q.optionScores[letter] ?? 0.0;
      return '${(v * 100).round()}%';
    }

    pw.Widget cell(
      String text, {
      bool bold = false,
      PdfColor? bg,
      PdfColor fg = _ink,
    }) {
      return pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
        alignment: pw.Alignment.center,
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 7.8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: fg,
          ),
        ),
      );
    }

    return pw.TableRow(
      children: [
        cell(q.formattedNumber, bold: true),
        cell(q.displayAnswer, bold: true, fg: _primary),
        cell(official, bold: true),
        cell(statusText, bold: true, bg: statusBg, fg: statusFg),
        for (final opt in const ['A', 'B', 'C', 'D', 'E'])
          cell(
            pct(opt),
            bold: q.selectedLetter == opt || q.ambiguousLetters.contains(opt),
            fg: q.selectedLetter == opt ? _primary : _inkSecondary,
          ),
      ],
    );
  }

  /// Draws YOLO bounding boxes and OMR detected bubbles directly onto a copy
  /// of the image so the PDF snapshot matches the live debug overlay.
  static Uint8List? _renderAnnotatedPng({
    required Uint8List sourceImageBytes,
    required SheetAnalysisResult result,
  }) {
    final decoded = img.decodeImage(sourceImageBytes);
    if (decoded == null) return null;

    final canvas = decoded.clone();
    final w = canvas.width;
    final h = canvas.height;

    final omr = result.omrReading;
    if (omr != null) {
      final gx1 = (omr.gridNormalized.left * w).round().clamp(0, w - 1);
      final gy1 = (omr.gridNormalized.top * h).round().clamp(0, h - 1);
      final gx2 = (omr.gridNormalized.right * w).round().clamp(0, w - 1);
      final gy2 = (omr.gridNormalized.bottom * h).round().clamp(0, h - 1);
      img.drawRect(
        canvas,
        x1: gx1,
        y1: gy1,
        x2: gx2,
        y2: gy2,
        color: img.ColorRgb8(20, 108, 46),
        thickness: 2,
      );

      for (final b in omr.bubbles) {
        if (!b.isSelected && !b.isAmbiguous) continue;
        final cx = (b.normalizedCenter.dx * w).round().clamp(0, w - 1);
        final cy = (b.normalizedCenter.dy * h).round().clamp(0, h - 1);
        final rad = (b.normalizedRadius * w).round().clamp(4, 24);
        final col = b.isAmbiguous
            ? img.ColorRgb8(217, 119, 6)
            : img.ColorRgb8(22, 163, 74);
        img.drawCircle(canvas, x: cx, y: cy, radius: rad, color: col);
        img.drawCircle(canvas, x: cx, y: cy, radius: rad + 1, color: col);
        img.drawCircle(canvas, x: cx, y: cy, radius: rad + 2, color: col);
      }
    }

    for (final det in result.detections) {
      final x1 = (det.normalizedBox.left * w).round().clamp(0, w - 1);
      final y1 = (det.normalizedBox.top * h).round().clamp(0, h - 1);
      final x2 = (det.normalizedBox.right * w).round().clamp(0, w - 1);
      final y2 = (det.normalizedBox.bottom * h).round().clamp(0, h - 1);

      final color = switch (det.classIndex) {
        0 => img.ColorRgb8(0, 82, 30),
        1 => img.ColorRgb8(29, 78, 216),
        2 => img.ColorRgb8(146, 64, 14),
        3 => img.ColorRgb8(186, 26, 26),
        _ => img.ColorRgb8(25, 28, 27),
      };
      img.drawRect(
        canvas,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        color: color,
        thickness: 4,
      );
    }

    // Resize if very large to keep PDF crisp yet fast and compact
    final output = w > 1200 ? img.copyResize(canvas, width: 1200) : canvas;
    return Uint8List.fromList(img.encodeJpg(output, quality: 88));
  }
}
