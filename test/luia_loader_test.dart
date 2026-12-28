import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luia/widgets/luia_loader.dart';

void main() {
  testWidgets('Luia anima el trazo y respeta el movimiento reducido', (
    tester,
  ) async {
    Widget loader(bool reduced) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Center(child: LuiaLoader(size: 18)),
      ),
    );
    await tester.pumpWidget(loader(false));
    expect(tester.getSize(find.byType(LuiaLoader)), const Size.square(18));
    expect(find.bySemanticsLabel('Cargando'), findsOneWidget);
    for (final ms in [350, 500, 600, 300, 200]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(tester.binding.hasScheduledFrame, isTrue);
    }
    await tester.pumpWidget(loader(true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
