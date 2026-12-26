import 'package:flutter/services.dart';

class VideoMetadata {
  final int durationMs;
  final int width;
  final int height;
  final int rotation;

  VideoMetadata({
    required this.durationMs,
    required this.width,
    required this.height,
    required this.rotation,
  });
}

class MediaChannelService {
  static const MethodChannel _channel = MethodChannel('com.smartattendance/media');

  static Future<VideoMetadata> getVideoMetadata(String videoPath) async {
    final Map<dynamic, dynamic>? res = await _channel.invokeMethod(
      'getVideoMetadata',
      {'path': videoPath},
    );
    return VideoMetadata(
      durationMs: (res?['durationMs'] as num?)?.toInt() ?? 0,
      width: (res?['width'] as num?)?.toInt() ?? 0,
      height: (res?['height'] as num?)?.toInt() ?? 0,
      rotation: (res?['rotation'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<String?> extractVideoFrame({
    required String videoPath,
    required int timeMs,
    required String outPath,
    int maxDim = 1080,
  }) async {
    final String? result = await _channel.invokeMethod(
      'extractVideoFrame',
      {
        'path': videoPath,
        'timeMs': timeMs,
        'outPath': outPath,
        'maxDim': maxDim,
      },
    );
    return result;
  }

  static Future<List<String>> renderPdfPages({
    required String pdfPath,
    required String outDir,
    int maxPages = 10,
  }) async {
    final List<dynamic>? paths = await _channel.invokeMethod(
      'renderPdfPages',
      {
        'path': pdfPath,
        'outDir': outDir,
        'maxPages': maxPages,
      },
    );
    return paths?.map((e) => e.toString()).toList() ?? [];
  }

  static Future<String?> savePdfToDownloads({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final String? location = await _channel.invokeMethod(
      'savePdfToDownloads',
      {
        'bytes': bytes,
        'fileName': fileName,
      },
    );
    return location;
  }
}
