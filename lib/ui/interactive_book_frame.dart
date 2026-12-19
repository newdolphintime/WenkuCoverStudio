import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Resting horizontal yaw angle (radians) of the 3D hardcover book.
const double kBookRestYaw = -0.08;

/// Resting vertical pitch angle (radians) of the 3D hardcover book.
const double kBookRestPitch = 0.0;

/// Maximum additional horizontal tilt delta (radians, ~12.6°) around rest.
const double kBookMaxDeltaYaw = 0.22;

/// Maximum additional vertical tilt delta (radians, ~8.0°) around rest.
const double kBookMaxDeltaPitch = 0.14;

/// Subtle architectural perspective factor for the 3D projection matrix.
const double kBookPerspective = 0.00125;

/// Transparent margin around the 2D book bitmap so hardware bilinear/mipmap
/// filtering inside the 3D perspective transform antialiases every outer edge
/// cleanly without stencil jaggies or edge clamping artifacts.
const double _kAaGutter = 10.0;

/// Immutable pose snapshot produced by the micro-3D hardcover spring solver.
@immutable
class BookTiltPose {
  const BookTiltPose({
    required this.yaw,
    required this.pitch,
    required this.lift,
    required this.mode3d,
  });

  final double yaw;
  final double pitch;
  final double lift;
  final double mode3d;

  /// Horizontal tilt delta normalized to `[-1, 1]` relative to resting yaw.
  double get normalizedYaw =>
      ((yaw - kBookRestYaw * mode3d) / kBookMaxDeltaYaw).clamp(-1.0, 1.0);

  /// Vertical tilt delta normalized to `[-1, 1]` relative to [kBookRestPitch].
  double get normalizedPitch =>
      ((pitch - kBookRestPitch) / kBookMaxDeltaPitch).clamp(-1.0, 1.0);
}

/// Smooth hyperbolic-tangent rubber-band mapping from `(-inf, +inf)` to `(-1, 1)`.
double softClampTilt(double value) {
  final x = value.clamp(-6.0, 6.0);
  final e2x = math.exp(2.0 * x);
  return (e2x - 1.0) / (e2x + 1.0);
}

/// Lightweight 1D damped-spring channel used by the micro-3D book motion solver.
class _SpringChannel {
  _SpringChannel(double initial)
    : value = initial,
      target = initial,
      velocity = 0.0;

  double value;
  double target;
  double velocity;

  bool step(double dt, {required double stiffness, required double damping}) {
    final displacement = value - target;
    final acceleration = -stiffness * displacement - damping * velocity;
    velocity += acceleration * dt;
    value += velocity * dt;

    if ((value - target).abs() < 1e-4 && velocity.abs() < 1e-4) {
      value = target;
      velocity = 0.0;
      return true;
    }
    return false;
  }
}

/// Interactive gallery stage that renders the cover canvas either as a tactile
/// micro-3D hardcover book (responding smoothly to touch drag & mouse hover with
/// spring physics, dynamic specular lighting, cast shadows, and seamless book
/// thickness) or as a crisp flat artboard.
class InteractiveBookStage extends StatefulWidget {
  const InteractiveBookStage({
    super.key,
    required this.bookWidth,
    required this.bookHeight,
    required this.mockup3d,
    required this.isDark,
    required this.coverColor,
    required this.hasPhoto,
    this.onPhotoScaleStart,
    this.onPhotoScaleUpdate,
    required this.child,
  });

  final double bookWidth;
  final double bookHeight;
  final bool mockup3d;
  final bool isDark;
  final Color coverColor;
  final bool hasPhoto;
  final GestureScaleStartCallback? onPhotoScaleStart;
  final GestureScaleUpdateCallback? onPhotoScaleUpdate;
  final Widget child;

  @override
  State<InteractiveBookStage> createState() => _InteractiveBookStageState();
}

