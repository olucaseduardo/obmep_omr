import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';

class YoloModelMetadata {
  const YoloModelMetadata({
    required this.inputShape,
    required this.outputShape,
    required this.inputType,
    required this.outputType,
    required this.loadTimeMs,
  });

  final List<int> inputShape;
  final List<int> outputShape;
  final String inputType;
  final String outputType;
  final int loadTimeMs;
}

class PlatformYoloInterpreter {
  Interpreter? _interpreter;
  YoloModelMetadata? _metadata;
  int _outputElementCount = 0;

  bool get isSupported => true;
  bool get isLoaded => _interpreter != null;
  YoloModelMetadata? get metadata => _metadata;

  Future<YoloModelMetadata> load(String assetPath) async {
    if (_interpreter != null && _metadata != null) {
      return _metadata!;
    }

    final sw = Stopwatch()..start();
    final options = InterpreterOptions()..threads = 4;
    final interpreter = await Interpreter.fromAsset(assetPath, options: options);
    interpreter.allocateTensors();
    sw.stop();

    final inTensor = interpreter.getInputTensor(0);
    final outTensor = interpreter.getOutputTensor(0);
    final outShape = List<int>.from(outTensor.shape);
    var outCount = 1;
    for (final d in outShape) {
      outCount *= d;
    }

    _interpreter = interpreter;
    _outputElementCount = outCount;
    _metadata = YoloModelMetadata(
      inputShape: List<int>.from(inTensor.shape),
      outputShape: outShape,
      inputType: inTensor.type.toString(),
      outputType: outTensor.type.toString(),
      loadTimeMs: sw.elapsedMilliseconds,
    );
    return _metadata!;
  }

  Float32List run(Float32List input) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('O modelo TFLite ainda não foi carregado.');
    }
    final output = Float32List(_outputElementCount);
    // Passing ByteBuffer copies float32 bytes directly into/out of the C tensor
    // without allocating nested 4D Dart lists.
    interpreter.run(input.buffer, output.buffer);
    return output;
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
    _metadata = null;
  }
}
