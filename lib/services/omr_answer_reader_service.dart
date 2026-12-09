import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;
import 'package:image/image.dart' as img;
import 'package:ommc_gabaritos/models/ommc_models.dart';

enum OmrQuestionStatus { marked, ambiguous, blank }

class OmrBubbleCell {
  const OmrBubbleCell({
    required this.questionNumber,
    required this.optionLetter,
    required this.fillRatio,
    required this.normalizedCenter,
    required this.normalizedRadius,
    required this.isSelected,
    required this.isAmbiguous,
  });

  final int questionNumber;
  final String optionLetter;
  final double fillRatio;

  /// Center in full-image normalized coordinates `[0..1]`.
  final Offset normalizedCenter;
  final double normalizedRadius;
  final bool isSelected;
  final bool isAmbiguous;
}

class OmrQuestionReading {
  const OmrQuestionReading({
    required this.questionNumber,
    required this.status,
    required this.optionScores,
    this.selectedLetter,
    this.ambiguousLetters = const [],
  });

  final int questionNumber;
  final OmrQuestionStatus status;
  final Map<String, double> optionScores;
  final String? selectedLetter;
  final List<String> ambiguousLetters;

  String get formattedNumber => 'Q${questionNumber.toString().padLeft(2, '0')}';

  String get displayAnswer => switch (status) {
        OmrQuestionStatus.marked => selectedLetter ?? '-',
        OmrQuestionStatus.ambiguous => ambiguousLetters.join('/'),
        OmrQuestionStatus.blank => '-',
      };

  double get topConfidence {
    if (optionScores.isEmpty) return 0.0;
    return optionScores.values.reduce(math.max);
  }
}

class OmrGradingSummary {
  const OmrGradingSummary({
    required this.correctCount,
    required this.errorCount,
    required this.blankCount,
    required this.ambiguousCount,
    required this.score,
    required this.maxScore,
    required this.comparisons,
  });

  final int correctCount;
  final int errorCount;
  final int blankCount;
  final int ambiguousCount;
  final double score;
  final int maxScore;
  final List<QuestionComparison> comparisons;
}

class OmrSheetReading {
  const OmrSheetReading({
    required this.questions,
    required this.bubbles,
    required this.answerRegionNormalized,
    required this.gridNormalized,
    required this.otsuThreshold,
    required this.inkThreshold,
    required this.processingTimeMs,
    required this.isHorizontalLayout,
  });

  final List<OmrQuestionReading> questions;
  final List<OmrBubbleCell> bubbles;
  final Rect answerRegionNormalized;
  final Rect gridNormalized;
  final int otsuThreshold;
  final int inkThreshold;
  final int processingTimeMs;
  final bool isHorizontalLayout;

  int get markedCount =>
      questions.where((q) => q.status == OmrQuestionStatus.marked).length;
  int get ambiguousCount =>
      questions.where((q) => q.status == OmrQuestionStatus.ambiguous).length;
  int get blankCount =>
      questions.where((q) => q.status == OmrQuestionStatus.blank).length;

  Map<int, String> get answerMap => {
        for (final q in questions) q.questionNumber: q.displayAnswer,
      };

  OmrGradingSummary gradeAgainst(
    Map<int, String> officialAnswers, {
    double pointsPerCorrect = 1.0,
  }) {
    var correct = 0;
    var errors = 0;
    var blanks = 0;
    var ambiguous = 0;
    final comparisons = <QuestionComparison>[];

    for (final q in questions) {
      final official = officialAnswers[q.questionNumber] ?? '-';
      final marked = q.status == OmrQuestionStatus.marked
          ? (q.selectedLetter ?? '-')
          : '-';

      if (q.status == OmrQuestionStatus.ambiguous) {
        ambiguous++;
        errors++;
      } else if (q.status == OmrQuestionStatus.blank) {
        blanks++;
      } else if (marked == official) {
        correct++;
      } else {
        errors++;
      }

      comparisons.add(
        QuestionComparison(
          questionNumber: q.questionNumber,
          marked: q.status == OmrQuestionStatus.ambiguous ? '?' : marked,
          official: official,
        ),
      );
    }

    return OmrGradingSummary(
      correctCount: correct,
      errorCount: errors,
      blankCount: blanks,
      ambiguousCount: ambiguous,
      score: correct * pointsPerCorrect,
      maxScore: questions.length,
      comparisons: comparisons,
    );
  }
}

