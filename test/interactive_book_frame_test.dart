import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku_cover_studio/ui/interactive_book_frame.dart';

Future<void> pumpFrames(WidgetTester tester, {int count = 18}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  Widget buildHarness({
    bool mockup3d = true,
    bool hasPhoto = false,
    GestureScaleStartCallback? onPhotoScaleStart,
    GestureScaleUpdateCallback? onPhotoScaleUpdate,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 500,
          child: InteractiveBookStage(
            bookWidth: 200,
            bookHeight: 300,
            mockup3d: mockup3d,
            isDark: false,
            coverColor: const Color(0xFFF4EFE4),
            hasPhoto: hasPhoto,
            onPhotoScaleStart: onPhotoScaleStart,
            onPhotoScaleUpdate: onPhotoScaleUpdate,
            child: const ColoredBox(color: Color(0xFFF4EFE4)),
          ),
        ),
      ),
    );
  }

  Finder bookTransformFinder() => find.descendant(
    of: find.byType(InteractiveBookStage),
    matching: find.byType(Transform),
  );

  Matrix4 readBookTransform(WidgetTester tester) {
    final transform = tester.widget<Transform>(bookTransformFinder());
    return transform.transform;
  }

  test('softClampTilt is bounded, odd, and monotonic', () {
    expect(softClampTilt(0.0), closeTo(0.0, 1e-9));
    expect(softClampTilt(10.0), lessThanOrEqualTo(1.0));
    expect(softClampTilt(-10.0), greaterThanOrEqualTo(-1.0));
    expect(softClampTilt(0.8), closeTo(-softClampTilt(-0.8), 1e-9));
    expect(softClampTilt(1.2), greaterThan(softClampTilt(0.4)));
  });

  testWidgets('3D hardcover tilts smoothly with drag and springs back to rest', (
    tester,
  ) async {
    await tester.pumpWidget(buildHarness(mockup3d: true));
    await tester.pumpAndSettle();

    final transformWidget = tester.widget<Transform>(bookTransformFinder());
    expect(transformWidget.filterQuality, FilterQuality.medium);
    final restMatrix = transformWidget.transform;
    expect(
      restMatrix.entry(3, 2),
      closeTo(kBookPerspective * math.cos(kBookRestYaw), 1e-6),
    );
    // Resting yaw is negative (-0.08 rad), so entry(0, 2) = sin(yaw) < 0.
    final restSinY = restMatrix.entry(0, 2);
    expect(restSinY, lessThan(0));

    // Drag rightward from the center of the book -> turns cover right (more negative yaw).
    final center = tester.getCenter(find.byType(InteractiveBookStage));
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(90, 60));
    await pumpFrames(tester);

    final rightDownMatrix = readBookTransform(tester);
    // Entry(0, 2) reflects sin(yaw) (more negative than rest).
    expect(rightDownMatrix.entry(0, 2), lessThan(restSinY - 0.03));
    // Entry(2, 1) reflects sin(pitch) (> 0 when dragged downward).
    expect(rightDownMatrix.entry(2, 1), greaterThan(0.02));

    // Drag leftward past center -> turns cover left (positive yaw).
    await gesture.moveBy(const Offset(-220, -120));
    await pumpFrames(tester, count: 24);

    final leftUpMatrix = readBookTransform(tester);
    expect(leftUpMatrix.entry(0, 2), greaterThan(0.01));
    expect(leftUpMatrix.entry(2, 1), lessThan(-0.02));

    // Release -> spring settles back to rest pose and ticker stops cleanly.
    await gesture.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    final settledMatrix = readBookTransform(tester);
    expect(settledMatrix.entry(0, 2), closeTo(restSinY, 1e-3));
    expect(settledMatrix.entry(2, 1), closeTo(0.0, 1e-3));
  });

  testWidgets('mouse hover gently tilts 3D hardcover and resets on exit', (
    tester,
  ) async {
    await tester.pumpWidget(buildHarness(mockup3d: true));
    await tester.pumpAndSettle();

    final restSinY = readBookTransform(tester).entry(0, 2);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    final center = tester.getCenter(find.byType(InteractiveBookStage));
    await mouse.moveTo(center + const Offset(-70, -50));
    await pumpFrames(tester);

    final hoveredMatrix = readBookTransform(tester);
    expect(hoveredMatrix.entry(0, 2), greaterThan(restSinY + 0.02));
    expect(hoveredMatrix.entry(2, 1), lessThan(-0.01));

    await mouse.moveTo(const Offset(999, 999));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    final settledMatrix = readBookTransform(tester);
    expect(settledMatrix.entry(0, 2), closeTo(restSinY, 1e-3));
    expect(settledMatrix.entry(2, 1), closeTo(0.0, 1e-3));
  });

  testWidgets('flat mode disables 3D transform and ignores tilt drags', (
    tester,
  ) async {
    await tester.pumpWidget(buildHarness(mockup3d: false));
    await tester.pumpAndSettle();

    expect(bookTransformFinder(), findsNothing);

    final center = tester.getCenter(find.byType(InteractiveBookStage));
    await tester.dragFrom(center, const Offset(80, 50));
    await tester.pumpAndSettle();

    expect(bookTransformFinder(), findsNothing);
  });

  testWidgets('toggling mockup3d animates smoothly between 3D and flat', (
    tester,
  ) async {
    await tester.pumpWidget(buildHarness(mockup3d: true));
    await tester.pumpAndSettle();
    expect(bookTransformFinder(), findsOneWidget);

    await tester.pumpWidget(buildHarness(mockup3d: false));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(bookTransformFinder(), findsNothing);

    await tester.pumpWidget(buildHarness(mockup3d: true));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(bookTransformFinder(), findsOneWidget);
  });

  testWidgets('photo drag gesture coexists with micro-3D tilt', (tester) async {
    var scaleStarts = 0;
    var scaleUpdates = 0;

    await tester.pumpWidget(
      buildHarness(
        mockup3d: true,
        hasPhoto: true,
        onPhotoScaleStart: (_) => scaleStarts++,
        onPhotoScaleUpdate: (_) => scaleUpdates++,
      ),
    );
    await tester.pumpAndSettle();

    final restSinY = readBookTransform(tester).entry(0, 2);
    final center = tester.getCenter(find.byType(InteractiveBookStage));

    // Dragging on the book pans the photo AND gently tilts the cover.
    final onBook = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 16));
    await onBook.moveBy(const Offset(80, 0));
    await pumpFrames(tester);

    expect(scaleStarts, greaterThan(0));
    expect(scaleUpdates, greaterThan(0));
    expect(readBookTransform(tester).entry(0, 2), lessThan(restSinY - 0.01));

    await onBook.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    // Dragging in the outer stage margin tilts the book without panning photo.
    final prevStarts = scaleStarts;
    final prevUpdates = scaleUpdates;
    final inMargin = await tester.startGesture(const Offset(20, 250));
    await tester.pump(const Duration(milliseconds: 16));
    await inMargin.moveBy(const Offset(90, 0));
    await pumpFrames(tester);

    expect(scaleStarts, equals(prevStarts));
    expect(scaleUpdates, equals(prevUpdates));
    expect(readBookTransform(tester).entry(0, 2), lessThan(restSinY - 0.03));

    await inMargin.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  });
}
