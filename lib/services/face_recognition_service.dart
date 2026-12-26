import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/models.dart';

class FaceEmbeddingMatch {
  final Student student;
  final double similarity;

  FaceEmbeddingMatch({required this.student, required this.similarity});
}

class ExtractedFaceResult {
  final Rect boundingBox;
  final List<double> embedding;

  ExtractedFaceResult({required this.boundingBox, required this.embedding});
}

class FaceRecognitionService {
  FaceRecognitionService._();
  static final FaceRecognitionService instance = FaceRecognitionService._();

  FaceDetector? _detector;
  Interpreter? _interpreter;
  int _inputSize = 112;
  int _embeddingSize = 192;
  bool _isReady = false;
  String? _initError;

  bool get isReady => _isReady;
  String? get initError => _initError;
  int get inputSize => _inputSize;
  int get embeddingSize => _embeddingSize;

  Future<void> initialize() async {
    if (_isReady) return;
    try {
      _detector ??= FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          enableContours: false,
          enableLandmarks: false,
          enableClassification: false,
          minFaceSize: 0.08,
        ),
      );

      final options = InterpreterOptions()..threads = 4;
      _interpreter = await Interpreter.fromAsset(
        'assets/models/mobilefacenet.tflite',
        options: options,
      );

      final inShape = _interpreter!.getInputTensor(0).shape;
      final outShape = _interpreter!.getOutputTensor(0).shape;
      if (inShape.length >= 3 && inShape[1] > 0) {
        _inputSize = inShape[1];
      }
      if (outShape.isNotEmpty && outShape.last > 0) {
        _embeddingSize = outShape.last;
      }