/// Pure-Dart Optical Mark Recognition (OMR) processor built on `package:image`.
///
/// Takes the `answer_region` bounding box returned by the YOLO26n TFLite model,
/// crops that region from the original image, applies Otsu adaptive thresholding
/// and projection-profile grid alignment, and reads every bubble (Q01..Q20 × A..E)
/// including double-marks (rasuras) and blank questions.
class OmrAnswerReaderService {
  const OmrAnswerReaderService();

  static const List<String> defaultOptions = ['A', 'B', 'C', 'D', 'E'];

  static OmrSheetReading readAnswerRegion({
    required img.Image fullImage,
    required Rect answerRegionNormalized,
    int questionCount = 20,
    int optionsCount = 5,
    double markedThreshold = 0.42,
    double ambiguousThreshold = 0.34,
    double separationMargin = 0.20,
  }) {
    final sw = Stopwatch()..start();

    final fullW = fullImage.width;
    final fullH = fullImage.height;

    final cropX = (answerRegionNormalized.left * fullW).floor().clamp(0, fullW - 1);
    final cropY = (answerRegionNormalized.top * fullH).floor().clamp(0, fullH - 1);
    final cropRight =
        (answerRegionNormalized.right * fullW).ceil().clamp(cropX + 1, fullW);
    final cropBottom =
        (answerRegionNormalized.bottom * fullH).ceil().clamp(cropY + 1, fullH);
    final cropW = cropRight - cropX;
    final cropH = cropBottom - cropY;

    final crop = img.copyCrop(
      fullImage,
      x: cropX,
      y: cropY,
      width: cropW,
      height: cropH,
    );

    // 1. Grayscale luminance array
    final luma = List<int>.filled(cropW * cropH, 255);
    for (var y = 0; y < cropH; y++) {
      for (var x = 0; x < cropW; x++) {
        final p = crop.getPixel(x, y);
        final v = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round().clamp(0, 255);
        luma[y * cropW + x] = v;
      }
    }

    // 2. Otsu adaptive threshold (robust to warm/yellow OBMEP sheets & shadows)
    final otsuThr = computeOtsuThreshold(luma);
    final inkThr = (otsuThr * 0.78).round().clamp(30, 220);

    final outlineMask = List<int>.generate(
      luma.length,
      (i) => luma[i] < otsuThr ? 1 : 0,
      growable: false,
    );
    final inkMask = List<int>.generate(
      luma.length,
      (i) => luma[i] < inkThr ? 1 : 0,
      growable: false,
    );

    // 3. Detect orientation: OBMEP horizontal (20 cols x 5 rows) vs vertical (20 rows x 5 cols)
    final isHorizontal = cropW >= cropH * 1.35;

    final (:x0, :stepX, :y0, :stepY) = isHorizontal
        ? _fitPeriodicHorizontalGrid(
            outlineMask,
            cropW,
            cropH,
            questionCount: questionCount,
            optionsCount: optionsCount,
          )
        : _fitPeriodicVerticalGrid(
            cropW,
            cropH,
            questionCount: questionCount,
            optionsCount: optionsCount,
          );

    final options = defaultOptions.take(optionsCount).toList();
    final sampleRadius = math.max(2.0, math.min(stepX, stepY) * 0.28);

    final questions = <OmrQuestionReading>[];
    final bubbles = <OmrBubbleCell>[];

    for (var qIdx = 0; qIdx < questionCount; qIdx++) {
      final optionScores = <String, double>{};
      final rawCells = <({String letter, double score, double cx, double cy})>[];

      for (var oIdx = 0; oIdx < optionsCount; oIdx++) {
        final cx = isHorizontal ? x0 + qIdx * stepX : x0 + oIdx * stepX;
        final cy = isHorizontal ? y0 + oIdx * stepY : y0 + qIdx * stepY;

        final fillRatio = _sampleCircleFill(
          inkMask,
          cropW,
          cropH,
          cx,
          cy,
          sampleRadius,
        );
        final letter = options[oIdx];
        optionScores[letter] = fillRatio;
        rawCells.add((letter: letter, score: fillRatio, cx: cx, cy: cy));
      }

      final sorted = List<MapEntry<String, double>>.from(optionScores.entries)
        ..sort((a, b) => b.value.compareTo(a.value));
      final top1 = sorted[0];
      final top2 = sorted.length > 1 ? sorted[1] : const MapEntry('', 0.0);

      final OmrQuestionStatus status;
      String? selectedLetter;
      var ambiguousLetters = const <String>[];

      if (top1.value >= markedThreshold) {
        final secondIsAlsoFilled = top2.value >= ambiguousThreshold &&
            (top1.value - top2.value) < separationMargin;
        if (secondIsAlsoFilled) {
          status = OmrQuestionStatus.ambiguous;
          ambiguousLetters = [top1.key, top2.key];
        } else {
          status = OmrQuestionStatus.marked;
          selectedLetter = top1.key;
        }
      } else if (top1.value >= 0.28) {
        // Weak or erased mark -> flag for manual review
        status = OmrQuestionStatus.ambiguous;
        ambiguousLetters = [top1.key];
      } else {
        status = OmrQuestionStatus.blank;
      }

      questions.add(
        OmrQuestionReading(
          questionNumber: qIdx + 1,
          status: status,
          optionScores: optionScores,
          selectedLetter: selectedLetter,
          ambiguousLetters: ambiguousLetters,
        ),
      );

      for (final cell in rawCells) {
        final fullCx = (cropX + cell.cx) / fullW;
        final fullCy = (cropY + cell.cy) / fullH;
        final normRad = sampleRadius / math.max(fullW, fullH);
        bubbles.add(
          OmrBubbleCell(
            questionNumber: qIdx + 1,
            optionLetter: cell.letter,
            fillRatio: cell.score,
            normalizedCenter: Offset(fullCx, fullCy),
            normalizedRadius: normRad,
            isSelected: status == OmrQuestionStatus.marked &&
                cell.letter == selectedLetter,
            isAmbiguous: status == OmrQuestionStatus.ambiguous &&
                ambiguousLetters.contains(cell.letter),
          ),
        );
      }
    }

    sw.stop();

    final colsCount = isHorizontal ? questionCount : optionsCount;
    final rowsCount = isHorizontal ? optionsCount : questionCount;
    final gridLeft = (x0 - stepX * 0.5).clamp(0.0, cropW.toDouble());
    final gridTop = (y0 - stepY * 0.5).clamp(0.0, cropH.toDouble());
    final gridRight =
        (x0 + (colsCount - 0.5) * stepX).clamp(gridLeft + 1, cropW.toDouble());
    final gridBottom =
        (y0 + (rowsCount - 0.5) * stepY).clamp(gridTop + 1, cropH.toDouble());

    final gridNorm = Rect.fromLTRB(
      (cropX + gridLeft) / fullW,
      (cropY + gridTop) / fullH,
      (cropX + gridRight) / fullW,
      (cropY + gridBottom) / fullH,
    );

    return OmrSheetReading(
      questions: questions,
      bubbles: bubbles,
      answerRegionNormalized: answerRegionNormalized,
      gridNormalized: gridNorm,
      otsuThreshold: otsuThr,
      inkThreshold: inkThr,
      processingTimeMs: sw.elapsedMilliseconds,
      isHorizontalLayout: isHorizontal,
    );
  }

