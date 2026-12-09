import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;
import 'package:image/image.dart' as img;
import 'package:ommc_gabaritos/services/omr_answer_reader_service.dart';
import 'package:ommc_gabaritos/services/yolo_interpreter_stub.dart'
    if (dart.library.ffi) 'package:ommc_gabaritos/services/yolo_interpreter_native.dart';

export 'package:ommc_gabaritos/services/yolo_interpreter_stub.dart'
    if (dart.library.ffi) 'package:ommc_gabaritos/services/yolo_interpreter_native.dart'
    show YoloModelMetadata;

class YoloDetection {
  const YoloDetection({
    required this.classIndex,
    required this.className,
    required this.displayLabel,
    required this.confidence,
    required this.normalizedBox,
  });

  final int classIndex;
  final String className;
  final String displayLabel;
  final double confidence;

  /// Bounding box in original image normalized coordinates `[0..1]`.
  final Rect normalizedBox;

  String get formattedConfidence =>
      '${(confidence * 100).toStringAsFixed(1).replaceAll('.', ',')}%';
}

class SheetAnalysisResult {
  const SheetAnalysisResult({
    required this.detections,
    required this.inferenceTimeMs,
    required this.preprocessTimeMs,
    required this.imageWidth,
    required this.imageHeight,
    required this.metadata,
    this.omrReading,
    this.analyzedAt,
  });

  final List<YoloDetection> detections;
  final int inferenceTimeMs;
  final int preprocessTimeMs;
  final int imageWidth;
  final int imageHeight;
  final YoloModelMetadata metadata;
  final OmrSheetReading? omrReading;
  final DateTime? analyzedAt;

  bool get hasAnswerRegion =>
      detections.any((d) => d.className == 'answer_region');
  bool get hasSheetIdRegion =>
      detections.any((d) => d.className == 'sheet_id_region');
  bool get hasPersonalData =>
      detections.any((d) => d.className == 'personal_data');
  bool get hasSignature => detections.any((d) => d.className == 'sign');

  bool get isValidSheet => hasAnswerRegion && hasSheetIdRegion;

  int get totalTimeMs =>
      preprocessTimeMs + inferenceTimeMs + (omrReading?.processingTimeMs ?? 0);
}

class BatchAnalysisReport {
  const BatchAnalysisReport({
    required this.results,
    required this.totalInferenceMs,
  });

  final List<SheetAnalysisResult> results;
  final int totalInferenceMs;

  int get totalImages => results.length;
  int get validSheets => results.where((r) => r.isValidSheet).length;
  int get qrErrorsCount => results.where((r) => !r.hasSheetIdRegion).length;
  int get missingAnswerRegionCount =>
      results.where((r) => !r.hasAnswerRegion).length;
  int get totalAmbiguousQuestions => results.fold(
        0,
        (sum, r) => sum + (r.omrReading?.ambiguousCount ?? 0),
      );
  int get totalDetections =>
      results.fold(0, (sum, r) => sum + r.detections.length);
}

class LetterboxTransform {
  const LetterboxTransform({
    required this.scale,
    required this.padX,
    required this.padY,
    required this.inputWidth,
    required this.inputHeight,
    required this.originalWidth,
    required this.originalHeight,
  });

  final double scale;
  final double padX;
  final double padY;
  final int inputWidth;
  final int inputHeight;
  final int originalWidth;
  final int originalHeight;
}

/// On-device Ultralytics YOLO26n TFLite analyzer for OMMC answer-sheet batches.
///
/// Model asset: `assets/models/best_custom.tflite`
/// - Input tensor:  `[1, 3, 640, 640]` FLOAT32 (NCHW RGB `[0..1]`)
/// - Output tensor: `[1, 8, 8400]` FLOAT32 (`cx, cy, w, h` + 4 classes)
/// - Classes:
///   - `0`: `answer_region`
///   - `1`: `sheet_id_region`
///   - `2`: `personal_data`
///   - `3`: `sign`
class YoloTfliteService {
  YoloTfliteService();

  static const String modelAssetPath = 'assets/models/best_custom.tflite';

  static const List<String> classNames = [
    'answer_region',
    'sheet_id_region',
    'personal_data',
    'sign',
  ];

  static const Map<String, String> classDisplayLabels = {
    'answer_region': 'Região de respostas',
    'sheet_id_region': 'Identificação / QR Code',
    'personal_data': 'Dados pessoais',
    'sign': 'Assinatura',
  };

  final PlatformYoloInterpreter _interpreter = PlatformYoloInterpreter();

  bool get isSupported => _interpreter.isSupported;
  bool get isLoaded => _interpreter.isLoaded;
  YoloModelMetadata? get metadata => _interpreter.metadata;

