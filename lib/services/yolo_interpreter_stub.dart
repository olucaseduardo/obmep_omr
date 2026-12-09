import 'dart:typed_data';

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
  bool get isSupported => false;
  bool get isLoaded => false;
  YoloModelMetadata? get metadata => null;

  Future<YoloModelMetadata> load(String assetPath) async {
    throw UnsupportedError(
      'Execução nativa do TensorFlow Lite requer Android, iOS, macOS, Windows ou Linux.',
    );
  }

  Float32List run(Float32List input) {
    throw UnsupportedError(
      'Execução nativa do TensorFlow Lite não é suportada na Web.',
    );
  }

  void close() {}
}