  /// Fits the exact periodic 20-column × 5-row bubble grid centers `(x0, stepX, y0, stepY)`
  /// inside a horizontal OBMEP `answer_region` crop using connected-blob center
  /// detection + periodic comb maximization. Robust to YOLO box jitter.
  static ({double x0, double stepX, double y0, double stepY})
      _fitPeriodicHorizontalGrid(
    List<int> outline,
    int w,
    int h, {
    required int questionCount,
    required int optionsCount,
  }) {
    // 1. Horizontal projection (excluding extreme left/right arrow strips)
    final mx1 = (w * 0.045).round().clamp(0, w - 1);
    final mx2 = (w * 0.955).round().clamp(mx1 + 1, w);
    final rowProj = List<double>.filled(h, 0.0);
    for (var y = 0; y < h; y++) {
      var sum = 0;
      final base = y * w;
      for (var x = mx1; x < mx2; x++) {
        sum += outline[base + x];
      }
      rowProj[y] = sum.toDouble();
    }

    // Extract candidate horizontal bands, rejecting thin border lines (< 5% of h)
    // and keeping bands whose height matches printed bubble rows.
    final minBubbleRowPx = math.max(4, (h * 0.055).round());
    final allRowBands = _extractBands(
      rowProj,
      minRatio: 0.22,
      minWidth: minBubbleRowPx,
    );

    double y0;
    double stepY;
    if (allRowBands.length >= optionsCount) {
      // Pick the `optionsCount` consecutive bands with the best combination of
      // high total ink/outline energy and uniform inter-row spacing.
      var bestSliceStart = allRowBands.length - optionsCount;
      var bestScore = -1.0;
      for (var start = 0; start <= allRowBands.length - optionsCount; start++) {
        final slice = allRowBands.sublist(start, start + optionsCount);
        final avgStep = (slice.last.center - slice.first.center) /
            math.max(1, optionsCount - 1);
        if (avgStep < h * 0.09 || avgStep > h * 0.22) continue;

        var energy = 0.0;
        var spacingError = 0.0;
        for (var i = 0; i < optionsCount; i++) {
          energy += slice[i].energy;
          if (i > 0) {
            final gap = slice[i].center - slice[i - 1].center;
            spacingError += (gap - avgStep).abs() / avgStep;
          }
        }
        // Favor high energy (all 20 bubbles per row) and uniform spacing
        final score = energy / (1.0 + spacingError * 4.0);
        if (score > bestScore) {
          bestScore = score;
          bestSliceStart = start;
        }
      }
      final bubbleRows =
          allRowBands.sublist(bestSliceStart, bestSliceStart + optionsCount);
      y0 = bubbleRows.first.center;
      stepY = (bubbleRows.last.center - bubbleRows.first.center) /
          math.max(1, optionsCount - 1);
    } else {
      // Fallback: comb correlation for 5 evenly-spaced rows
      final fit = _fitPeriodicComb(
        rowProj,
        count: optionsCount,
        minStart: h * 0.18,
        maxStart: h * 0.34,
        minStep: h * 0.12,
        maxStep: h * 0.19,
        bandHalfWidth: math.max(2, (h * 0.04).round()),
      );
      y0 = fit.start;
      stepY = fit.step;
    }

    // 2. Vertical projection strictly within the detected 5 bubble rows
    final yMin = (y0 - stepY * 0.45).round().clamp(0, h - 1);
    final yMax = (y0 + (optionsCount - 1 + 0.45) * stepY)
        .round()
        .clamp(yMin + 1, h);

    final colProj = List<double>.filled(w, 0.0);
    for (var y = yMin; y < yMax; y++) {
      final base = y * w;
      for (var x = 0; x < w; x++) {
        colProj[x] += outline[base + x];
      }
    }

    // Extract ALL vertical column bands across the full crop width (no brittle edge cutoff,
    // because YOLO26n often crops right up to Q01 or includes only one arrow margin!).
    final colBands = _extractBands(colProj, minRatio: 0.14, minWidth: 3);

    // Header-row vertical projection (above bubble row A) to check for printed
    // question numbers `1..20`: true question columns have a number above them,
    // while `A→` and `←A` side-arrow columns have blank space above them.
    final headerEnd = (y0 - stepY * 0.55).round().clamp(0, h);
    final headerColProj = List<double>.filled(w, 0.0);
    for (var y = 0; y < headerEnd; y++) {
      final base = y * w;
      for (var x = 0; x < w; x++) {
        headerColProj[x] += outline[base + x];
      }
    }

    double x0;
    double stepX;
    if (colBands.length >= questionCount) {
      var bestSliceStart = 0;
      var bestScore = double.negativeInfinity;

      for (var start = 0; start <= colBands.length - questionCount; start++) {
        final slice = colBands.sublist(start, start + questionCount);

        // Compute all adjacent gaps and median inner pitch
        final gaps = <double>[
          for (var i = 1; i < slice.length; i++)
            slice[i].center - slice[i - 1].center,
        ];
        final sortedGaps = List<double>.from(gaps)..sort();
        final medianGap = sortedGaps[sortedGaps.length ~/ 2];
        if (medianGap <= 2.0) continue;

        // Median bubble column width
        final widths = <double>[
          for (final b in slice) (b.end - b.start + 1),
        ]..sort();
        final medianWidth = widths[widths.length ~/ 2];

        // 1. Pitch uniformity penalty (arrows are closer to Q1/Q20 than Q-to-Q pitch)
        var spacingError = 0.0;
        for (final g in gaps) {
          spacingError += (g - medianGap).abs() / medianGap;
        }
        // Extra weight on the outermost gaps (first & last) where arrows attach
        final outerGapError =
            ((gaps.first - medianGap).abs() + (gaps.last - medianGap).abs()) /
                medianGap;

        // 2. Width consistency penalty (arrows are narrower/irregular vs circle diameter)
        var widthError = 0.0;
        for (final b in slice) {
          final bw = b.end - b.start + 1;
          widthError += (bw - medianWidth).abs() / math.max(1.0, medianWidth);
        }

        // 3. Header number presence above the first and last columns (Q1 and Q20)
        double headerScoreAt(double center) {
          if (headerEnd <= 2) return 0.0;
          final hw = math.max(3, (medianWidth * 0.6).round());
          final c = center.round();
          var sum = 0.0;
          for (var x = math.max(0, c - hw); x <= math.min(w - 1, c + hw); x++) {
            sum += headerColProj[x];
          }
          return sum > 0 ? 1.0 : 0.0;
        }

        final headerBonus =
            headerScoreAt(slice.first.center) + headerScoreAt(slice.last.center);

        // 4. Total column energy (bubble columns have 5 circles)
        var energySum = 0.0;
        for (final b in slice) {
          energySum += b.energy;
        }
        final normEnergy = energySum / math.max(1.0, questionCount * (yMax - yMin));

        final score = (headerBonus * 3.0) +
            (normEnergy * 0.5) -
            (spacingError * 4.0) -
            (outerGapError * 6.0) -
            (widthError * 1.5);

        if (score > bestScore) {
          bestScore = score;
          bestSliceStart = start;
        }
      }

      final chosen =
          colBands.sublist(bestSliceStart, bestSliceStart + questionCount);
      // Least-squares linear fit x(k) = x0 + k * stepX across all 20 column centers
      final fit = _linearFitCenters(chosen.map((b) => b.center).toList());
      x0 = fit.intercept;
      stepX = fit.slope;
    } else {
      // Fallback: robust periodic comb search for `questionCount` bubble columns
      final fit = _fitPeriodicComb(
        colProj,
        count: questionCount,
        minStart: w * 0.015,
        maxStart: w * 0.085,
        minStep: w * 0.040,
        maxStep: w * 0.053,
        bandHalfWidth: math.max(2, (w * 0.011).round()),
      );
      x0 = fit.start;
      stepX = fit.step;
    }

    return (x0: x0, stepX: stepX, y0: y0, stepY: stepY);
  }

