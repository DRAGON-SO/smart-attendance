import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/face_recognition_service.dart';
import '../services/media_channel_service.dart';
import '../state/app_provider.dart';
import '../widgets/face_overlay_painter.dart';

class ScanScreen extends StatefulWidget {
  final int initialMode; // 0 = live camera, 1 = video scan
  final bool isVisible;

  const ScanScreen({
    super.key,
    this.initialMode = 0,
    required this.isVisible,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  late int _mode; // 0 = live camera, 1 = video
  ScanActionMode _actionMode = ScanActionMode.checkIn;

  // Live Camera state
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  CameraController? _cameraController;
  bool _isInitializingCamera = false;
  bool _permissionDenied = false;
  bool _isScanningActive = true;
  bool _isProcessingFrame = false;
  DateTime _lastProcessedAt = DateTime.fromMillisecondsSinceEpoch(0);

  List<DetectedFaceResult> _overlayFaces = [];
  Size _orientedFrameSize = Size.zero;
  final Map<int, DateTime> _sessionMatchTimes = {};
  final List<VideoMatchItem> _liveLoggedMatches = [];

  // Video Scan state
  bool _isAnalyzingVideo = false;
  bool _cancelVideoScan = false;
  double _videoProgress = 0.0;
  int _framesScanned = 0;
  int _totalFramesPlanned = 0;
  int _totalFacesFoundInVideo = 0;
  String? _videoError;
  final List<VideoMatchItem> _videoMatches = [];
  final Set<int> _videoMatchedStudentIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mode = widget.initialMode;
    if (widget.isVisible && _mode == 0) {
      _initCamera();
    }
  }

  @override
  void didUpdateWidget(covariant ScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible && _mode == 0) {
      _initCamera();
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _disposeCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _disposeCamera();
    } else if (state == AppLifecycleState.resumed && widget.isVisible && _mode == 0) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    if (_isInitializingCamera || _cameraController != null) return;
    setState(() {
      _isInitializingCamera = true;
      _permissionDenied = false;
    });

    final camPerm = await Permission.camera.request();
    if (!camPerm.isGranted) {
      if (mounted) {
        setState(() {
          _permissionDenied = true;
          _isInitializingCamera = false;
        });
      }
      return;
    }

    try {
      await FaceRecognitionService.instance.initialize();
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _isInitializingCamera = false);
        return;
      }