class _InteractiveBookStageState extends State<InteractiveBookStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final ValueNotifier<BookTiltPose> _poseNotifier;

  late final _SpringChannel _yaw;
  late final _SpringChannel _pitch;
  late final _SpringChannel _lift;
  late final _SpringChannel _mode3d;

  Duration? _lastTick;
  bool _isInteracting = false;
  bool _isHovering = false;

  final Map<int, Offset> _pointers = <int, Offset>{};
  int? _primaryPointer;
  Offset _downPos = Offset.zero;
  Offset _lastMovePos = Offset.zero;
  Duration? _lastMoveTime;
  double _dragVelYaw = 0.0;
  double _dragVelPitch = 0.0;
  bool _startedOnBook = false;
  double _pressBiasX = 0.0;
  double _pressBiasY = 0.0;

  Size _stageSize = Size.zero;

  @override
  void initState() {
    super.initState();
    final initialYaw = widget.mockup3d ? kBookRestYaw : 0.0;
    final initialMode = widget.mockup3d ? 1.0 : 0.0;
    _yaw = _SpringChannel(initialYaw);
    _pitch = _SpringChannel(kBookRestPitch);
    _lift = _SpringChannel(0.0);
    _mode3d = _SpringChannel(initialMode);
    _poseNotifier = ValueNotifier<BookTiltPose>(_snapshot());
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant InteractiveBookStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mockup3d != widget.mockup3d) {
      _mode3d.target = widget.mockup3d ? 1.0 : 0.0;
      if (!widget.mockup3d) {
        _pointers.clear();
        _primaryPointer = null;
        _isInteracting = false;
        _isHovering = false;
        _yaw.target = 0.0;
        _pitch.target = 0.0;
        _lift.target = 0.0;
      } else if (!_isInteracting && !_isHovering) {
        _yaw.target = kBookRestYaw;
        _pitch.target = kBookRestPitch;
        _lift.target = 0.0;
      }
      _ensureTicking();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _poseNotifier.dispose();
    super.dispose();
  }

  BookTiltPose _snapshot() => BookTiltPose(
    yaw: _yaw.value,
    pitch: _pitch.value,
    lift: _lift.value,
    mode3d: _mode3d.value,
  );

  Rect _currentBookRect() {
    final stageW = math.max(widget.bookWidth, _stageSize.width);
    final stageH = math.max(widget.bookHeight, _stageSize.height);
    return Alignment.center.inscribe(
      Size(widget.bookWidth, widget.bookHeight),
      Offset.zero & Size(stageW, stageH),
    );
  }

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;

    final rawDt = (elapsed - prev).inMicroseconds / 1e6;
    if (rawDt <= 0) return;
    final clampedDt = rawDt.clamp(0.001, 0.05);
    final steps = clampedDt > 0.018 ? 2 : 1;
    final dt = clampedDt / steps;

    // Responsive tracking while finger/cursor steers; organic settle on release.
    final trackStiffness = _isInteracting ? 340.0 : (_isHovering ? 210.0 : 175.0);
    final trackDamping = _isInteracting ? 31.0 : (_isHovering ? 24.0 : 18.5);

    var settled = true;
    for (var i = 0; i < steps; i++) {
      final s1 = _yaw.step(
        dt,
        stiffness: trackStiffness,
        damping: trackDamping,
      );
      final s2 = _pitch.step(
        dt,
        stiffness: trackStiffness,
        damping: trackDamping,
      );
      final s3 = _lift.step(dt, stiffness: 240.0, damping: 24.0);
      final s4 = _mode3d.step(dt, stiffness: 220.0, damping: 26.0);
      settled = s1 && s2 && s3 && s4;
    }

    _poseNotifier.value = _snapshot();

    if (settled) {
      _ticker.stop();
      _lastTick = null;
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.mockup3d) return;
    _pointers[event.pointer] = event.localPosition;

    if (_pointers.length == 1) {
      final bookRect = _currentBookRect();
      _primaryPointer = event.pointer;
      _downPos = event.localPosition;
      _lastMovePos = event.localPosition;
      _lastMoveTime = event.timeStamp;
      _dragVelYaw = 0.0;
      _dragVelPitch = 0.0;
      _startedOnBook = bookRect.contains(event.localPosition);
      _isInteracting = true;

      if (_startedOnBook && !widget.hasPhoto) {
        final halfW = math.max(1.0, bookRect.width * 0.5);
        final halfH = math.max(1.0, bookRect.height * 0.5);
        _pressBiasX = ((event.localPosition.dx - bookRect.center.dx) / halfW)
            .clamp(-1.0, 1.0);
        _pressBiasY = ((event.localPosition.dy - bookRect.center.dy) / halfH)
            .clamp(-1.0, 1.0);
        _yaw.target =
            kBookRestYaw - softClampTilt(_pressBiasX * 0.28) * kBookMaxDeltaYaw;
        _pitch.target =
            kBookRestPitch +
            softClampTilt(_pressBiasY * 0.28) * kBookMaxDeltaPitch;
        _lift.target = 0.55;
      } else {
        _pressBiasX = 0.0;
        _pressBiasY = 0.0;
        _lift.target = _startedOnBook ? 0.25 : 0.45;
      }
      _ensureTicking();
    } else if (_pointers.length >= 2) {
      // Steady the cover while pinching to zoom a photo.
      _yaw.target = kBookRestYaw;
      _pitch.target = kBookRestPitch;
      _lift.target = 0.2;
      _dragVelYaw = 0.0;
      _dragVelPitch = 0.0;
      _ensureTicking();
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!widget.mockup3d) return;
    _pointers[event.pointer] = event.localPosition;
    if (event.pointer != _primaryPointer || _pointers.length != 1) return;

    final normSpanX = math.max(96.0, widget.bookWidth * 0.65);
    final normSpanY = math.max(96.0, widget.bookHeight * 0.65);

    final dragX = (event.localPosition.dx - _downPos.dx) / normSpanX;
    final dragY = (event.localPosition.dy - _downPos.dy) / normSpanY;
    final combinedX = _pressBiasX * 0.28 + dragX;
    final combinedY = _pressBiasY * 0.28 + dragY;

    // Use a subtler tilt amplitude while dragging to frame an inserted photo
    // directly on the book; full micro-3D range otherwise.
    final amplitude = (widget.hasPhoto && _startedOnBook) ? 0.42 : 1.0;

    final nextTargetYaw =
        kBookRestYaw - softClampTilt(combinedX) * kBookMaxDeltaYaw * amplitude;
    final nextTargetPitch =
        kBookRestPitch +
        softClampTilt(combinedY) * kBookMaxDeltaPitch * amplitude;

    final prevTime = _lastMoveTime;
    if (prevTime != null) {
      final dt = (event.timeStamp - prevTime).inMicroseconds / 1e6;
      if (dt > 0.002 && dt < 0.12) {
        final stepDx = (event.localPosition.dx - _lastMovePos.dx) / normSpanX;
        final stepDy = (event.localPosition.dy - _lastMovePos.dy) / normSpanY;
        final instYawVel = (-stepDx * kBookMaxDeltaYaw * amplitude) / dt;
        final instPitchVel = (stepDy * kBookMaxDeltaPitch * amplitude) / dt;
        _dragVelYaw = _dragVelYaw * 0.65 + instYawVel * 0.35;
        _dragVelPitch = _dragVelPitch * 0.65 + instPitchVel * 0.35;
      }
    }
    _lastMovePos = event.localPosition;
    _lastMoveTime = event.timeStamp;

    final travel = math.min(1.0, math.sqrt(dragX * dragX + dragY * dragY));
    _yaw.target = nextTargetYaw;
    _pitch.target = nextTargetPitch;
    _lift.target = (0.55 + 0.45 * travel) * amplitude;
    _ensureTicking();
  }

  void _handlePointerEnd(int pointerId, {bool cancelled = false}) {
    _pointers.remove(pointerId);
    if (_pointers.length == 1) {
      final remainingId = _pointers.keys.first;
      final remainingPos = _pointers[remainingId]!;
      _primaryPointer = remainingId;
      _downPos = remainingPos;
      _lastMovePos = remainingPos;
      _lastMoveTime = null;
      _pressBiasX = 0.0;
      _pressBiasY = 0.0;
      _dragVelYaw = 0.0;
      _dragVelPitch = 0.0;
      _startedOnBook = _currentBookRect().contains(remainingPos);
    } else if (pointerId == _primaryPointer) {
      _primaryPointer = _pointers.isEmpty ? null : _pointers.keys.first;
    }

    if (_pointers.isEmpty) {
      final wasInteracting = _isInteracting;
      _isInteracting = false;
      _pressBiasX = 0.0;
      _pressBiasY = 0.0;
      _lastMoveTime = null;

      if (widget.mockup3d) {
        if (wasInteracting && !cancelled) {
          // Subtle physical release impulse for a quick flick.
          _yaw.velocity += (_dragVelYaw * 0.16).clamp(-0.55, 0.55);
          _pitch.velocity += (_dragVelPitch * 0.16).clamp(-0.4, 0.4);
        }
        _yaw.target = kBookRestYaw;
        _pitch.target = kBookRestPitch;
        _lift.target = 0.0;
        _ensureTicking();
      }
      _dragVelYaw = 0.0;
      _dragVelPitch = 0.0;
    }
  }

  void _handleMouseHover(PointerEvent event) {
    if (!widget.mockup3d ||
        _isInteracting ||
        event.kind != PointerDeviceKind.mouse) {
      return;
    }
    final bookRect = _currentBookRect();
    final spanX = math.max(96.0, bookRect.width * 0.72);
    final spanY = math.max(96.0, bookRect.height * 0.72);
    final hx = (event.localPosition.dx - bookRect.center.dx) / spanX;
    final hy = (event.localPosition.dy - bookRect.center.dy) / spanY;

    _isHovering = true;
    _yaw.target = kBookRestYaw - softClampTilt(hx) * kBookMaxDeltaYaw * 0.52;
    _pitch.target =
        kBookRestPitch + softClampTilt(hy) * kBookMaxDeltaPitch * 0.52;
    _lift.target = 0.32;
    _ensureTicking();
  }

  void _handleMouseExit() {
    if (!_isHovering) return;
    _isHovering = false;
    if (!_isInteracting && widget.mockup3d) {
      _yaw.target = kBookRestYaw;
      _pitch.target = kBookRestPitch;
      _lift.target = 0.0;
      _ensureTicking();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Isolate CoverStudioPainter inside a RepaintBoundary so 60/120fps micro-3D
    // tilt and spring-back reuse the rasterized cover without repainting it.
    final cachedCoverArt = RepaintBoundary(child: widget.child);
    final interactiveArt = widget.hasPhoto
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: widget.onPhotoScaleStart,
            onScaleUpdate: widget.onPhotoScaleUpdate,
            child: cachedCoverArt,
          )
        : cachedCoverArt;

    return MouseRegion(
      onHover: _handleMouseHover,
      onExit: (_) => _handleMouseExit(),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: (e) => _handlePointerEnd(e.pointer),
        onPointerCancel: (e) => _handlePointerEnd(e.pointer, cancelled: true),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _stageSize = constraints.biggest;
            return Center(
              child: ValueListenableBuilder<BookTiltPose>(
                valueListenable: _poseNotifier,
                child: interactiveArt,
                builder: (context, pose, artChild) =>
                    _buildTransformedBook(pose: pose, artChild: artChild!),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTransformedBook({
    required BookTiltPose pose,
    required Widget artChild,
  }) {
    final width = widget.bookWidth;
    final height = widget.bookHeight;
    final isDark = widget.isDark;
    final m3d = pose.mode3d.clamp(0.0, 1.0);

    final leftRadius = 6.0 - 3.0 * m3d; // 6 -> 3
    final rightRadius = 6.0 + 2.0 * m3d; // 6 -> 8
    final radius = BorderRadius.horizontal(
      left: Radius.circular(leftRadius),
      right: Radius.circular(rightRadius),
    );

    final ny = pose.normalizedYaw;
    final np = pose.normalizedPitch;
    final tiltMag = math.min(1.0, math.sqrt(ny * ny + np * np));

    // Flat stage cast shadow lives outside the 3D Transform so blurred drop
    // shadows rest naturally on the gallery plane without edge seams.
    final groundShadow = Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _BookGroundShadowPainter(
            leftRadius: leftRadius,
            rightRadius: rightRadius,
            isDark: isDark,
            mode3d: m3d,
            normalizedYaw: ny,
            normalizedPitch: np,
            lift: pose.lift,
          ),
        ),
      ),
    );

    // Front cover surface rendered cleanly in 2D axis-aligned space before
    // bitmap perspective filtering, preventing stencil-clip edge jaggies.
    final frontCover = SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            artChild,
            if (m3d > 0.01) ...[
              // Left hardcover spine lighting + hinge crease
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: math.max(14.0, width * 0.065),
                child: IgnorePointer(
                  child: Opacity(
                    opacity: m3d,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0.0, 0.22, 0.45, 0.65, 1.0],
                          colors: [
                            Colors.black.withValues(alpha: 0.26),
                            Colors.white.withValues(
                              alpha: (0.17 - ny * 0.05).clamp(0.10, 0.24),
                            ),
                            Colors.black.withValues(alpha: 0.20),
                            Colors.white.withValues(alpha: 0.13),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Dynamic studio specular sheen & directional grazing shadow
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BookSheenPainter(
                      mode3d: m3d,
                      isDark: isDark,
                      normalizedYaw: ny,
                      normalizedPitch: np,
                      tiltMag: tiltMag,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final isFlatIdle =
        m3d <= 0.001 &&
        pose.yaw.abs() <= 1e-4 &&
        pose.pitch.abs() <= 1e-4 &&
        pose.lift.abs() <= 1e-4;

    if (isFlatIdle) {
      return SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [groundShadow, frontCover],
        ),
      );
    }

    // Unified extruded hardcover thickness behind the front cover (single
    // smooth rounded slab shifted along the projection vector — zero corner
    // notches, zero stray edge borders, zero seams on diagonal tilt).
    final bookDepth = (width * 0.042).clamp(7.0, 13.0);
    final slabDx = math.sin(pose.yaw) * bookDepth * m3d;
    final slabDy = -math.sin(pose.pitch) * bookDepth * m3d;

    final paddedW = width + _kAaGutter * 2;
    final paddedH = height + _kAaGutter * 2;

    final scale = 1.0 + pose.lift * 0.014 * m3d;
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, kBookPerspective * m3d)
      ..rotateX(pose.pitch * m3d)
      ..rotateY(pose.yaw * m3d)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          groundShadow,
          OverflowBox(
            minWidth: paddedW,
            maxWidth: paddedW,
            minHeight: paddedH,
            maxHeight: paddedH,
            child: Transform(
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              transform: matrix,
              child: SizedBox(
                width: paddedW,
                height: paddedH,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (m3d > 0.01)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _HardcoverSlabPainter(
                              bookSize: Size(width, height),
                              gutter: _kAaGutter,
                              leftRadius: leftRadius,
                              rightRadius: rightRadius,
                              offset: Offset(slabDx, slabDy),
                              coverColor: widget.coverColor,
                              isDark: isDark,
                              mode3d: m3d,
                            ),
                          ),
                        ),
                      ),
                    frontCover,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints soft ambient & contact shadows on the flat gallery stage behind the
/// tilted hardcover book.
class _BookGroundShadowPainter extends CustomPainter {
  const _BookGroundShadowPainter({
    required this.leftRadius,
    required this.rightRadius,
    required this.isDark,
    required this.mode3d,
    required this.normalizedYaw,
    required this.normalizedPitch,
    required this.lift,
  });

  final double leftRadius;
  final double rightRadius;
  final bool isDark;
  final double mode3d;
  final double normalizedYaw;
  final double normalizedPitch;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndCorners(
      rect.deflate(2.0 * mode3d),
      topLeft: Radius.circular(leftRadius),
      bottomLeft: Radius.circular(leftRadius),
      topRight: Radius.circular(rightRadius),
      bottomRight: Radius.circular(rightRadius),
    );

    final primaryDx = (9.0 - normalizedYaw * 11.0) * mode3d;
    final primaryDy =
        (8.0 + 9.0 * mode3d) + (normalizedPitch * 7.5 + lift * 3.5) * mode3d;
    final primarySigma = 8.5 + 6.0 * mode3d + lift * 3.0 * mode3d;
    final primaryAlpha = isDark
        ? (0.42 + 0.20 * mode3d + 0.05 * lift * mode3d)
        : (0.11 + 0.11 * mode3d + 0.04 * lift * mode3d);

    canvas.drawRRect(
      rrect.shift(Offset(primaryDx, primaryDy)),
      Paint()
        ..color = Colors.black.withValues(alpha: primaryAlpha.clamp(0.0, 0.78))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, primarySigma),
    );

    if (mode3d > 0.02) {
      final contactDx = (2.0 - normalizedYaw * 3.5) * mode3d;
      final contactDy = (5.0 + normalizedPitch * 2.5) * mode3d;
      canvas.drawRRect(
        rrect.shift(Offset(contactDx, contactDy)),
        Paint()
          ..color = Colors.black.withValues(
            alpha: (isDark ? 0.36 : 0.10) * mode3d,
          )
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            4.5 + lift * 1.5,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_BookGroundShadowPainter old) =>
      old.leftRadius != leftRadius ||
      old.rightRadius != rightRadius ||
      old.isDark != isDark ||
      old.mode3d != mode3d ||
      old.normalizedYaw != normalizedYaw ||
      old.normalizedPitch != normalizedPitch ||
      old.lift != lift;
}

/// Paints a single seamless extruded hardcover book block behind the front
/// cover, smoothly blending between the left hardcover spine and right stacked
/// page block with antialiased rounded corners.
class _HardcoverSlabPainter extends CustomPainter {
  const _HardcoverSlabPainter({
    required this.bookSize,
    required this.gutter,
    required this.leftRadius,
    required this.rightRadius,
    required this.offset,
    required this.coverColor,
    required this.isDark,
    required this.mode3d,
  });

  final Size bookSize;
  final double gutter;
  final double leftRadius;
  final double rightRadius;
  final Offset offset;
  final Color coverColor;
  final bool isDark;
  final double mode3d;

  @override
  void paint(Canvas canvas, Size size) {
    if (offset.distanceSquared < 0.09) return;

    // Slightly inset (0.4px) so non-protruding edges stay completely hidden
    // behind the front cover without sub-pixel fringe.
    final baseRect = Rect.fromLTWH(
      gutter + offset.dx,
      gutter + offset.dy,
      bookSize.width,
      bookSize.height,
    ).deflate(0.4);
    final slabRRect = RRect.fromRectAndCorners(
      baseRect,
      topLeft: Radius.circular(math.max(0.0, leftRadius - 0.4)),
      bottomLeft: Radius.circular(math.max(0.0, leftRadius - 0.4)),
      topRight: Radius.circular(math.max(0.0, rightRadius - 0.4)),
      bottomRight: Radius.circular(math.max(0.0, rightRadius - 0.4)),
    );

    final coverLum = coverColor.computeLuminance();
    final spineOuter = Color.lerp(coverColor, Colors.black, 0.38)!;
    final spineHighlight = Color.lerp(
      coverColor,
      Colors.white,
      coverLum < 0.08 ? 0.16 : 0.08,
    )!;
    final pageMid = isDark ? const Color(0xFFCBC3B4) : const Color(0xFFE9E2D2);
    final pageEdge = isDark ? const Color(0xFFDDD6C9) : const Color(0xFFF5EFE3);

    final gradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      stops: const [0.0, 0.04, 0.09, 0.14, 0.94, 1.0],
      colors: [
        spineOuter,
        spineHighlight,
        spineOuter,
        pageMid,
        pageMid,
        pageEdge,
      ],
    );

    final paint = Paint()
      ..isAntiAlias = true
      ..shader = gradient.createShader(baseRect)
      ..color = Colors.white.withValues(alpha: mode3d);

    canvas.drawRRect(slabRRect, paint);
  }

  @override
  bool shouldRepaint(_HardcoverSlabPainter old) =>
      old.bookSize != bookSize ||
      old.gutter != gutter ||
      old.leftRadius != leftRadius ||
      old.rightRadius != rightRadius ||
      old.offset != offset ||
      old.coverColor != coverColor ||
      old.isDark != isDark ||
      old.mode3d != mode3d;
}

/// Paints the dynamic studio specular light sweep and subtle directional
/// grazing shadow across the front cover surface.
class _BookSheenPainter extends CustomPainter {
  const _BookSheenPainter({
    required this.mode3d,
    required this.isDark,
    required this.normalizedYaw,
    required this.normalizedPitch,
    required this.tiltMag,
  });

  final double mode3d;
  final bool isDark;
  final double normalizedYaw;
  final double normalizedPitch;
  final double tiltMag;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Smooth directional grazing falloff across the full cover (wide
    // 0 -> 0.5 -> 1 stops so there is never a hard step or corner wedge).
    final leftShade = (-normalizedYaw - normalizedPitch * 0.45).clamp(0.0, 1.0);
    final rightShade = (normalizedYaw + normalizedPitch * 0.45).clamp(0.0, 1.0);
    final shadeAlpha = 0.065 * tiltMag * mode3d;

    if (shadeAlpha > 0.001 && (leftShade > 0.001 || rightShade > 0.001)) {
      final shadeGradient = LinearGradient(
        begin: const Alignment(-1.0, -0.45),
        end: const Alignment(1.0, 0.45),
        stops: const [0.0, 0.5, 1.0],
        colors: [
          Colors.black.withValues(alpha: shadeAlpha * leftShade),
          Colors.transparent,
          Colors.black.withValues(alpha: shadeAlpha * rightShade),
        ],
      );
      canvas.drawRect(
        rect,
        Paint()
          ..isAntiAlias = true
          ..shader = shadeGradient.createShader(rect),
      );
    }

    // 2. Soft studio specular sheen band (transparent at both ends, strictly
    // ordered stops inside (0, 1) so no hard diagonal cut can ever appear).
    final sheenAlpha = ((isDark ? 0.035 : 0.025) + 0.085 * tiltMag) * mode3d;
    if (sheenAlpha > 0.001) {
      final sheenCenter = (0.42 + normalizedYaw * 0.28 - normalizedPitch * 0.18)
          .clamp(0.22, 0.78);
      final sheenGradient = LinearGradient(
        begin: const Alignment(-1.0, -0.65),
        end: const Alignment(1.0, 0.65),
        stops: [sheenCenter - 0.20, sheenCenter, sheenCenter + 0.20],
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: sheenAlpha),
          Colors.white.withValues(alpha: 0.0),
        ],
      );
      canvas.drawRect(
        rect,
        Paint()
          ..isAntiAlias = true
          ..shader = sheenGradient.createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_BookSheenPainter old) =>
      old.mode3d != mode3d ||
      old.isDark != isDark ||
      old.normalizedYaw != normalizedYaw ||
      old.normalizedPitch != normalizedPitch ||
      old.tiltMag != tiltMag;
}