  static ({double intercept, double slope}) _linearFitCenters(
    List<double> centers,
  ) {
    final n = centers.length;
    if (n <= 1) {
      return (intercept: centers.isEmpty ? 0.0 : centers.first, slope: 1.0);
    }
    final meanX = (n - 1) / 2.0;
    var meanY = 0.0;
    for (final y in centers) {
      meanY += y;
    }
    meanY /= n;

    var num = 0.0;
    var den = 0.0;
    for (var i = 0; i < n; i++) {
      final dx = i - meanX;
      num += dx * (centers[i] - meanY);
      den += dx * dx;
    }
    final slope = den > 0 ? num / den : 1.0;
    final intercept = meanY - slope * meanX;
    return (intercept: intercept, slope: slope);
  }

  static List<({double start, double end, double center, double energy})>
      _extractBands(
    List<double> proj, {
    required double minRatio,
    required int minWidth,
  }) {
    var maxVal = 0.0;
    for (final v in proj) {
      if (v > maxVal) maxVal = v;
    }
    if (maxVal <= 0) return const [];

    final thr = maxVal * minRatio;
    final bands =
        <({double start, double end, double center, double energy})>[];
    var inBand = false;
    var bandStart = 0;

    for (var i = 0; i <= proj.length; i++) {
      final active = i < proj.length && proj[i] >= thr;
      if (active && !inBand) {
        inBand = true;
        bandStart = i;
      } else if (!active && inBand) {
        inBand = false;
        final bandEnd = i - 1;
        if (bandEnd - bandStart + 1 >= minWidth) {
          // Energy-weighted center of the band
          var wSum = 0.0;
          var posSum = 0.0;
          for (var j = bandStart; j <= bandEnd; j++) {
            wSum += proj[j];
            posSum += j * proj[j];
          }
          final center = wSum > 0 ? posSum / wSum : (bandStart + bandEnd) / 2.0;
          bands.add((
            start: bandStart.toDouble(),
            end: bandEnd.toDouble(),
            center: center,
            energy: wSum,
          ));
        }
      }
    }
    return bands;
  }

