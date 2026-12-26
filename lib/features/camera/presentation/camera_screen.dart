import 'package:surveycam/features/overlay/presentation/studio_art.dart';
import 'dart:async';
import 'package:surveycam/core/monetization/team_work.dart';
import 'package:camera/camera.dart' hide CameraLensType;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:surveycam/core/monetization/pro_membership_entry.dart';
import 'package:surveycam/core/services/location_service.dart';
import 'package:surveycam/core/services/rate_us_service.dart';
import 'package:surveycam/core/services/weather_service.dart';
import 'package:surveycam/core/utils/overlay_utils.dart';
import 'package:surveycam/core/utils/developer_info_dialog.dart';
import 'package:surveycam/core/utils/device_orientation_provider.dart';
import 'package:surveycam/core/utils/direction_utils.dart';
import 'package:surveycam/core/utils/focus_point_provider.dart';
import 'package:surveycam/features/compass/presentation/compass_provider.dart';
import 'package:surveycam/features/gallery/data/gallery_folder_screen.dart';
import 'package:surveycam/features/gallery/presentation/last_image_provider.dart';
import 'package:surveycam/features/location/domain/location_fix.dart';
import 'package:surveycam/features/location/presentation/location_viewmodel.dart';
import 'package:surveycam/features/overlay/presentation/live_overlay_painter.dart';
import 'package:surveycam/features/overlay/presentation/overlay_preview_state.dart';
import 'package:surveycam/features/overlay/presentation/overlay_render_snapshot_provider.dart';
import 'package:surveycam/features/overlay/presentation/overlay_settings_provider.dart';
import 'package:surveycam/features/projects/presentation/project_picker_sheet.dart';
import 'package:surveycam/features/projects/presentation/project_provider.dart';
import 'package:surveycam/privacypolicy/privacyProvider.dart';
import '../../overlay/domain/overlay_settings.dart';
import '../domain/camera_lens_type.dart';