  Future<YoloModelMetadata> ensureLoaded() {
    return _interpreter.load(modelAssetPath);
  }

  /// Runs full YOLO26n inference on a single sheet image (PNG/JPEG bytes)
  /// and automatically executes OMR bubble reading on the detected `answer_region`.
  Future<SheetAnalysisResult> analyzeSheetBytes(
    Uint8List imageBytes, {
    double confidenceThreshold = 0.25,
    double iouThreshold = 0.45,
    int questionCount = 20,
    int optionsCount = 5,
  }) async {
    final meta = await ensureLoaded();

    final preprocessSw = Stopwatch()..start();
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      throw const FormatException(
        'Não foi possível decodificar a imagem selecionada.',
      );
    }

    final isNchw = _isNchwShape(meta.inputShape);
    final inputHeight = isNchw ? meta.inputShape[2] : meta.inputShape[1];
    final inputWidth = isNchw ? meta.inputShape[3] : meta.inputShape[2];

    final (:tensor, :transform) = preprocessImage(
      decoded,
      inputWidth: inputWidth,
      inputHeight: inputHeight,
      isNchw: isNchw,
    );
    preprocessSw.stop();

    final inferSw = Stopwatch()..start();
    final rawOutput = _interpreter.run(tensor);
    inferSw.stop();

    final detections = parseYoloOutput(
      rawOutput: rawOutput,
      outputShape: meta.outputShape,
      transform: transform,
      confidenceThreshold: confidenceThreshold,
      iouThreshold: iouThreshold,
    );

    // Run OMR bubble reader on the highest-confidence `answer_region` detection
    OmrSheetReading? omrReading;
    final answerRegions =
        detections.where((d) => d.className == 'answer_region').toList();
    if (answerRegions.isNotEmpty) {
      omrReading = OmrAnswerReaderService.readAnswerRegion(
        fullImage: decoded,
        answerRegionNormalized: answerRegions.first.normalizedBox,
        questionCount: questionCount,
        optionsCount: optionsCount,
      );
    }