  static ({double start, double step}) _fitPeriodicComb(
    List<double> proj, {
    required int count,
    required double minStart,
    required double maxStart,
    required double minStep,
    required double maxStep,
    required int bandHalfWidth,
  }) {
    final len = proj.length;
    var bestScore = -1.0;
    var bestStart = (minStart + maxStart) / 2.0;
    var bestStep = (minStep + maxStep) / 2.0;

    const startSteps = 28;
    const pitchSteps = 28;
    for (var si = 0; si <= startSteps; si++) {
      final s = minStart + (maxStart - minStart) * (si / startSteps);
      for (var pi = 0; pi <= pitchSteps; pi++) {
        final st = minStep + (maxStep - minStep) * (pi / pitchSteps);
        final lastPos = s + (count - 1) * st;
        if (lastPos >= len - 2) continue;

        var score = 0.0;
        for (var k = 0; k < count; k++) {
          final center = (s + k * st).round();
          for (var d = -bandHalfWidth; d <= bandHalfWidth; d++) {
            final idx = center + d;
            if (idx >= 0 && idx < len) {
              score += proj[idx];
            }
          }
          // Penalize energy halfway between columns/rows so comb locks onto peaks, not valleys
          if (k < count - 1) {
            final mid = (s + (k + 0.5) * st).round();
            if (mid >= 0 && mid < len) {
              score -= proj[mid] * 1.5;
            }
          }
        }
        if (score > bestScore) {
          bestScore = score;
          bestStart = s;
          bestStep = st;
        }
      }
    }

    return (start: bestStart, step: bestStep);
  }

