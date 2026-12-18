import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;

class Detection {
  const Detection({
    required this.label,
    required this.confidence,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String label;
  final double confidence;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

class LoadedDetector {
  LoadedDetector({
    required this.interpreter,
    required this.classNames,
    required this.inputSize,
    required this.layout,
    required this.confidenceThreshold,
    required this.nmsIou,
  })  : _input = interpreter.getInputTensors().single,
        _output = interpreter.getOutputTensors().single {
    if (_input.type != TensorType.float32) {
      throw StateError('Only float32 detector inputs are supported.');
    }
    if (_input.shape.length != 4 ||
        _input.shape.first != 1 ||
        _input.shape[1] != inputSize ||
        _input.shape[2] != inputSize ||
        _input.shape[3] != 3) {
      throw StateError(
        'Expected NHWC detector input [1,$inputSize,$inputSize,3]; got ${_input.shape}.',
      );
    }
    if (_output.shape.length != 3 || _output.shape.first != 1) {
      throw StateError('Expected one batched raw detector output; got ${_output.shape}.');
    }
  }

  final Interpreter interpreter;
  final List<String> classNames;
  final int inputSize;
  final String layout;
  final double confidenceThreshold;
  final double nmsIou;
  final Tensor _input;
  final Tensor _output;

  List<Detection> detect(Uint8List encodedImage) {
    final decoded = img.decodeImage(encodedImage);
    if (decoded == null) {
      throw const FormatException('Image bytes could not be decoded.');
    }
    final gain = (inputSize / decoded.width)
        .clamp(0, inputSize / decoded.height)
        .toDouble();
    final resizedWidth = (decoded.width * gain).round();
    final resizedHeight = (decoded.height * gain).round();
    final resized = img.copyResize(
      decoded,
      width: resizedWidth,
      height: resizedHeight,
      interpolation: img.Interpolation.linear,
    );
    final padLeft = (inputSize - resizedWidth) ~/ 2;
    final padTop = (inputSize - resizedHeight) ~/ 2;
    final canvas = img.Image(width: inputSize, height: inputSize);
    img.fill(canvas, color: img.ColorRgb8(114, 114, 114));
    img.compositeImage(canvas, resized, dstX: padLeft, dstY: padTop);

    final inputValues = _toModelInput(canvas, layout);
    final input = _reshape(inputValues, _input.shape);
    final output = _zeros(_output.shape);
    interpreter.run(input, output);
    final outputValues = _flatten(output);

    final outputHeight = _output.shape[1];
    final outputWidth = _output.shape[2];
    final attributes = 4 + classNames.length;
    final channelMajor = outputHeight == attributes;
    final candidateMajor = outputWidth == attributes;
    if (channelMajor == candidateMajor) {
      throw StateError(
        'Output shape ${_output.shape} does not match ${classNames.length} classes.',
      );
    }
    final candidateCount = channelMajor ? outputWidth : outputHeight;
    double valueAt(int candidate, int attribute) => channelMajor
        ? outputValues[attribute * candidateCount + candidate]
        : outputValues[candidate * attributes + attribute];

    final candidates = <_Candidate>[];
    for (var index = 0; index < candidateCount; index++) {
      var classId = 0;
      var confidence = valueAt(index, 4);
      for (var classIndex = 1; classIndex < classNames.length; classIndex++) {
        final score = valueAt(index, 4 + classIndex);
        if (score > confidence) {
          classId = classIndex;
          confidence = score;
        }
      }
      if (!confidence.isFinite || confidence < confidenceThreshold) continue;

      final centerX = valueAt(index, 0);
      final centerY = valueAt(index, 1);
      final boxWidth = valueAt(index, 2);
      final boxHeight = valueAt(index, 3);
      if (![centerX, centerY, boxWidth, boxHeight].every((v) => v.isFinite) ||
          boxWidth <= 0 ||
          boxHeight <= 0) {
        continue;
      }
      candidates.add(
        _Candidate(
          classId: classId,
          confidence: confidence,
          left: ((centerX - boxWidth / 2 - padLeft) / gain)
              .clamp(0, decoded.width)
              .toDouble(),
          top: ((centerY - boxHeight / 2 - padTop) / gain)
              .clamp(0, decoded.height)
              .toDouble(),
          right: ((centerX + boxWidth / 2 - padLeft) / gain)
              .clamp(0, decoded.width)
              .toDouble(),
          bottom: ((centerY + boxHeight / 2 - padTop) / gain)
              .clamp(0, decoded.height)
              .toDouble(),
        ),
      );
    }
    return _suppress(candidates)
        .map(
          (candidate) => Detection(
            label: classNames[candidate.classId],
            confidence: candidate.confidence,
            left: candidate.left,
            top: candidate.top,
            right: candidate.right,
            bottom: candidate.bottom,
          ),
        )
        .toList(growable: false);
  }

  void close() => interpreter.close();

  Float32List _toModelInput(img.Image image, String tensorLayout) {
    final values = Float32List(inputSize * inputSize * 3);
    for (var y = 0; y < inputSize; y++) {
      for (var x = 0; x < inputSize; x++) {
        final pixel = image.getPixel(x, y);
        final channels = [pixel.r / 255, pixel.g / 255, pixel.b / 255];
        for (var channel = 0; channel < 3; channel++) {
          final index = tensorLayout == 'NHWC'
              ? ((y * inputSize + x) * 3) + channel
              : (channel * inputSize * inputSize) + (y * inputSize) + x;
          values[index] = channels[channel];
        }
      }
    }
    return values;
  }

  List<dynamic> _reshape(Float32List values, List<int> shape) {
    if (shape.length == 1) return values.toList(growable: false);
    final itemSize = shape.skip(1).fold<int>(1, (a, b) => a * b);
    return List.generate(
      shape.first,
      (index) => _reshape(
        Float32List.sublistView(values, index * itemSize, (index + 1) * itemSize),
        shape.skip(1).toList(),
      ),
      growable: false,
    );
  }

  List<dynamic> _zeros(List<int> shape) {
    if (shape.length == 1) return List<double>.filled(shape.first, 0);
    return List.generate(
      shape.first,
      (_) => _zeros(shape.skip(1).toList()),
      growable: false,
    );
  }

  List<double> _flatten(Object value) {
    if (value is num) return [value.toDouble()];
    if (value is Iterable) {
      return value.expand<double>((item) => _flatten(item)).toList(growable: false);
    }
    throw FormatException('Unexpected LiteRT output value: ${value.runtimeType}');
  }

  List<_Candidate> _suppress(List<_Candidate> candidates) {
    final kept = <_Candidate>[];
    final classIds = candidates.map((candidate) => candidate.classId).toSet();
    for (final classId in classIds) {
      final sorted = candidates.where((c) => c.classId == classId).toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));
      final classKept = <_Candidate>[];
      for (final candidate in sorted) {
        if (classKept.every((other) => _iou(candidate, other) <= nmsIou)) {
          classKept.add(candidate);
        }
      }
      kept.addAll(classKept);
    }
    kept.sort((a, b) => b.confidence.compareTo(a.confidence));
    return kept;
  }

  double _iou(_Candidate a, _Candidate b) {
    final left = a.left > b.left ? a.left : b.left;
    final top = a.top > b.top ? a.top : b.top;
    final right = a.right < b.right ? a.right : b.right;
    final bottom = a.bottom < b.bottom ? a.bottom : b.bottom;
    final intersection = (right - left).clamp(0, double.infinity) *
        (bottom - top).clamp(0, double.infinity);
    final areaA = (a.right - a.left) * (a.bottom - a.top);
    final areaB = (b.right - b.left) * (b.bottom - b.top);
    final union = areaA + areaB - intersection;
    return union > 0 ? intersection / union : 0;
  }
}

class _Candidate {
  const _Candidate({
    required this.classId,
    required this.confidence,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final int classId;
  final double confidence;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

class ModelLoader {
  static const manifestAsset = 'assets/models/model_manifest.json';

  Future<LoadedDetector> load() async {
    final manifestText = await rootBundle.loadString(manifestAsset);
    final decoded = jsonDecode(manifestText);
    if (decoded is! Map<String, dynamic> || decoded['status'] != 'ready') {
      throw const FormatException('The local detector manifest is not ready.');
    }
    final asset = decoded['model_asset'];
    final expectedHash = decoded['sha256'];
    final classNames = decoded['class_names'];
    final inputSize = decoded['input_size'];
    final layout = decoded['layout'];
    if (asset is! String ||
        expectedHash is! String ||
        classNames is! List ||
        classNames.isEmpty ||
        classNames.any((name) => name is! String) ||
        inputSize is! int ||
        layout is! String ||
        !{'NHWC', 'NCHW'}.contains(layout)) {
      throw const FormatException('The local detector manifest is incomplete or invalid.');
    }
    if (layout != 'NHWC') {
      throw const FormatException('This app build currently requires an NHWC model input.');
    }
    final confidenceThreshold =
        (decoded['confidence_threshold'] as num?)?.toDouble() ?? 0.35;
    final nmsIou = (decoded['nms_iou'] as num?)?.toDouble() ?? 0.45;
    if (confidenceThreshold < 0 ||
        confidenceThreshold > 1 ||
        nmsIou < 0 ||
        nmsIou > 1) {
      throw const FormatException('Confidence and NMS thresholds must be between 0 and 1.');
    }
    final assetData = await rootBundle.load(asset);
    final bytes = assetData.buffer.asUint8List(
      assetData.offsetInBytes,
      assetData.lengthInBytes,
    );
    final actualHash = sha256.convert(bytes).toString();
    if (actualHash != expectedHash) {
      throw StateError('Detector SHA-256 does not match its manifest.');
    }
    await initializeWeb();
    final interpreter = await Interpreter.fromBytes(bytes);
    try {
      return LoadedDetector(
        interpreter: interpreter,
        classNames: classNames.cast<String>(),
        inputSize: inputSize,
        layout: layout,
        confidenceThreshold: confidenceThreshold,
        nmsIou: nmsIou,
      );
    } on Object {
      interpreter.close();
      rethrow;
    }
  }

  Future<bool> hasManifest() async {
    try {
      await rootBundle.loadString(manifestAsset);
      return true;
    } on FlutterError {
      return false;
    }
  }
}