import 'package:surveycam/features/camera/data/CameraState.dart';
import 'package:surveycam/features/camera/domain/camera_interaction_utils.dart';
import 'camera_settings_provider.dart';
import 'camera_zoom_hud.dart';
import 'camera_viewmodel.dart';
import 'capture_button.dart';
import 'studio_sheet.dart';
import 'note_input_sheet.dart';
import 'processing_bubble_layout.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  bool _showExposure = false;
  Timer? _dateTimer;
  Timer? _focusTimer;
  Timer? _recordingTimer;
  Timer? _zoomIndicatorTimer;
  Timer? _shutterFeedbackTimer;
  Timer? _processingBubbleIdleTimer;
  Duration _recordingElapsed = Duration.zero;
  DateTime? _recordingStartedAt;
  double _zoomGestureTarget = 1.0;
  double _lastZoomGestureScale = 1.0;
  int _zoomPointerCount = 0;
  bool _zoomScalePrimed = false;
  final ValueNotifier<double> _zoomHudValue = ValueNotifier<double>(1.0);
  bool _zoomGestureActive = false;
  bool _zoomGestureSettling = false;
  int _zoomGestureEpoch = 0;
  bool _showZoomIndicator = false;
  bool _isCapturing = false;
  bool _showShutterFeedback = false;
  int _shutterFeedbackTick = 0;
  bool _processingBubbleExpanded = false;
  bool _processingBubbleDimmed = false;
  Offset? _processingBubbleOffset;
  Position? _lastWeatherFetchPosition;
  Position? _lastAddressFetchPosition;
  DateTime? _lastWeatherFetchAt;
  DateTime? _lastAddressFetchAt;
  int _weatherFetchSerial = 0;
  int _addressFetchSerial = 0;

  static const Duration _weatherFetchInterval = Duration(minutes: 1);
  static const Duration _addressFetchInterval = Duration(seconds: 30);
  static const double _weatherFetchDistanceMeters = 50;
  static const double _addressFetchDistanceMeters = 25;

  @override
  void initState() {
    super.initState();

    /// INITIALIZE CAMERA FIRST, THEN NON-CRITICAL PROMPTS
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await RateUsService.init();
      if (mounted) {
        await RateUsService.showRateDialogIfMeetsCriteria(context);
      }
    });

    /// DATE TIME UPDATE TIMER
    // Riverpod forbids provider writes while the first widget tree is being
    // built. Start the clock immediately after that first frame instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateOverlayDateTime();
      _dateTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          if (mounted) _updateOverlayDateTime();
        },
      );
    });
  }

  void _updateOverlayDateTime() {
    final current = ref.read(overlayPreviewProvider);
    final settings = ref.read(overlaySettingsProvider);
    ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
      dateTime: OverlayUtils.formatDateTime(
        DateTime.now(),
        settings.language,
        settings.use24HourTime,
      ),
    );
  }

  void _startRecordingTimer() {
    _recordingStartedAt = DateTime.now();
    _recordingElapsed = Duration.zero;
    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final startedAt = _recordingStartedAt;
      if (!mounted || startedAt == null) return;
      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed.inSeconds == _recordingElapsed.inSeconds) return;
      setState(() => _recordingElapsed = elapsed);
    });
  }

  void _stopRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _recordingStartedAt = null;
    if (mounted) {
      setState(() => _recordingElapsed = Duration.zero);
    }
  }

  void _showZoomTemporarily() {
    _zoomIndicatorTimer?.cancel();
    if (!_showZoomIndicator && mounted) {
      setState(() => _showZoomIndicator = true);
    }
    _zoomIndicatorTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _showZoomIndicator = false);
    });
  }

  void _updateZoomHud(double zoom) {
    final previous = _zoomHudValue.value;
    _zoomHudValue.value = zoom;
    const feedbackMarks = <double>[1, 2, 3, 5, 10];
    for (final mark in feedbackMarks) {
      final crossed = (previous < mark && zoom >= mark) ||
          (previous > mark && zoom <= mark);
      if (crossed) {
        unawaited(HapticFeedback.selectionClick());
        break;
      }
    }
  }

  String _mergeLocationWithExistingExtraNote({
    required String location,
    required String currentNote,
  }) {
    final lines = currentNote.trim().split(RegExp(r'\r?\n'));
    final extraNote = lines.length > 1 ? lines.skip(1).join('\n').trim() : '';
    if (extraNote.isEmpty) return location;
    return "$location\n$extraNote";
  }

  bool _shouldRefreshLocationBackedData({
    required Position current,
    required Position? previous,
    required DateTime? lastFetchAt,
    required Duration minInterval,
    required double minDistanceMeters,
  }) {
    final now = DateTime.now();
    if (lastFetchAt == null || previous == null) return true;
    if (now.difference(lastFetchAt) >= minInterval) return true;

    final distance = Geolocator.distanceBetween(
      previous.latitude,
      previous.longitude,
      current.latitude,
      current.longitude,
    );
    return distance >= minDistanceMeters;
  }

  void _handleLocationFix(LocationFix fix) {
    final current = ref.read(overlayPreviewProvider);

    switch (fix.status) {
      case LocationFixStatus.serviceDisabled:
        ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
          latitude: 0,
          longitude: 0,
          altitude: 0,
          locationWarning: 'GPS turned off',
          clearWeather: true,
          clearHumidity: true,
          clearAir: true,
          clearPressure: true,
        );
        return;
      case LocationFixStatus.permissionDenied:
        ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
          latitude: 0,
          longitude: 0,
          altitude: 0,
          locationWarning: 'Give location permission',
          clearWeather: true,
          clearHumidity: true,
          clearAir: true,
          clearPressure: true,
        );
        return;
      case LocationFixStatus.fetching:
        // Do not erase a still-valid coordinate while the fused provider is
        // recovering. This avoids the visible 0/0 -> GPS jump on resume.
        if (current.latitude == 0 && current.longitude == 0) {
          ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
            locationWarning: 'Fetching location...',
          );
        }
        return;
      case LocationFixStatus.ready:
        final position = fix.position;
        if (position == null) {
          return;
        }

        // Publish coordinates before any network/reverse-geocoding work. The
        // overlay and the shutter therefore see the best available fix
        // immediately, while address/weather enrichment remains asynchronous.
        ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
          latitude: position.latitude,
          longitude: position.longitude,
          altitude: position.altitude,
          clearLocationWarning: true,
        );
        _scheduleLocationEnrichment(position);
    }
  }

  void _scheduleLocationEnrichment(Position position) {
    final overlaySettingsForLocation = ref.read(overlaySettingsProvider);
    final wantsWeatherData = overlaySettingsForLocation.showWeather ||
        overlaySettingsForLocation.showHumidity ||
        overlaySettingsForLocation.showAir ||
        overlaySettingsForLocation.showPressure;

    if (wantsWeatherData &&
        _shouldRefreshLocationBackedData(
          current: position,
          previous: _lastWeatherFetchPosition,
          lastFetchAt: _lastWeatherFetchAt,
          minInterval: _weatherFetchInterval,
          minDistanceMeters: _weatherFetchDistanceMeters,
        )) {
      _lastWeatherFetchPosition = position;
      _lastWeatherFetchAt = DateTime.now();
      final serial = ++_weatherFetchSerial;
      unawaited(_refreshWeather(position, serial));
    } else if (!wantsWeatherData) {
      final current = ref.read(overlayPreviewProvider);
      if (current.weather != null ||
          current.humidity != null ||
          current.air != null ||
          current.pressure != null) {
        ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
          clearWeather: true,
          clearHumidity: true,
          clearAir: true,
          clearPressure: true,
        );
      }
    }

    final settings = ref.read(cameraSettingsProvider);
    if (settings.autoFetchLocation &&
        _shouldRefreshLocationBackedData(
          current: position,
          previous: _lastAddressFetchPosition,
          lastFetchAt: _lastAddressFetchAt,
          minInterval: _addressFetchInterval,
          minDistanceMeters: _addressFetchDistanceMeters,
        )) {
      _lastAddressFetchPosition = position;
      _lastAddressFetchAt = DateTime.now();
      final serial = ++_addressFetchSerial;
      unawaited(
        _refreshAddress(
          position,
          overlaySettingsForLocation,
          serial,
        ),
      );
    }
  }

  Future<void> _refreshWeather(Position position, int serial) async {
    try {
      final weatherData = await WeatherService.fetchWeather(
        position.latitude,
        position.longitude,
      );
      if (!mounted || serial != _weatherFetchSerial) {
        return;
      }

      ref.read(overlayPreviewProvider.notifier).state =
          ref.read(overlayPreviewProvider).copyWith(
                weather: weatherData?.temp,
                clearWeather: weatherData?.temp == null,
                humidity: weatherData?.humidity,
                clearHumidity: weatherData?.humidity == null,
                air: weatherData?.airQuality,
                clearAir: weatherData?.airQuality == null,
                pressure: weatherData?.pressure,
                clearPressure: weatherData?.pressure == null,
              );
    } catch (error) {
      debugPrint('Weather enrichment skipped: $error');
    }
  }

  Future<void> _refreshAddress(
    Position position,
    OverlaySettings overlaySettingsForLocation,
    int serial,
  ) async {
    try {
      final name = await LocationService.getLocationName(
        position.latitude,
        position.longitude,
        language: overlaySettingsForLocation.language,
      );
      if (name == null || !mounted || serial != _addressFetchSerial) {
        return;
      }

      final current = ref.read(overlayPreviewProvider);
      ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
        note: _mergeLocationWithExistingExtraNote(
          location: name,
          currentNote: current.note,
        ),
      );
    } catch (error) {
      debugPrint('Address enrichment skipped: $error');
    }
  }

  void _startPhotoCapture() {
    _shutterFeedbackTimer?.cancel();
    setState(() {
      _isCapturing = true;
      _showShutterFeedback = false;
    });
  }

  void _showPhotoCapturedFeedback() {
    _shutterFeedbackTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _isCapturing = false;
      _showShutterFeedback = true;
      _shutterFeedbackTick++;
    });
    _shutterFeedbackTimer = Timer(const Duration(milliseconds: 240), () {
      if (!mounted) return;
      setState(() => _showShutterFeedback = false);
    });
  }

  void _finishPhotoCapture() {
    _shutterFeedbackTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _isCapturing = false;
      _showShutterFeedback = false;
    });
  }

  void _showCameraSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2600),
      ),
    );
  }

  void _scheduleProcessingBubbleDim() {
    _processingBubbleIdleTimer?.cancel();
    _processingBubbleIdleTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _processingBubbleDimmed = true);
    });
  }

  void _wakeProcessingBubble() {
    _processingBubbleIdleTimer?.cancel();
    if (_processingBubbleDimmed && mounted) {
      setState(() => _processingBubbleDimmed = false);
    }
    _scheduleProcessingBubbleDim();
  }

  Offset _defaultProcessingBubbleOffset(Size screenSize) {
    return defaultProcessingBubbleOffset(screenSize);
  }

  Size _processingBubbleSize(bool expanded) {
    return processingBubbleSize(expanded);
  }

  Offset _clampProcessingBubbleOffset(
    Offset offset,
    Size screenSize,
    bool expanded,
  ) {
    return clampProcessingBubbleOffset(offset, screenSize, expanded);
  }

  Offset _offsetForBubbleExpansionChange({
    required Offset currentOffset,
    required Size screenSize,
    required bool fromExpanded,
    required bool toExpanded,
  }) {
    final fromSize = _processingBubbleSize(fromExpanded);
    final toSize = _processingBubbleSize(toExpanded);
    final center =
        currentOffset + Offset(fromSize.width / 2, fromSize.height / 2);
    return _clampProcessingBubbleOffset(
      center - Offset(toSize.width / 2, toSize.height / 2),
      screenSize,
      toExpanded,
    );
  }

  @override
  void dispose() {
    _dateTimer?.cancel();
    _focusTimer?.cancel();
    _recordingTimer?.cancel();
    _zoomIndicatorTimer?.cancel();
    _zoomHudValue.dispose();
    _shutterFeedbackTimer?.cancel();
    _processingBubbleIdleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final privacyAccepted = ref.watch(privacyProvider);
    final cameraState = ref.watch(cameraViewModelProvider);
    final cameraVM = ref.read(cameraViewModelProvider.notifier);
    final activeProject = ref.watch(effectiveActiveProjectProvider);

    final lastImage = ref.watch(lastImageProvider);
    final focusPoint = ref.watch(focusPointProvider);

    final CameraController? controller = cameraState.controller;
    final controllerPreviewSize = controller?.value.previewSize;
    final previewTextureSize = controllerPreviewSize ?? const Size(1, 1);
    final canShowCameraPreview = cameraState.isReady &&
        controller != null &&
        controller.value.isInitialized &&
        !controller.value.isPreviewPaused &&
        controllerPreviewSize != null;
    final isSelfieFlashActive =
        cameraState.currentLens == CameraLensType.front &&
            cameraState.flashMode == FlashMode.always;
    final uiColor = isSelfieFlashActive ? Colors.black87 : Colors.white;
    final backgroundColor =
        isSelfieFlashActive ? const Color(0xFFFEF7FF) : Colors.black;
    final processingProgress = cameraState.processingProgress;
    final processingPercent = processingProgress == null
        ? null
        : (processingProgress * 100).clamp(0, 100).round();
    final processingStatusText = processingPercent == null
        ? null
        : "Processing video $processingPercent%";
    final hasProcessingBubble = cameraState.processingProgress != null ||
        cameraState.videoProcessingError != null;
    final screenSize = MediaQuery.of(context).size;
    final processingBubbleOffset = _clampProcessingBubbleOffset(
      _processingBubbleOffset ?? _defaultProcessingBubbleOffset(screenSize),
      screenSize,
      _processingBubbleExpanded,
    );
    final shouldShowZoomIndicator = _zoomGestureActive ||
        _zoomGestureSettling ||
        _showZoomIndicator ||
        (cameraState.zoom - 1).abs() >= 0.02;
    if (!_zoomGestureActive &&
        !_zoomGestureSettling &&
        (_zoomHudValue.value - cameraState.zoom).abs() >= 0.001) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_zoomGestureActive && !_zoomGestureSettling) {
          _zoomHudValue.value = cameraState.zoom;
        }
      });
    }

    if (hasProcessingBubble && _processingBubbleIdleTimer == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && hasProcessingBubble) {
          _scheduleProcessingBubbleDim();
        }
      });
    } else if (!hasProcessingBubble &&
        (_processingBubbleIdleTimer != null || _processingBubbleDimmed)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _processingBubbleIdleTimer?.cancel();
        _processingBubbleIdleTimer = null;
        if (_processingBubbleDimmed) {
          setState(() => _processingBubbleDimmed = false);
        }
      });
    }

    /// ===============================
    /// LISTENERS
    /// ===============================

    if (privacyAccepted == true) {
      ref.listen(locationStreamProvider, (_, next) {
        next.whenData(_handleLocationFix);
      });
    }
    ref.listen(compassHeadingProvider, (_, next) {
      next.whenData((heading) {
        final current = ref.read(overlayPreviewProvider);
        ref.read(overlayPreviewProvider.notifier).state = current.copyWith(
          heading: heading,
          direction: DirectionUtils.toCardinal(heading),
        );
      });
    });

    ref.listen<DeviceOrientation>(
      deviceOrientationProvider,
      (_, next) {
        cameraVM.updateOrientation(next);
      },
    );

    ref.listen<CameraState>(cameraViewModelProvider, (previous, next) {
      if (next.isRecording && previous?.isRecording != true) {
        _startRecordingTimer();
      } else if (!next.isRecording && previous?.isRecording == true) {
        _stopRecordingTimer();
      }

      final processingError = next.videoProcessingError;
      if (processingError != null &&
          processingError != previous?.videoProcessingError) {
        if (mounted) {
          setState(() {
            final currentOffset = _clampProcessingBubbleOffset(
              _processingBubbleOffset ??
                  _defaultProcessingBubbleOffset(screenSize),
              screenSize,
              _processingBubbleExpanded,
            );
            _processingBubbleOffset = _offsetForBubbleExpansionChange(
              currentOffset: currentOffset,
              screenSize: screenSize,
              fromExpanded: _processingBubbleExpanded,
              toExpanded: true,
            );
            _processingBubbleExpanded = true;
            _processingBubbleDimmed = false;
          });
          _scheduleProcessingBubbleDim();
        }
        _showCameraSnack("Processing failed: $processingError");
        return;
      }

      final wasProcessing = previous?.processingProgress != null;
      final finishedProcessing =
          wasProcessing && next.processingProgress == null;
      if (finishedProcessing && next.videoProcessingError == null) {
        _showCameraSnack(
          next.processingMessage ?? "Video saved successfully.",
        );
      }
    });

    return SafeArea(
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final previewSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );

                      final double targetAspectRatio =
                          cameraState.aspectRatio.portraitValue;

                      return Stack(
                        children: [
                          /// CAMERA PREVIEW
                          GestureDetector(
                            onTapDown: (details) {
                              if (!cameraState.isReady ||
                                  controller == null ||
                                  !controller.value.isInitialized) {
                                return;
                              }

                              final tapPosition = details.localPosition;
                              _focusTimer?.cancel();

                              ref.read(focusPointProvider.notifier).state =
                                  tapPosition;
                              cameraVM.setFocusPoint(tapPosition, previewSize);

                              setState(() => _showExposure = true);

                              _focusTimer =
                                  Timer(const Duration(seconds: 5), () {
                                if (!mounted) return;
                                if (ref.read(focusPointProvider) ==
                                    tapPosition) {
                                  cameraVM.resetFocus();
                                  ref.read(focusPointProvider.notifier).state =
                                      null;
                                  setState(() => _showExposure = false);
                                }
                              });
                            },
                            onScaleStart: (details) {
                              _zoomGestureTarget = _zoomHudValue.value
                                  .clamp(
                                      cameraState.minZoom, cameraState.maxZoom)
                                  .toDouble();
                              _lastZoomGestureScale = 1.0;
                              _zoomPointerCount = details.pointerCount;
                              _zoomScalePrimed = details.pointerCount >= 2;
                              _zoomGestureActive = details.pointerCount >= 2;
                              if (_zoomGestureActive) {
                                _zoomIndicatorTimer?.cancel();
                                _zoomGestureSettling = false;
                                _zoomGestureEpoch++;
                                cameraVM.beginZoomGesture();
                                setState(() {});
                              }
                            },
                            onScaleUpdate: (details) {
                              if (controller == null ||
                                  !controller.value.isInitialized) {
                                return;
                              }
                              if (details.pointerCount >= 2) {
                                if (!_zoomGestureActive) {
                                  // A second finger can join after Flutter has
                                  // already started a one-finger scale gesture.
                                  // Rebase at that exact frame so the first
                                  // two-finger update cannot jump the zoom.
                                  _zoomGestureActive = true;
                                  _zoomGestureSettling = false;
                                  _zoomGestureEpoch++;
                                  _zoomGestureTarget = _zoomHudValue.value
                                      .clamp(
                                        cameraState.minZoom,
                                        cameraState.maxZoom,
                                      )
                                      .toDouble();
                                  _lastZoomGestureScale = details.scale;
                                  _zoomPointerCount = details.pointerCount;
                                  _zoomScalePrimed = true;
                                  cameraVM.beginZoomGesture();
                                  setState(() {});
                                  return;
                                }

                                if (details.pointerCount != _zoomPointerCount) {
                                  // Rebase when a third finger joins/leaves.
                                  // Flutter's cumulative scale origin changes
                                  // with the pointer set; applying that jump as
                                  // zoom is the classic rubber-band glitch.
                                  _zoomPointerCount = details.pointerCount;
                                  _lastZoomGestureScale = details.scale;
                                  _zoomScalePrimed = true;
                                  return;
                                }

                                if (!_zoomScalePrimed) {
                                  _lastZoomGestureScale = details.scale;
                                  _zoomScalePrimed = true;
                                  return;
                                }

                                final targetZoom = zoomForScaleDelta(
                                  currentZoom: _zoomGestureTarget,
                                  previousScale: _lastZoomGestureScale,
                                  currentScale: details.scale,
                                  minZoom: cameraState.minZoom,
                                  maxZoom: cameraState.maxZoom,
                                );
                                _lastZoomGestureScale = details.scale;
                                _zoomGestureTarget = targetZoom;
                                _updateZoomHud(targetZoom);
                                cameraVM.updateZoomGesture(targetZoom);
                              } else if (!_zoomGestureActive) {
                                final delta =
                                    -details.focalPointDelta.dy * 0.02;
                                if (delta != 0) {
                                  cameraVM.changeExposure(delta);
                                  if (!_showExposure) {
                                    setState(() => _showExposure = true);
                                  }
                                }
                              }
                            },
                            onScaleEnd: (_) {
                              if (_zoomGestureActive) {
                                _showZoomTemporarily();
                                _zoomGestureActive = false;
                                _zoomScalePrimed = false;
                                _zoomPointerCount = 0;
                                _lastZoomGestureScale = 1.0;
                                _zoomGestureSettling = true;
                                final gestureEpoch = _zoomGestureEpoch;
                                final finalZoom = _zoomGestureTarget;
                                setState(() {});
                                unawaited(
                                  cameraVM
                                      .endZoomGesture(finalZoom)
                                      .whenComplete(
                                    () {
                                      if (!mounted ||
                                          gestureEpoch != _zoomGestureEpoch ||
                                          _zoomGestureActive) {
                                        return;
                                      }
                                      _zoomGestureSettling = false;
                                      _zoomHudValue.value = ref
                                          .read(cameraViewModelProvider)
                                          .zoom;
                                      setState(() {});
                                    },
                                  ),
                                );
                              }
                            },
                            child: Stack(
                              children: [
                                if (canShowCameraPreview)
                                  SizedBox.expand(
                                      child: Center(
                                    child: AnimatedPadding(
                                      duration:
                                          const Duration(milliseconds: 300),
                                      curve: Curves.easeInOut,
                                      padding: isSelfieFlashActive
                                          ? const EdgeInsets.all(24.0)
                                          : EdgeInsets.zero,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                            isSelfieFlashActive ? 24 : 0),
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 300),
                                          curve: Curves.easeInOut,
                                          width: double.infinity,
                                          child: AspectRatio(
                                            aspectRatio: targetAspectRatio,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                FittedBox(
                                                  fit: BoxFit.cover,
                                                  child: SizedBox(
                                                    width: previewTextureSize
                                                        .height,
                                                    height: previewTextureSize
                                                        .width,
                                                    child: CameraPreview(
                                                      controller,
                                                      key: ValueKey(
                                                        "${controller.hashCode}_${cameraState.cameraMode}_${previewTextureSize.width}x${previewTextureSize.height}",
                                                      ),
                                                    ),
                                                  ),
                                                ),

                                                const AngleReference(),

                                                /// OVERLAY (CONSTRAINED TO PREVIEW)
                                                ///
                                                /// Phase 7.1 keeps Flutter as the
                                                /// preview source of truth. The
                                                /// native CameraX effect targets
                                                /// VideoCapture only, so this is
                                                /// never duplicated in preview.
                                                IgnorePointer(
                                                  child: Consumer(
                                                    builder:
                                                        (context, ref, child) {
                                                      final snapshot =
                                                          ref.watch(
                                                        overlayRenderSnapshotProvider,
                                                      );
                                                      return CustomPaint(
                                                        painter:
                                                            LiveOverlayPainter
                                                                .snapshot(
                                                          snapshot,
                                                          art: StudioArt.preview(
                                                              ref,
                                                              snapshot
                                                                  .settings),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ))
                                else
                                  const SizedBox.expand(
                                    child: ColoredBox(color: Colors.black),
                                  ),
                                AnimatedOpacity(
                                  opacity: (cameraState.isReady &&
                                          controller != null &&
                                          cameraState.error == null)
                                      ? 0
                                      : 1,
                                  duration: const Duration(milliseconds: 250),
                                  child: Container(
                                    color: Colors.black,
                                    child: Center(
                                      child: cameraState.error == null
                                          ? const _CameraPreparingOverlay()
                                          : Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  "Camera Error: ${cameraState.error}",
                                                  style: const TextStyle(
                                                      color: Colors.white70),
                                                  textAlign: TextAlign.center,
                                                ),
                                                TextButton(
                                                  onPressed: () => ref
                                                      .read(
                                                          cameraViewModelProvider
                                                              .notifier)
                                                      .initialize(),
                                                  child: const Text("Retry"),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 18,
                            child: IgnorePointer(
                              ignoring: !shouldShowZoomIndicator,
                              child: AnimatedSlide(
                                offset: shouldShowZoomIndicator
                                    ? Offset.zero
                                    : const Offset(0, 0.35),
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                                child: AnimatedOpacity(
                                  opacity: shouldShowZoomIndicator ? 1 : 0,
                                  duration: const Duration(milliseconds: 160),
                                  child: Center(
                                    child: ValueListenableBuilder<double>(
                                      valueListenable: _zoomHudValue,
                                      builder: (context, displayZoom, _) {
                                        return CameraZoomHud(
                                          zoom: displayZoom,
                                          minZoom: cameraState.minZoom,
                                          maxZoom: cameraState.maxZoom,
                                          isGestureActive: _zoomGestureActive,
                                          onReset: () {
                                            _showZoomTemporarily();
                                            _zoomGestureTarget = 1;
                                            unawaited(
                                                cameraVM.animateZoomTo(1));
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          /// REMOVED OLD OVERLAY POSITIONED.FILL

                          /// FOCUS + EXPOSURE UI
                          if (focusPoint != null)
                            Positioned.fill(
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: (focusPoint.dx - 35)
                                        .clamp(8.0, constraints.maxWidth - 120),
                                    top: (focusPoint.dy - 35).clamp(
                                        8.0, constraints.maxHeight - 200),
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(begin: 0.0, end: 1.0),
                                      duration:
                                          const Duration(milliseconds: 200),
                                      builder: (context, value, child) {
                                        return Transform.scale(
                                          scale: 0.8 + (0.2 * value),
                                          child: Opacity(
                                            opacity: value,
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 70,
                                                height: 70,
                                                decoration: BoxDecoration(
                                                  border: Border.all(
                                                    color: Colors.yellow
                                                        .withValues(alpha: 0.8),
                                                    width: 1.0,
                                                  ),
                                                ),
                                                child: Center(
                                                  child: Container(
                                                    width: 4,
                                                    height: 4,
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: Colors.yellow,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              if (_showExposure) ...[
                                                const SizedBox(width: 12),
                                                Column(
                                                  children: [
                                                    const Icon(Icons.wb_sunny,
                                                        color: Colors.yellow,
                                                        size: 18),
                                                    const SizedBox(height: 8),
                                                    Container(
                                                      width: 2,
                                                      height: 100,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white24,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(1),
                                                      ),
                                                      child:
                                                          FractionallySizedBox(
                                                        alignment: Alignment
                                                            .bottomCenter,
                                                        heightFactor: ((cameraState
                                                                        .exposure -
                                                                    cameraState
                                                                        .minExposure) /
                                                                (cameraState
                                                                        .maxExposure -
                                                                    cameraState
                                                                        .minExposure))
                                                            .clamp(0.0, 1.0),
                                                        child: Container(
                                                          decoration:
                                                              BoxDecoration(
                                                            color:
                                                                Colors.yellow,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        1),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          GestureDetector(
                                            onTap: () {
                                              _focusTimer?.cancel();
                                              cameraVM.resetFocus();
                                              ref
                                                  .read(focusPointProvider
                                                      .notifier)
                                                  .state = null;
                                              setState(
                                                  () => _showExposure = false);
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6),
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                    color: Colors.yellow
                                                        .withValues(alpha: 0.5),
                                                    width: 0.5),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                      Icons.filter_center_focus,
                                                      color: Colors.yellow,
                                                      size: 12),
                                                  SizedBox(width: 4),
                                                  Text("AUTO",
                                                      style: TextStyle(
                                                          color: Colors.yellow,
                                                          fontSize: 9,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          letterSpacing: 0.5)),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          /// TOP CONTROLS
                          Positioned(
                            top: 16,
                            left: 16,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.info_outline,
                                    color: isSelfieFlashActive
                                        ? Colors.black54
                                        : Colors.amberAccent,
                                  ),
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (_) =>
                                          const DeveloperInfoDialog(),
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () => showProjectPickerSheet(context),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(maxWidth: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.46),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.amberAccent
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.folder_special_rounded,
                                          color: Colors.amberAccent,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            activeProject?.name ?? 'All',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 180),
                                  child: ProMembershipEntry(
                                    compact: true,
                                    enabled: !cameraState.isRecording &&
                                        !_isCapturing,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 16,
                            right: 0,
                            left: 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (cameraState.isRecording)
                                  _RecordingTimerBadge(
                                    elapsed: _recordingElapsed,
                                  )
                                else ...[
                                  IconButton(
                                    icon: Icon(
                                      cameraState.aspectRatio ==
                                              CameraAspectRatio.ratio4_3
                                          ? Icons.crop_3_2
                                          : Icons.crop_16_9,
                                      color: uiColor,
                                    ),
                                    onPressed: () {
                                      final nextRatio =
                                          cameraState.aspectRatio ==
                                                  CameraAspectRatio.ratio4_3
                                              ? CameraAspectRatio.ratio16_9
                                              : CameraAspectRatio.ratio4_3;
                                      cameraVM.setAspectRatio(nextRatio);
                                    },
                                  ),
                                  Text(
                                    cameraState.aspectRatio.label,
                                    style: TextStyle(
                                      color: uiColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          Positioned(
                            top: 16,
                            right: 16,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.flip_camera_ios_outlined,
                                    color: uiColor,
                                  ),
                                  onPressed: cameraVM.switchCamera,
                                ),
                                if (!cameraState.isRecording) ...[
                                  const SizedBox(height: 16),
                                  IconButton(
                                    icon: Icon(
                                      Icons.edit,
                                      color: uiColor,
                                    ),
                                    onPressed: () {
                                      showModalBottomSheet(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => const NoteInputSheet(),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                /// BOTTOM CONTROLS
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  color: backgroundColor,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Mode selector and Studio share one compact row.
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              decoration: BoxDecoration(
                                color: isSelfieFlashActive
                                    ? Colors.black.withValues(alpha: 0.05)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildModeButton(
                                    label: "PHOTO",
                                    active: cameraState.cameraMode ==
                                        CameraMode.photo,
                                    onTap: () => cameraVM
                                        .setCameraMode(CameraMode.photo),
                                    uiColor: uiColor,
                                  ),
                                  const SizedBox(width: 32),
                                  _buildModeButton(
                                    label: "VIDEO",
                                    active: cameraState.cameraMode ==
                                        CameraMode.video,
                                    onTap: () => cameraVM
                                        .setCameraMode(CameraMode.video),
                                    uiColor: uiColor,
                                  ),
                                ],
                              ),
                            ),
                            if (!cameraState.isRecording && !_isCapturing) ...[
                              const SizedBox(width: 10),
                              const StudioButton(),
                            ],
                          ])),
                      const SizedBox(height: 12),
                      Container(
                        height: 100,
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SizedBox(
                              width: 60,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      child: Icon(
                                        cameraState.flashMode ==
                                                FlashMode.always
                                            ? Icons.flash_on
                                            : Icons.flash_off,
                                        key: ValueKey(cameraState.flashMode),
                                        color: cameraState.flashMode ==
                                                FlashMode.off
                                            ? uiColor.withValues(alpha: 0.4)
                                            : Colors.amberAccent,
                                      ),
                                    ),
                                    onPressed: cameraVM.cycleFlashMode,
                                  ),
                                  Text(
                                    cameraState.flashMode == FlashMode.always
                                        ? "FLASH ON"
                                        : "FLASH OFF",
                                    style: TextStyle(
                                      color: uiColor.withValues(alpha: 0.6),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CaptureButton(
                                  isRecording: cameraState.isRecording &&
                                      cameraState.cameraMode ==
                                          CameraMode.video,
                                  mode: cameraState.cameraMode,
                                  onCapture: () async {
                                    if (!cameraState.isReady) {
                                      _showCameraSnack(
                                        "Camera is getting ready. Please wait.",
                                      );
                                      return;
                                    }

                                    if (_isCapturing) {
                                      _showCameraSnack(
                                        "Capture is still finishing. Please wait.",
                                      );
                                      return;
                                    }

                                    // Stopping a video must always work immediately.
                                    if (!(cameraState.cameraMode ==
                                                CameraMode.video &&
                                            cameraState.isRecording) &&
                                        (!await confirmSiteCapture(
                                                context, ref) ||
                                            !context.mounted)) {
                                      return;
                                    }
                                    if (cameraState.cameraMode ==
                                        CameraMode.video) {
                                      if (cameraState.processingProgress !=
                                          null) {
                                        final percent =
                                            processingPercent == null
                                                ? ""
                                                : " ($processingPercent%)";
                                        _showCameraSnack(
                                          "Video is still processing$percent. Recording will be available after it finishes.",
                                        );
                                        return;
                                      }

                                      if (cameraState.isRecording) {
                                        await cameraVM
                                            .stopVideoRecording(context);
                                      } else {
                                        if (!await confirmStudioCapture(
                                                context, ref) ||
                                            !context.mounted) {
                                          return;
                                        }
                                        final started = await cameraVM
                                            .startVideoRecording();
                                        if (!started && mounted) {
                                          _showCameraSnack(
                                            "Recording could not start. Please wait a moment and try again.",
                                          );
                                        }
                                      }
                                      return;
                                    }

                                    if (!await confirmStudioCapture(
                                            context, ref) ||
                                        !context.mounted) {
                                      return;
                                    }
                                    if (cameraState.isRecording) {
                                      if (cameraVM
                                          .photoBlockedByRewardedVideo) {
                                        _showCameraSnack(
                                          'Finish this premium video before taking a separate photo.',
                                        );
                                        return;
                                      }
                                      _startPhotoCapture();
                                      unawaited(SystemSound.play(
                                          SystemSoundType.click));
                                      unawaited(HapticFeedback.mediumImpact());

                                      try {
                                        final saved = await cameraVM
                                            .capturePhotoDuringRecording();
                                        if (saved) {
                                          _showPhotoCapturedFeedback();
                                          _showCameraSnack(
                                            "Photo saved. Applying watermark...",
                                          );
                                        } else {
                                          _finishPhotoCapture();
                                          _showCameraSnack(
                                            "Photo could not be captured while recording. Please try again.",
                                          );
                                        }
                                      } catch (e) {
                                        debugPrint(
                                            "Recording photo capture error: $e");
                                        _finishPhotoCapture();
                                      }
                                      return;
                                    }

                                    _startPhotoCapture();
                                    unawaited(SystemSound.play(
                                        SystemSoundType.click));
                                    unawaited(HapticFeedback.mediumImpact());

                                    try {
                                      final path = await cameraVM.capture();

                                      if (path != null && context.mounted) {
                                        _showPhotoCapturedFeedback();
                                        unawaited(
                                          Future<void>(() async {
                                            // Let the shutter feedback paint,
                                            // then show the captured image on
                                            // the next frame without a fixed
                                            // artificial delay.
                                            await WidgetsBinding
                                                .instance.endOfFrame;
                                            if (!context.mounted) return;
                                            await cameraVM.handlePostCapture(
                                                path, context);
                                          }),
                                        );
                                      } else {
                                        _finishPhotoCapture();
                                        _showCameraSnack(
                                          "Photo could not be captured. Please try again.",
                                        );
                                      }
                                    } catch (e) {
                                      debugPrint("Capture error: $e");
                                      _finishPhotoCapture();
                                    }
                                  },
                                ),
                              ],
                            ),
                            SizedBox(
                              width: 60,
                              child: Center(
                                child: GestureDetector(
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const GalleryFolderScreen(),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: uiColor.withValues(alpha: 0.2),
                                          width: 1),
                                    ),
                                    child: CircleAvatar(
                                      radius: 20,
                                      backgroundColor: isSelfieFlashActive
                                          ? Colors.black12
                                          : Colors.grey.shade900,
                                      backgroundImage: lastImage != null
                                          ? FileImage(lastImage)
                                          : null,
                                      child: lastImage == null
                                          ? Icon(Icons.image,
                                              color: uiColor.withValues(
                                                  alpha: 0.5),
                                              size: 20)
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_showShutterFeedback)
              Positioned.fill(
                child: IgnorePointer(
                  child: _ShutterFeedbackOverlay(
                    key: ValueKey(_shutterFeedbackTick),
                    brightMode:
                        cameraState.currentLens == CameraLensType.front &&
                            cameraState.flashMode == FlashMode.always,
                  ),
                ),
              ),
            if (_isCapturing && !_showShutterFeedback)
              const Positioned.fill(
                child: IgnorePointer(
                  child: _CaptureProgressOverlay(),
                ),
              ),
            if (hasProcessingBubble && _processingBubbleExpanded)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    setState(() {
                      _processingBubbleOffset = _offsetForBubbleExpansionChange(
                        currentOffset: processingBubbleOffset,
                        screenSize: screenSize,
                        fromExpanded: true,
                        toExpanded: false,
                      );
                      _processingBubbleExpanded = false;
                    });
                    _wakeProcessingBubble();
                  },
                ),
              ),
            if (hasProcessingBubble)
              Positioned(
                left: processingBubbleOffset.dx,
                top: processingBubbleOffset.dy,
                child: GestureDetector(
                  onPanStart: (_) => _wakeProcessingBubble(),
                  onPanUpdate: (details) {
                    setState(() {
                      _processingBubbleDimmed = false;
                      _processingBubbleOffset = _clampProcessingBubbleOffset(
                        (_processingBubbleOffset ?? processingBubbleOffset) +
                            details.delta,
                        screenSize,
                        _processingBubbleExpanded,
                      );
                    });
                    _scheduleProcessingBubbleDim();
                  },
                  child: _VideoProcessingBubble(
                    expanded: _processingBubbleExpanded,
                    dimmed: _processingBubbleDimmed,
                    progress: cameraState.processingProgress,
                    message: cameraState.videoProcessingError ??
                        cameraState.processingMessage ??
                        processingStatusText ??
                        "Processing video",
                    error: cameraState.videoProcessingError,
                    onTap: () {
                      _wakeProcessingBubble();
                      final nextExpanded = !_processingBubbleExpanded;
                      setState(() {
                        final currentOffset = _clampProcessingBubbleOffset(
                          _processingBubbleOffset ??
                              _defaultProcessingBubbleOffset(screenSize),
                          screenSize,
                          _processingBubbleExpanded,
                        );
                        _processingBubbleExpanded = nextExpanded;
                        _processingBubbleOffset =
                            _offsetForBubbleExpansionChange(
                          currentOffset: currentOffset,
                          screenSize: screenSize,
                          fromExpanded: !nextExpanded,
                          toExpanded: nextExpanded,
                        );
                      });
                    },
                    onCancel: () async {
                      setState(() {
                        _processingBubbleOffset =
                            _offsetForBubbleExpansionChange(
                          currentOffset: processingBubbleOffset,
                          screenSize: screenSize,
                          fromExpanded: _processingBubbleExpanded,
                          toExpanded: false,
                        );
                        _processingBubbleExpanded = false;
                      });
                      _wakeProcessingBubble();
                      await cameraVM.cancelVideoProcessing();
                      _showCameraSnack("Processing cancelled.");
                    },
                    onDismiss: () {
                      setState(() {
                        _processingBubbleOffset =
                            _offsetForBubbleExpansionChange(
                          currentOffset: processingBubbleOffset,
                          screenSize: screenSize,
                          fromExpanded: _processingBubbleExpanded,
                          toExpanded: false,
                        );
                        _processingBubbleExpanded = false;
                      });
                      _wakeProcessingBubble();
                      cameraVM.clearVideoProcessingStatus();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
    required Color uiColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color:
                  active ? Colors.amberAccent : uiColor.withValues(alpha: 0.5),
              fontWeight: FontWeight.bold,
              fontSize: 12,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          if (active)
            Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Colors.amberAccent,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _VideoProcessingBubble extends StatelessWidget {
  final bool expanded;
  final bool dimmed;
  final double? progress;
  final String message;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback onCancel;
  final VoidCallback onDismiss;

  const _VideoProcessingBubble({
    required this.expanded,
    required this.dimmed,
    required this.progress,
    required this.message,
    required this.error,
    required this.onTap,
    required this.onCancel,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    final percent =
        progress == null ? null : (progress! * 100).clamp(0, 100).round();
    final Color accent = hasError ? Colors.redAccent : Colors.amberAccent;
    final Color foreground = hasError ? Colors.white : Colors.black87;
    final opacity = dimmed ? (expanded ? 0.86 : 0.54) : 1.0;

    return AnimatedOpacity(
      opacity: opacity,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: expanded
              ? Container(
                  key: const ValueKey('processing-expanded'),
                  width: 272,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.85),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              hasError ? Icons.error_outline : Icons.movie,
                              color: foreground,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              hasError
                                  ? "Processing failed"
                                  : "Video processing",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minHeight: 32,
                              minWidth: 32,
                            ),
                            onPressed: onTap,
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white70,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (!hasError && progress != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: progress!.clamp(0, 1),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.16),
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        hasError ? error! : message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (!hasError && progress != null)
                            TextButton.icon(
                              onPressed: onCancel,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: const Text("Cancel"),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                visualDensity: VisualDensity.compact,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: onDismiss,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text("Dismiss"),
                            ),
                        ],
                      ),
                    ],
                  ),
                )
              : InkWell(
                  key: const ValueKey('processing-collapsed'),
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.42),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!hasError && progress != null)
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: CircularProgressIndicator(
                              value: progress!.clamp(0, 1),
                              strokeWidth: 3,
                              backgroundColor:
                                  Colors.black.withValues(alpha: 0.14),
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(foreground),
                            ),
                          ),
                        hasError
                            ? Icon(
                                Icons.error_outline,
                                color: foreground,
                                size: 30,
                              )
                            : Text(
                                percent == null ? "..." : "$percent%",
                                style: TextStyle(
                                  color: foreground,
                                  fontWeight: FontWeight.w800,
                                  fontSize: percent != null && percent >= 100
                                      ? 13
                                      : 14,
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _ShutterFeedbackOverlay extends StatelessWidget {
  final bool brightMode;

  const _ShutterFeedbackOverlay({
    super.key,
    required this.brightMode,
  });

  @override
  Widget build(BuildContext context) {
    final ringColor = brightMode ? Colors.black87 : Colors.white;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        final flashOpacity =
            (brightMode ? 0.82 : 0.55) * (1 - value).clamp(0.0, 1.0);
        final ringOpacity = (1 - value).clamp(0.0, 1.0);
        final ringScale = 0.72 + (value * 1.75);

        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: Colors.white.withValues(alpha: flashOpacity),
            ),
            Center(
              child: Transform.scale(
                scale: ringScale,
                child: Opacity(
                  opacity: ringOpacity,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ringColor.withValues(
                          alpha: brightMode ? 0.7 : 0.9,
                        ),
                        width: 2.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RecordingTimerBadge extends StatefulWidget {
  final Duration elapsed;

  const _RecordingTimerBadge({required this.elapsed});

  @override
  State<_RecordingTimerBadge> createState() => _RecordingTimerBadgeState();
}

class _RecordingTimerBadgeState extends State<_RecordingTimerBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      lowerBound: 0.55,
      upperBound: 1,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final durationText = formatRecordingDuration(widget.elapsed);
    return Semantics(
      liveRegion: true,
      label: 'Recording $durationText',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFD71920),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _pulseController,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: child,
              ),
              child: Text(
                durationText,
                key: ValueKey(durationText),
                style: const TextStyle(
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraPreparingOverlay extends StatefulWidget {
  const _CameraPreparingOverlay();

  @override
  State<_CameraPreparingOverlay> createState() =>
      _CameraPreparingOverlayState();
}

class _CameraPreparingOverlayState extends State<_CameraPreparingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, opacity, child) {
        return Opacity(opacity: opacity, child: child);
      },
      child: Container(
        width: 184,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    value: 0.22 + (_controller.value * 0.58),
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              "Preparing camera",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Getting preview ready",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptureProgressOverlay extends StatefulWidget {
  const _CaptureProgressOverlay();

  @override
  State<_CaptureProgressOverlay> createState() =>
      _CaptureProgressOverlayState();
}

class _CaptureProgressOverlayState extends State<_CaptureProgressOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, opacity, child) {
        return Opacity(opacity: opacity, child: child);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final pulse = Curves.easeInOut.transform(
                (_controller.value <= 0.5
                        ? _controller.value * 2
                        : (1 - _controller.value) * 2)
                    .clamp(0.0, 1.0),
              );
              return CustomPaint(
                painter: _CaptureHoldPainter(pulse),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CaptureHoldPainter extends CustomPainter {
  final double pulse;

  _CaptureHoldPainter(this.pulse);

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.07 + (pulse * 0.08));
    canvas.drawRect(Offset.zero & size, dimPaint);

    final frameWidth = size.width * (0.5 + pulse * 0.02);
    final frameHeight = size.height * (0.36 + pulse * 0.01);
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: frameWidth.clamp(180.0, size.width - 48),
      height: frameHeight.clamp(140.0, size.height - 180),
    );
    final corner = (rect.shortestSide * 0.14).clamp(18.0, 34.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.42 + pulse * 0.28);

    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(corner, 0), paint);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, corner), paint);
    canvas.drawLine(rect.topRight, rect.topRight - Offset(corner, 0), paint);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, corner), paint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft + Offset(corner, 0), paint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft - Offset(0, corner), paint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight - Offset(corner, 0), paint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight - Offset(0, corner), paint);
  }

  @override
  bool shouldRepaint(covariant _CaptureHoldPainter oldDelegate) {
    return oldDelegate.pulse != pulse;
  }
}
