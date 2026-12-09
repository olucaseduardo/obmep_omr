import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ommc_gabaritos/services/debug_pdf_report_service.dart';
import 'package:ommc_gabaritos/services/omr_answer_reader_service.dart';
import 'package:ommc_gabaritos/services/yolo_tflite_service.dart';

void main() {
  test('best_custom.tflite asset exists and has valid TFL3 header', () {
    final file = File('assets/models/best_custom.tflite');
    expect(file.existsSync(), isTrue);
    final bytes = file.readAsBytesSync();
    expect(bytes.length, greaterThan(1000000));
    // TFLite flatbuffer file identifier at bytes 4..8 is "TFL3"
    expect(String.fromCharCodes(bytes.sublist(4, 8)), equals('TFL3'));
  });

  test('generateSyntheticTestSheetPng produces valid 640x840 PNG', () {
    final pngBytes = YoloTfliteService.generateSyntheticTestSheetPng();
    final decoded = img.decodeImage(pngBytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, equals(640));
    expect(decoded.height, equals(840));
  });

  test('preprocessImage produces exact NCHW [1, 3, 640, 640] letterboxed tensor', () {
    final pngBytes = YoloTfliteService.generateSyntheticTestSheetPng();
    final decoded = img.decodeImage(pngBytes)!;

    final (:tensor, :transform) = YoloTfliteService.preprocessImage(
      decoded,
      inputWidth: 640,
      inputHeight: 640,
      isNchw: true,
    );

    expect(tensor.length, equals(3 * 640 * 640));
    expect(transform.inputWidth, equals(640));
    expect(transform.inputHeight, equals(640));
    expect(transform.padX, greaterThan(0));
    expect(transform.padY, closeTo(0.0, 1e-6));

    // Top-left padded corner must have YOLO letterbox gray value (114 / 255)
    expect(tensor[0], closeTo(114.0 / 255.0, 1e-4));
  });

  test('parseYoloOutput decodes [1, 8, 8400], un-letterboxes, and applies NMS', () {
    const numAnchors = 8400;
    final raw = Float32List(8 * numAnchors);

    void setAnchor(int a, double cx, double cy, double w, double h, int cls, double score) {
      raw[0 * numAnchors + a] = cx;
      raw[1 * numAnchors + a] = cy;
      raw[2 * numAnchors + a] = w;
      raw[3 * numAnchors + a] = h;
      raw[(4 + cls) * numAnchors + a] = score;
    }

    // Two overlapping answer_region boxes (anchor 12 has higher score -> kept)
    setAnchor(10, 0.50, 0.55, 0.60, 0.45, 0, 0.72);
    setAnchor(12, 0.50, 0.55, 0.59, 0.44, 0, 0.91);

    // Distinct sheet_id_region box -> kept
    setAnchor(42, 0.80, 0.15, 0.18, 0.14, 1, 0.86);

    // Low-confidence sign box below threshold -> filtered out
    setAnchor(99, 0.50, 0.90, 0.50, 0.08, 3, 0.12);

    const transform = LetterboxTransform(
      scale: 1.0,
      padX: 0.0,
      padY: 0.0,
      inputWidth: 640,
      inputHeight: 640,
      originalWidth: 640,
      originalHeight: 640,
    );

    final detections = YoloTfliteService.parseYoloOutput(
      rawOutput: raw,
      outputShape: const [1, 8, 8400],
      transform: transform,
      confidenceThreshold: 0.25,
      iouThreshold: 0.45,
    );

    expect(detections.length, equals(2));
    expect(detections[0].className, equals('answer_region'));
    expect(detections[0].confidence, closeTo(0.91, 1e-4));
    expect(detections[1].className, equals('sheet_id_region'));
    expect(detections[1].confidence, closeTo(0.86, 1e-4));
  });

  test('computeIoU returns accurate overlap ratios', () {
    const a = Rect.fromLTRB(0.0, 0.0, 0.5, 0.5);
    const b = Rect.fromLTRB(0.0, 0.0, 0.5, 0.5);
    const c = Rect.fromLTRB(0.6, 0.6, 1.0, 1.0);
    expect(YoloTfliteService.computeIoU(a, b), closeTo(1.0, 1e-6));
    expect(YoloTfliteService.computeIoU(a, c), closeTo(0.0, 1e-6));
  });

  test('OmrAnswerReaderService reads 20/20 exact answers on real OBMEP sheet', () {
    final file = File('test/fixtures/obmep_sample_sheet.jpg');
    expect(file.existsSync(), isTrue);
    final decoded = img.decodeImage(file.readAsBytesSync())!;

    const expectedAnswers = <int, String>{
      1: 'B',
      2: 'D',
      3: 'B',
      4: 'A',
      5: 'E',
      6: 'B',
      7: 'D',
      8: 'E',
      9: 'A',
      10: 'C',
      11: 'D',
      12: 'A',
      13: 'D',
      14: 'C',
      15: 'E',
      16: 'D',
      17: 'C',
      18: 'C',
      19: 'B',
      20: 'C',
    };

    // Test across wide, tight, and asymmetric YOLO `answer_region` boxes
    // (including the exact tight crop from iOS Simulator YOLO26n: ~0.022..0.985)
    const candidateBoxes = [
      Rect.fromLTRB(0.005, 0.555, 0.995, 0.790),
      Rect.fromLTRB(0.000, 0.545, 1.000, 0.798),
      Rect.fromLTRB(0.012, 0.562, 0.988, 0.785),
      Rect.fromLTRB(0.022, 0.558, 0.985, 0.792), // tight left cutting A->, keeping <-A
      Rect.fromLTRB(0.026, 0.560, 0.992, 0.790), // very tight left right at Q01
      Rect.fromLTRB(0.008, 0.558, 0.975, 0.788), // keeping A->, tight right cutting <-A
      Rect.fromLTRB(0.028, 0.560, 0.972, 0.788), // tight both sides (only Q01..Q20)
    ];

    for (final box in candidateBoxes) {
      final reading = OmrAnswerReaderService.readAnswerRegion(
        fullImage: decoded,
        answerRegionNormalized: box,
      );

      expect(reading.isHorizontalLayout, isTrue);
      expect(reading.questions.length, equals(20));
      final grading = reading.gradeAgainst(expectedAnswers);
      expect(reading.ambiguousCount, equals(0), reason: 'Box $box read ${reading.answerMap}');
      expect(reading.blankCount, equals(0), reason: 'Box $box read ${reading.answerMap}');
      expect(
        grading.correctCount,
        equals(20),
        reason: 'Box $box read ${reading.answerMap}',
      );
    }
  });

  test('DebugPdfReportService builds valid PDF with annotated image and OMR table', () async {
    final file = File('test/fixtures/obmep_sample_sheet.jpg');
    final bytes = file.readAsBytesSync();
    final decoded = img.decodeImage(bytes)!;

    const answerBox = Rect.fromLTRB(0.022, 0.558, 0.985, 0.792);
    final omr = OmrAnswerReaderService.readAnswerRegion(
      fullImage: decoded,
      answerRegionNormalized: answerBox,
    );

    final result = SheetAnalysisResult(
      detections: const [
        YoloDetection(
          classIndex: 0,
          className: 'answer_region',
          displayLabel: 'Região de respostas',
          confidence: 0.965,
          normalizedBox: answerBox,
        ),
      ],
      inferenceTimeMs: 44,
      preprocessTimeMs: 32,
      imageWidth: decoded.width,
      imageHeight: decoded.height,
      metadata: const YoloModelMetadata(
        inputShape: [1, 3, 640, 640],
        outputShape: [1, 8, 8400],
        inputType: 'float32',
        outputType: 'float32',
        loadTimeMs: 61,
      ),
      omrReading: omr,
    );

    final pdfBytes = await DebugPdfReportService.buildPdf(
      sourceImageBytes: bytes,
      result: result,
      officialAnswers: omr.answerMap,
      examLabel: 'Nível 1',
      sourceLabel: 'obmep_sample_sheet.jpg',
    );

    expect(pdfBytes.length, greaterThan(5000));
    expect(String.fromCharCodes(pdfBytes.sublist(0, 5)), equals('%PDF-'));
  });
}