      _isReady = true;
      _initError = null;
    } catch (e) {
      _initError = e.toString();
      _isReady = false;
    }
  }

  /// Detects faces in a saved image file (used for student enrollment & video frames)
  /// and returns embeddings + bounding boxes in oriented image coordinates.
  Future<List<ExtractedFaceResult>> extractFacesFromFile(
    String imagePath, {
    bool largestOnly = false,
  }) async {
    await initialize();
    if (!_isReady || _detector == null || _interpreter == null) {
      return [];
    }

    final inputImage = InputImage.fromFilePath(imagePath);
    final faces = await _detector!.processImage(inputImage);
    if (faces.isEmpty) return [];

    final bytes = await File(imagePath).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return [];
    final oriented = img.bakeOrientation(decoded);

    List<Face> selected = faces;
    if (largestOnly && faces.length > 1) {
      selected = [
        faces.reduce((a, b) {
          final areaA = a.boundingBox.width * a.boundingBox.height;
          final areaB = b.boundingBox.width * b.boundingBox.height;
          return areaA >= areaB ? a : b;
        }),
      ];
    }

    final List<ExtractedFaceResult> results = [];
    for (final face in selected) {
      final emb = _computeEmbeddingFromImage(oriented, face.boundingBox);
      if (emb != null) {
        results.add(ExtractedFaceResult(boundingBox: face.boundingBox, embedding: emb));
      }
    }
    return results;
  }

  /// Detects and recognizes faces in a live CameraImage frame.
  /// Returns overlay results with bounding boxes in the *oriented* frame coordinate space.
  Future<({List<DetectedFaceResult> faces, Size orientedSize})> processCameraFrame({
    required CameraImage cameraImage,
    required CameraDescription camera,
    required List<Student> students,
    required double threshold,
    required String unknownLabel,
  }) async {
    await initialize();
    if (!_isReady || _detector == null || _interpreter == null) {
      return (faces: <DetectedFaceResult>[], orientedSize: Size.zero);
    }

    final rotation = _rotationFromSensor(camera.sensorOrientation);
    final nv21Bytes = _cameraImageToNv21(cameraImage);
    if (nv21Bytes == null) {
      return (faces: <DetectedFaceResult>[], orientedSize: Size.zero);
    }

    final inputImage = InputImage.fromBytes(
      bytes: nv21Bytes,
      metadata: InputImageMetadata(
        size: Size(cameraImage.width.toDouble(), cameraImage.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: cameraImage.width,
      ),
    );

    final detectedFaces = await _detector!.processImage(inputImage);
    final isQuarterTurn = camera.sensorOrientation == 90 || camera.sensorOrientation == 270;
    final orientedSize = Size(
      (isQuarterTurn ? cameraImage.height : cameraImage.width).toDouble(),
      (isQuarterTurn ? cameraImage.width : cameraImage.height).toDouble(),
    );

    if (detectedFaces.isEmpty) {
      return (faces: <DetectedFaceResult>[], orientedSize: orientedSize);
    }

    final orientedImage = _nv21ToOrientedRgbImage(
      nv21: nv21Bytes,
      width: cameraImage.width,
      height: cameraImage.height,
      rotationDegrees: camera.sensorOrientation,
      mirrorHorizontal: camera.lensDirection == CameraLensDirection.front,
    );

    final results = <DetectedFaceResult>[];
    for (final face in detectedFaces) {
      final rawBox = face.boundingBox;
      // Compute embedding from oriented RGB crop
      final emb = _computeEmbeddingFromImage(orientedImage, rawBox);
      if (emb == null) continue;

      final match = findBestMatch(emb, students, threshold: threshold);
      results.add(
        DetectedFaceResult(
          boundingBox: rawBox,
          studentId: match?.student.id,
          label: match != null ? match.student.name : unknownLabel,
          similarity: match?.similarity ?? 0.0,
          isRecognized: match != null,
        ),
      );
    }

    return (faces: results, orientedSize: orientedSize);
  }

  /// Finds the best matching student using cosine similarity against all stored face embeddings.
  FaceEmbeddingMatch? findBestMatch(
    List<double> queryEmbedding,
    List<Student> students, {
    required double threshold,
  }) {
    if (queryEmbedding.isEmpty || students.isEmpty) return null;

    Student? bestStudent;
    double bestSim = -1.0;

    for (final student in students) {
      if (student.photos.isEmpty) continue;
      for (final photo in student.photos) {
        if (photo.embedding.length != queryEmbedding.length) continue;
        final sim = cosineSimilarity(queryEmbedding, photo.embedding);
        if (sim > bestSim) {
          bestSim = sim;
          bestStudent = student;
        }
      }
    }

    if (bestStudent != null && bestSim >= threshold) {
      return FaceEmbeddingMatch(student: bestStudent, similarity: bestSim);
    }
    return null;
  }

  List<double>? _computeEmbeddingFromImage(img.Image image, Rect box) {
    final interpreter = _interpreter;
    if (interpreter == null) return null;

    // Add slight margin around detected face for better recognition stability
    final padX = box.width * 0.12;
    final padY = box.height * 0.12;

    final left = (box.left - padX).round().clamp(0, image.width - 1);
    final top = (box.top - padY).round().clamp(0, image.height - 1);
    final right = (box.right + padX).round().clamp(left + 1, image.width);
    final bottom = (box.bottom + padY).round().clamp(top + 1, image.height);
    final cropW = right - left;
    final cropH = bottom - top;
    if (cropW < 16 || cropH < 16) return null;

    final cropped = img.copyCrop(image, x: left, y: top, width: cropW, height: cropH);
    final resized = img.copyResize(
      cropped,
      width: _inputSize,
      height: _inputSize,
      interpolation: img.Interpolation.linear,
    );

    // Prepare [1, inputSize, inputSize, 3] float32 input normalized to [-1, 1]
    final input = List.generate(
      1,
      (_) => List.generate(
        _inputSize,
        (y) => List.generate(_inputSize, (x) {
          final p = resized.getPixel(x, y);
          return [
            (p.r.toDouble() - 127.5) / 127.5,
            (p.g.toDouble() - 127.5) / 127.5,
            (p.b.toDouble() - 127.5) / 127.5,
          ];
        }),
      ),
    );

    final output = List.generate(1, (_) => List<double>.filled(_embeddingSize, 0.0));
    interpreter.run(input, output);
    return _l2Normalize(output[0]);
  }

  List<double> _l2Normalize(List<double> vec) {
    double sumSq = 0.0;
    for (final v in vec) {
      sumSq += v * v;
    }
    final norm = math.sqrt(sumSq);
    if (norm < 1e-10) return vec;
    return vec.map((v) => v / norm).toList();
  }

  double cosineSimilarity(List<double> a, List<double> b) {
    double dot = 0.0;
    double normA = 0.0;
    double normB = 0.0;
    for (int i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    final denom = math.sqrt(normA) * math.sqrt(normB);
    if (denom < 1e-10) return 0.0;
    return (dot / denom).clamp(-1.0, 1.0);
  }

  InputImageRotation _rotationFromSensor(int degrees) {
    switch (degrees) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  /// Converts Android CameraImage (either single-plane NV21 or 3-plane YUV_420_888)
  /// into tightly packed NV21 bytes compatible with ML Kit.
  Uint8List? _cameraImageToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;

    if (image.planes.length == 1) {
      return image.planes[0].bytes;
    }
    if (image.planes.length < 3) return null;

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final nv21 = Uint8List(width * height + (width * height ~/ 2));
    int outIdx = 0;

    // Copy Y plane
    final yBytes = yPlane.bytes;
    final yRowStride = yPlane.bytesPerRow;
    final yPixelStride = yPlane.bytesPerPixel ?? 1;
    for (int y = 0; y < height; y++) {
      final rowStart = y * yRowStride;
      if (yPixelStride == 1) {
        nv21.setRange(outIdx, outIdx + width, yBytes, rowStart);
        outIdx += width;
      } else {
        for (int x = 0; x < width; x++) {
          nv21[outIdx++] = yBytes[rowStart + x * yPixelStride];
        }
      }
    }

    // Copy V & U interleaved (NV21 = VU)
    final uBytes = uPlane.bytes;
    final vBytes = vPlane.bytes;
    final uvWidth = width ~/ 2;
    final uvHeight = height ~/ 2;
    final uRowStride = uPlane.bytesPerRow;
    final vRowStride = vPlane.bytesPerRow;
    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;

    for (int y = 0; y < uvHeight; y++) {
      final uRow = y * uRowStride;
      final vRow = y * vRowStride;
      for (int x = 0; x < uvWidth; x++) {
        final vIdx = vRow + x * vPixelStride;
        final uIdx = uRow + x * uPixelStride;
        nv21[outIdx++] = vBytes[vIdx < vBytes.length ? vIdx : vBytes.length - 1];
        nv21[outIdx++] = uBytes[uIdx < uBytes.length ? uIdx : uBytes.length - 1];
      }
    }

    return nv21;
  }

  /// Converts NV21 to an upright RGB image matching ML Kit's oriented coordinates.
  img.Image _nv21ToOrientedRgbImage({
    required Uint8List nv21,
    required int width,
    required int height,
    required int rotationDegrees,
    required bool mirrorHorizontal,
  }) {
    final rgb = img.Image(width: width, height: height);
    final frameSize = width * height;

    for (int y = 0; y < height; y++) {
      final yOffset = y * width;
      final uvOffset = frameSize + (y >> 1) * width;
      for (int x = 0; x < width; x++) {
        final yp = nv21[yOffset + x] & 0xFF;
        final uvIdx = uvOffset + (x & ~1);
        final v = (nv21[uvIdx] & 0xFF) - 128;
        final u = (nv21[uvIdx + 1] & 0xFF) - 128;

        int r = (yp + 1.402 * v).round();
        int g = (yp - 0.344136 * u - 0.714136 * v).round();
        int b = (yp + 1.772 * u).round();

        if (r < 0) r = 0;
        if (r > 255) r = 255;
        if (g < 0) g = 0;
        if (g > 255) g = 255;
        if (b < 0) b = 0;
        if (b > 255) b = 255;

        rgb.setPixelRgb(x, y, r, g, b);
      }
    }

    img.Image oriented = rgb;
    if (rotationDegrees != 0) {
      oriented = img.copyRotate(rgb, angle: rotationDegrees);
    }
    if (mirrorHorizontal) {
      oriented = img.flipHorizontal(oriented);
    }
    return oriented;
  }

  Future<void> dispose() async {
    await _detector?.close();
    _detector = null;
    _interpreter?.close();
    _interpreter = null;
    _isReady = false;
  }
}