  static ({double x0, double stepX, double y0, double stepY})
      _fitPeriodicVerticalGrid(
    int w,
    int h, {
    required int questionCount,
    required int optionsCount,
  }) {
    final gridLeft = w * 0.18;
    final gridRight = w * 0.96;
    final gridTop = h * 0.06;
    final gridBottom = h * 0.96;
    final stepX = (gridRight - gridLeft) / optionsCount;
    final stepY = (gridBottom - gridTop) / questionCount;
    return (
      x0: gridLeft + stepX * 0.5,
      stepX: stepX,
      y0: gridTop + stepY * 0.5,
      stepY: stepY,
    );
  }

  static double _sampleCircleFill(
    List<int> mask,
    int w,
    int h,
    double cx,
    double cy,
    double radius,
  ) {
    final r2 = radius * radius;
    final rInt = radius.ceil();
    var total = 0;
    var hits = 0;

    for (var dy = -rInt; dy <= rInt; dy++) {
      final yy = (cy + dy).round();
      if (yy < 0 || yy >= h) continue;
      final rowBase = yy * w;
      for (var dx = -rInt; dx <= rInt; dx++) {
        if (dx * dx + dy * dy > r2) continue;
        final xx = (cx + dx).round();
        if (xx < 0 || xx >= w) continue;
        total++;
        hits += mask[rowBase + xx];
      }
    }
    return total > 0 ? hits / total : 0.0;
  }

  static int computeOtsuThreshold(List<int> luma) {
    final hist = List<int>.filled(256, 0);
    for (final v in luma) {
      hist[v]++;
    }
    final total = luma.length;
    var sumAll = 0.0;
    for (var i = 0; i < 256; i++) {
      sumAll += i * hist[i];
    }

    var sumB = 0.0;
    var wB = 0;
    var bestThr = 128;
    var maxVar = -1.0;

    for (var t = 0; t < 256; t++) {
      wB += hist[t];
      if (wB == 0) continue;
      final wF = total - wB;
      if (wF == 0) break;

      sumB += t * hist[t];
      final mB = sumB / wB;
      final mF = (sumAll - sumB) / wF;
      final diff = mB - mF;
      final variance = wB.toDouble() * wF.toDouble() * diff * diff;
      if (variance > maxVar) {
        maxVar = variance;
        bestThr = t;
      }
    }
    return bestThr;
  }
}