    return SheetAnalysisResult(
      detections: detections,
      inferenceTimeMs: inferSw.elapsedMilliseconds,
      preprocessTimeMs: preprocessSw.elapsedMilliseconds,
      imageWidth: decoded.width,
      imageHeight: decoded.height,
      metadata: meta,
      omrReading: omrReading,
      analyzedAt: DateTime.now(),
    );
  }

  /// Analyzes a batch of sheet photos sequentially and reports progress.
  Future<BatchAnalysisReport> analyzeBatchImages(
    List<Uint8List> images, {
    double confidenceThreshold = 0.25,
    double iouThreshold = 0.45,
    void Function(int processed, int total)? onProgress,
  }) async {
    await ensureLoaded();
    final results = <SheetAnalysisResult>[];
    var totalInferMs = 0;

    for (var i = 0; i < images.length; i++) {
      final result = await analyzeSheetBytes(
        images[i],
        confidenceThreshold: confidenceThreshold,
        iouThreshold: iouThreshold,
      );
      results.add(result);
      totalInferMs += result.inferenceTimeMs;
      onProgress?.call(i + 1, images.length);
    }

    return BatchAnalysisReport(
      results: results,
      totalInferenceMs: totalInferMs,
    );
  }

  void dispose() {
    _interpreter.close();
  }

  static bool _isNchwShape(List<int> shape) {
    // [1, 3, H, W] vs [1, H, W, 3]
    return shape.length == 4 && shape[1] == 3 && shape[3] != 3;
  }

  /// Letterbox-resizes [source] to `[inputWidth x inputHeight]` with YOLO gray
  /// padding (`114/255`) and packs RGB float32 values in NCHW or NHWC order.
  static ({Float32List tensor, LetterboxTransform transform}) preprocessImage(
    img.Image source, {
    int inputWidth = 640,
    int inputHeight = 640,
    bool isNchw = true,
  }) {
    final scale = math.min(
      inputWidth / source.width,
      inputHeight / source.height,
    );
    final newW = math.max(1, (source.width * scale).round());
    final newH = math.max(1, (source.height * scale).round());
    final padX = (inputWidth - newW) / 2.0;
    final padY = (inputHeight - newH) / 2.0;

    final resized = img.copyResize(
      source,
      width: newW,
      height: newH,
      interpolation: img.Interpolation.linear,
    );

    final planeSize = inputWidth * inputHeight;
    final tensor = Float32List(3 * planeSize);
    const padVal = 114.0 / 255.0;
    tensor.fillRange(0, tensor.length, padVal);

    final offsetX = padX.floor();
    final offsetY = padY.floor();

    for (var y = 0; y < newH; y++) {
      final dstY = y + offsetY;
      if (dstY < 0 || dstY >= inputHeight) continue;
      for (var x = 0; x < newW; x++) {
        final dstX = x + offsetX;
        if (dstX < 0 || dstX >= inputWidth) continue;

        final pixel = resized.getPixel(x, y);
        final r = pixel.r / 255.0;
        final g = pixel.g / 255.0;
        final b = pixel.b / 255.0;

        if (isNchw) {
          final idx = dstY * inputWidth + dstX;
          tensor[idx] = r;
          tensor[planeSize + idx] = g;
          tensor[2 * planeSize + idx] = b;
        } else {
          final idx = (dstY * inputWidth + dstX) * 3;
          tensor[idx] = r;
          tensor[idx + 1] = g;
          tensor[idx + 2] = b;
        }
      }
    }

    return (
      tensor: tensor,
      transform: LetterboxTransform(
        scale: scale,
        padX: padX,
        padY: padY,
        inputWidth: inputWidth,
        inputHeight: inputHeight,
        originalWidth: source.width,
        originalHeight: source.height,
      ),
    );
  }

  /// Decodes Ultralytics YOLO output tensor `[1, 4 + C, N]` (e.g. `[1, 8, 8400]`)
  /// or `[1, N, 4 + C]`, un-maps letterbox padding back to original `[0..1]`
  /// coordinates, and applies class-aware NMS.
  static List<YoloDetection> parseYoloOutput({
    required Float32List rawOutput,
    required List<int> outputShape,
    required LetterboxTransform transform,
    double confidenceThreshold = 0.25,
    double iouThreshold = 0.45,
  }) {
    if (outputShape.length != 3) return const [];

    final dim1 = outputShape[1];
    final dim2 = outputShape[2];
    final numClasses = classNames.length;
    final expectedChannels = 4 + numClasses;

    final bool channelsFirst;
    final int numAnchors;
    if (dim1 == expectedChannels) {
      channelsFirst = true;
      numAnchors = dim2;
    } else if (dim2 == expectedChannels) {
      channelsFirst = false;
      numAnchors = dim1;
    } else {
      channelsFirst = dim1 < dim2;
      numAnchors = channelsFirst ? dim2 : dim1;
    }

    double readAt(int channel, int anchor) {
      if (channelsFirst) {
        return rawOutput[channel * numAnchors + anchor];
      }
      return rawOutput[anchor * expectedChannels + channel];
    }

    // Detect whether Ultralytics exported normalized [0..1] or pixel [0..640] coords.
    var maxCoord = 0.0;
    final probeLimit = math.min(numAnchors, 256);
    for (var i = 0; i < probeLimit; i++) {
      for (var c = 0; c < 4; c++) {
        final v = readAt(c, i).abs();
        if (v > maxCoord) maxCoord = v;
      }
    }
    final coordsAreNormalized = maxCoord <= 2.0;

    final candidates = <YoloDetection>[];
    for (var a = 0; a < numAnchors; a++) {
      var bestClass = -1;
      var bestScore = confidenceThreshold;
      for (var c = 0; c < numClasses; c++) {
        final score = readAt(4 + c, a);
        if (score >= bestScore) {
          bestScore = score;
          bestClass = c;
        }
      }
      if (bestClass == -1) continue;

      var cx = readAt(0, a);
      var cy = readAt(1, a);
      var bw = readAt(2, a);
      var bh = readAt(3, a);

      if (coordsAreNormalized) {
        cx *= transform.inputWidth;
        cy *= transform.inputHeight;
        bw *= transform.inputWidth;
        bh *= transform.inputHeight;
      }

      // Un-letterbox back into original image pixel space, then normalize [0..1].
      final x1Px = (cx - bw / 2.0 - transform.padX) / transform.scale;
      final y1Px = (cy - bh / 2.0 - transform.padY) / transform.scale;
      final x2Px = (cx + bw / 2.0 - transform.padX) / transform.scale;
      final y2Px = (cy + bh / 2.0 - transform.padY) / transform.scale;

      final left = (x1Px / transform.originalWidth).clamp(0.0, 1.0);
      final top = (y1Px / transform.originalHeight).clamp(0.0, 1.0);
      final right = (x2Px / transform.originalWidth).clamp(0.0, 1.0);
      final bottom = (y2Px / transform.originalHeight).clamp(0.0, 1.0);

      if (right <= left || bottom <= top) continue;

      final clsName = classNames[bestClass];
      candidates.add(
        YoloDetection(
          classIndex: bestClass,
          className: clsName,
          displayLabel: classDisplayLabels[clsName] ?? clsName,
          confidence: bestScore.clamp(0.0, 1.0),
          normalizedBox: Rect.fromLTRB(left, top, right, bottom),
        ),
      );
    }

    return applyNms(candidates, iouThreshold: iouThreshold);
  }

  static List<YoloDetection> applyNms(
    List<YoloDetection> detections, {
    double iouThreshold = 0.45,
  }) {
    if (detections.isEmpty) return const [];

    final sorted = List<YoloDetection>.from(detections)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final kept = <YoloDetection>[];
    for (final candidate in sorted) {
      var suppressed = false;
      for (final existing in kept) {
        if (existing.classIndex == candidate.classIndex &&
            computeIoU(existing.normalizedBox, candidate.normalizedBox) >
                iouThreshold) {
          suppressed = true;
          break;
        }
      }
      if (!suppressed) {
        kept.add(candidate);
      }
    }
    return kept;
  }

  static double computeIoU(Rect a, Rect b) {
    final interLeft = math.max(a.left, b.left);
    final interTop = math.max(a.top, b.top);
    final interRight = math.min(a.right, b.right);
    final interBottom = math.min(a.bottom, b.bottom);

    final interW = math.max(0.0, interRight - interLeft);
    final interH = math.max(0.0, interBottom - interTop);
    final interArea = interW * interH;
    if (interArea <= 0) return 0.0;

    final areaA = a.width * a.height;
    final areaB = b.width * b.height;
    final union = areaA + areaB - interArea;
    return union > 0 ? interArea / union : 0.0;
  }

  /// Generates a synthetic OMMC answer-sheet PNG in memory for quick debug
  /// smoke-testing of the on-device TFLite model without picking a photo.
  static Uint8List generateSyntheticTestSheetPng() {
    final canvas = img.Image(width: 640, height: 840);
    final white = img.ColorRgb8(252, 252, 250);
    final dark = img.ColorRgb8(28, 32, 30);
    final gray = img.ColorRgb8(150, 158, 152);
    final green = img.ColorRgb8(0, 82, 30);

    img.fill(canvas, color: white);

    // Outer sheet border
    img.drawRect(canvas, x1: 24, y1: 24, x2: 616, y2: 816, color: dark, thickness: 3);

    // Top personal data box
    img.drawRect(canvas, x1: 48, y1: 52, x2: 430, y2: 180, color: dark, thickness: 2);
    img.fillRect(canvas, x1: 64, y1: 72, x2: 260, y2: 84, color: green);
    img.drawLine(canvas, x1: 64, y1: 118, x2: 410, y2: 118, color: gray, thickness: 2);
    img.drawLine(canvas, x1: 64, y1: 152, x2: 360, y2: 152, color: gray, thickness: 2);

    // Top-right QR / sheet_id_region block
    img.drawRect(canvas, x1: 454, y1: 52, x2: 592, y2: 180, color: dark, thickness: 2);
    for (var gy = 0; gy < 7; gy++) {
      for (var gx = 0; gx < 7; gx++) {
        if ((gx + gy) % 2 == 0 || (gx < 2 && gy < 2) || (gx > 4 && gy < 2)) {
          final bx = 472 + gx * 14;
          final by = 68 + gy * 14;
          img.fillRect(canvas, x1: bx, y1: by, x2: bx + 11, y2: by + 11, color: dark);
        }
      }
    }

    // Main answer_region box with 20 rows x 5 bubbles (2 columns of 10)
    img.drawRect(canvas, x1: 48, y1: 210, x2: 592, y2: 690, color: dark, thickness: 2);
    for (var col = 0; col < 2; col++) {
      final baseX = col == 0 ? 96 : 362;
      for (var row = 0; row < 10; row++) {
        final cy = 248 + row * 42;
        final markedOption = (row + col * 2) % 5;
        for (var opt = 0; opt < 5; opt++) {
          final cx = baseX + opt * 38;
          if (opt == markedOption) {
            img.fillCircle(canvas, x: cx, y: cy, radius: 11, color: dark);
          } else {
            img.drawCircle(canvas, x: cx, y: cy, radius: 11, color: dark);
          }
        }
      }
    }

    // Bottom signature box (sign)
    img.drawRect(canvas, x1: 48, y1: 716, x2: 592, y2: 790, color: dark, thickness: 2);
    img.drawLine(canvas, x1: 90, y1: 764, x2: 540, y2: 764, color: gray, thickness: 2);

    return Uint8List.fromList(img.encodePng(canvas));
  }
}