      // Default to rear camera for scanning classrooms
      if (_cameraIndex >= _cameras.length) _cameraIndex = 0;
      final controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;
      await controller.startImageStream(_onCameraFrame);
    } catch (_) {
      // Fallback to YUV420 if NV21 not supported on specific Android device
      try {
        final controller = CameraController(
          _cameras[_cameraIndex],
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.yuv420,
        );
        await controller.initialize();
        if (!mounted) {
          await controller.dispose();
          return;
        }
        _cameraController = controller;
        await controller.startImageStream(_onCameraFrame);
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _isInitializingCamera = false);
    }
  }

  Future<void> _disposeCamera() async {
    final ctrl = _cameraController;
    _cameraController = null;
    if (ctrl != null) {
      try {
        if (ctrl.value.isStreamingImages) {
          await ctrl.stopImageStream();
        }
      } catch (_) {}
      try {
        await ctrl.dispose();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _overlayFaces = [];
        _isProcessingFrame = false;
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    await _disposeCamera();
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _initCamera();
  }

  Future<void> _onCameraFrame(CameraImage image) async {
    if (!_isScanningActive || _isProcessingFrame || !mounted || _mode != 0) return;
    final now = DateTime.now();
    if (now.difference(_lastProcessedAt).inMilliseconds < 500) return;

    _isProcessingFrame = true;
    _lastProcessedAt = now;

    try {
      final provider = context.read<AppProvider>();
      final s = AppStrings.of(context);
      final camera = _cameras[_cameraIndex];

      final res = await FaceRecognitionService.instance.processCameraFrame(
        cameraImage: image,
        camera: camera,
        students: provider.students,
        threshold: provider.matchThreshold,
        unknownLabel: s.unknownFace,
      );

      if (!mounted) return;

      for (final face in res.faces) {
        if (face.isRecognized && face.studentId != null) {
          final student = provider.students.where((st) => st.id == face.studentId).firstOrNull;
          if (student != null) {
            final lastSeen = _sessionMatchTimes[student.id!];
            if (lastSeen == null || now.difference(lastSeen).inSeconds >= 8) {
              _sessionMatchTimes[student.id!] = now;
              final logged = await provider.logRecognizedStudent(
                student: student,
                mode: _actionMode,
                source: AttendanceSource.camera,
                confidence: face.similarity,
                eventTime: now,
              );
              if (logged.isNewEvent && mounted) {
                final statusMsg = _actionMode == ScanActionMode.checkOut
                    ? '${s.markedCheckOut}: ${student.name}'
                    : (logged.record.status == AttendanceStatus.late
                        ? '${s.markedLate}: ${student.name}'
                        : '${s.markedCheckIn}: ${student.name}');
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(statusMsg),
                    backgroundColor: AppColors.primary,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
              if (mounted) {
                _liveLoggedMatches.removeWhere((m) => m.student.id == student.id);
                _liveLoggedMatches.insert(
                  0,
                  VideoMatchItem(
                    student: student,
                    confidence: face.similarity,
                    videoOffsetMs: 0,
                    loggedAt: now,
                  ),
                );
              }
            }
          }
        }
      }

      if (mounted) {
        setState(() {
          _overlayFaces = res.faces;
          _orientedFrameSize = res.orientedSize;
        });
      }
    } catch (_) {
      // Skip malformed frame safely
    } finally {
      _isProcessingFrame = false;
    }
  }

  Future<void> _pickAndAnalyzeVideo(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? videoFile = await picker.pickVideo(
      source: source,
      maxDuration: const Duration(minutes: 5),
    );
    if (videoFile == null || !mounted) return;

    final provider = context.read<AppProvider>();
    final intervalMs = (provider.videoIntervalSeconds * 1000).round().clamp(500, 4000);

    setState(() {
      _isAnalyzingVideo = true;
      _cancelVideoScan = false;
      _videoProgress = 0.0;
      _framesScanned = 0;
      _totalFramesPlanned = 0;
      _totalFacesFoundInVideo = 0;
      _videoError = null;
      _videoMatches.clear();
      _videoMatchedStudentIds.clear();
    });

    final tempDir = await getTemporaryDirectory();
    final framesDir = Directory(p.join(tempDir.path, 'video_scan_frames'));
    if (await framesDir.exists()) {
      await framesDir.delete(recursive: true);
    }
    await framesDir.create(recursive: true);

    try {
      await FaceRecognitionService.instance.initialize();
      final meta = await MediaChannelService.getVideoMetadata(videoFile.path);
      final durationMs = meta.durationMs;
      if (durationMs <= 0) {
        throw Exception('Could not read video duration');
      }

      final timestamps = <int>[];
      for (int t = 0; t <= durationMs; t += intervalMs) {
        timestamps.add(t);
        if (timestamps.length >= 120) break; // Safety cap
      }

      if (mounted) {
        setState(() => _totalFramesPlanned = timestamps.length);
      }

      for (int i = 0; i < timestamps.length; i++) {
        if (_cancelVideoScan || !mounted) break;

        final timeMs = timestamps[i];
        final framePath = p.join(framesDir.path, 'frame_$i.jpg');
        final extracted = await MediaChannelService.extractVideoFrame(
          videoPath: videoFile.path,
          timeMs: timeMs,
          outPath: framePath,
          maxDim: 1080,
        );

        if (extracted != null && File(extracted).existsSync()) {
          final faces = await FaceRecognitionService.instance.extractFacesFromFile(extracted);
          _totalFacesFoundInVideo += faces.length;

          for (final face in faces) {
            final match = FaceRecognitionService.instance.findBestMatch(
              face.embedding,
              provider.students,
              threshold: provider.matchThreshold,
            );
            if (match != null && match.student.id != null) {
              final sid = match.student.id!;
              if (!_videoMatchedStudentIds.contains(sid)) {
                _videoMatchedStudentIds.add(sid);
                final now = DateTime.now();
                await provider.logRecognizedStudent(
                  student: match.student,
                  mode: _actionMode,
                  source: AttendanceSource.video,
                  confidence: match.similarity,
                  eventTime: now,
                );
                _videoMatches.add(
                  VideoMatchItem(
                    student: match.student,
                    confidence: match.similarity,
                    videoOffsetMs: timeMs,
                    loggedAt: now,
                  ),
                );
              }
            }
          }

          try {
            await File(extracted).delete();
          } catch (_) {}
        }

        if (mounted) {
          setState(() {
            _framesScanned = i + 1;
            _videoProgress = (i + 1) / timestamps.length;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _videoError = e.toString());
    } finally {
      try {
        if (await framesDir.exists()) await framesDir.delete(recursive: true);
      } catch (_) {}
      if (mounted) setState(() => _isAnalyzingVideo = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final provider = context.watch<AppProvider>();
    final hasEmbeddings = provider.totalEmbeddingsCount > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.navScan),
        actions: [
          if (_mode == 0 && _cameras.length > 1)
            IconButton(
              tooltip: s.switchCamera,
              onPressed: _switchCamera,
              icon: const Icon(Icons.flip_camera_android_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          // Top controls bar: Live Camera vs Video Scan + Check-in vs Check-out
          Container(
            color: cs.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      icon: const Icon(Icons.videocam_rounded, size: 18),
                      label: Text(s.liveCameraMode),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: const Icon(Icons.video_file_rounded, size: 18),
                      label: Text(s.videoScanMode),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (sel) async {
                    final next = sel.first;
                    if (next == _mode) return;
                    setState(() => _mode = next);
                    if (next == 0) {
                      await _initCamera();
                    } else {
                      await _disposeCamera();
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ModePillButton(
                        active: _actionMode == ScanActionMode.checkIn,
                        label: s.checkInMode,
                        icon: Icons.login_rounded,
                        color: AppColors.present,
                        onTap: () => setState(() => _actionMode = ScanActionMode.checkIn),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ModePillButton(
                        active: _actionMode == ScanActionMode.checkOut,
                        label: s.checkOutMode,
                        icon: Icons.logout_rounded,
                        color: AppColors.checkedOut,
                        onTap: () => setState(() => _actionMode = ScanActionMode.checkOut),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (!hasEmbeddings)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.lateSoftLight,
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: AppColors.late, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.noFacesRegistered,
                      style: const TextStyle(color: Color(0xFF92400E), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: _mode == 0 ? _buildLiveCameraView(s, cs) : _buildVideoScanView(s, cs, provider),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveCameraView(AppStrings s, ColorScheme cs) {
    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.camera_alt_outlined, size: 52, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(s.cameraPermissionDenied, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _initCamera,
                child: Text(s.startScanning),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _cameraController;
    if (_isInitializingCamera || controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    final isFront = _cameras[_cameraIndex].lensDirection == CameraLensDirection.front;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Camera preview with full cover fit
        ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: controller.value.previewSize?.height ?? 720,
                height: controller.value.previewSize?.width ?? 1280,
                child: CameraPreview(controller),
              ),
            ),
          ),
        ),

        // Live face bounding boxes & labels
        CustomPaint(
          painter: FaceOverlayPainter(
            faces: _overlayFaces,
            imageSize: _orientedFrameSize,
            isFrontCamera: isFront,
          ),
        ),

        // Bottom tray with Pause/Resume & recently detected students
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _isScanningActive ? AppColors.primaryLight : Colors.amber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${s.detectedInSession}: ${_liveLoggedMatches.length}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _isScanningActive ? Colors.white.withValues(alpha: 0.18) : AppColors.primaryLight,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      onPressed: () => setState(() => _isScanningActive = !_isScanningActive),
                      icon: Icon(_isScanningActive ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 18),
                      label: Text(_isScanningActive ? s.pauseScanning : s.startScanning),
                    ),
                  ],
                ),
                if (_liveLoggedMatches.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _liveLoggedMatches.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final item = _liveLoggedMatches[idx];
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle, color: Colors.white, size: 14),
                              const SizedBox(width: 5),
                              Text(
                                '${item.student.name} (${(item.confidence * 100).round()}%)',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoScanView(AppStrings s, ColorScheme cs, AppProvider provider) {
    final timeFmt = DateFormat('hh:mm:ss a');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(Icons.video_camera_back_rounded, size: 32, color: cs.primary),
                ),
                const SizedBox(height: 12),
                Text(
                  s.scanVideo,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  s.scanVideoDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isAnalyzingVideo ? null : () => _pickAndAnalyzeVideo(ImageSource.camera),
                        icon: const Icon(Icons.videocam_rounded),
                        label: Text(s.recordVideo, textAlign: TextAlign.center),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isAnalyzingVideo ? null : () => _pickAndAnalyzeVideo(ImageSource.gallery),
                        icon: const Icon(Icons.video_library_rounded),
                        label: Text(s.pickVideo, textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        if (_isAnalyzingVideo) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.analyzingVideo,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _cancelVideoScan = true),
                        child: Text(s.stopScan),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: _videoProgress, minHeight: 8),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${s.framesScanned}: $_framesScanned / $_totalFramesPlanned',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                      Text(
                        '${s.facesFound}: $_totalFacesFoundInVideo',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                      Text(
                        '${(_videoProgress * 100).round()}%',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.primary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],

        if (_videoError != null) ...[
          const SizedBox(height: 12),
          Card(
            color: AppColors.absentSoftLight,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _videoError!,
                style: const TextStyle(color: AppColors.absent, fontSize: 12.5),
              ),
            ),
          ),
        ],

        if (!_isAnalyzingVideo && _framesScanned > 0) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniStat(label: s.framesScanned, value: '$_framesScanned'),
                  _MiniStat(label: s.facesFound, value: '$_totalFacesFoundInVideo'),
                  _MiniStat(label: s.studentsMatched, value: '${_videoMatches.length}'),
                ],
              ),
            ),
          ),
        ],

        if (_videoMatches.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            '${s.studentsMatched} (${_videoMatches.length})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _videoMatches.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, idx) {
                final m = _videoMatches[idx];
                final photoPath = m.student.primaryPhotoPath;
                final offsetSec = (m.videoOffsetMs / 1000).toStringAsFixed(1);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cs.primaryContainer,
                    backgroundImage: photoPath != null && File(photoPath).existsSync()
                        ? FileImage(File(photoPath))
                        : null,
                    child: photoPath == null || !File(photoPath).existsSync()
                        ? Icon(Icons.person, color: cs.primary)
                        : null,
                  ),
                  title: Text(m.student.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${timeFmt.format(m.loggedAt)} • @${offsetSec}s',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.presentSoftLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${(m.confidence * 100).round()}%',
                      style: const TextStyle(
                        color: AppColors.present,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _ModePillButton extends StatelessWidget {
  final bool active;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ModePillButton({
    required this.active,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : cs.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? color : cs.outline, width: active ? 1.5 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? color : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? color : cs.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: cs.primary)),
        Text(label, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
      ],
    );
  }
}
