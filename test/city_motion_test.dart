import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_components.dart';

void main() {
  testWidgets('tab motion keeps inactive page state', (tester) async {
    final field = GlobalKey<FormFieldState<String>>();
    Widget app(int index) => MaterialApp(
      home: Scaffold(body: CityTabMotion(index: index, children: [
        TextFormField(key: field),
        const Center(child: Text('Map tab')),
      ])),
    );

    await tester.pumpWidget(app(0));
    await tester.enterText(find.byType(TextFormField), 'Almaty');
    final state = field.currentState;
    await tester.pumpWidget(app(1));
    await tester.pumpAndSettle();
    expect(find.text('Map tab'), findsOneWidget);
    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    expect(field.currentState, same(state));
    expect(find.text('Almaty'), findsOneWidget);
  });

  testWidgets('gallery can be swiped and selected by thumbnail', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: CityGallery(
          keys: const ['one', 'two', 'three'],
          image: (key, height, radius) => SizedBox(
            height: height, child: Center(child: Text(key)),
          ),
          badge: const Text('Rating'),
        ),
      )));
      expect(find.text('1 / 3'), findsOneWidget);
      final page = find.byType(PageView);
      await tester.drag(page, Offset(-tester.getSize(page).width * .75, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      final thumbnail = find.byKey(const ValueKey('city-gallery-thumbnail-2'));
      expect(thumbnail.hitTestable(), findsOneWidget);
      expect(tester.getSemantics(thumbnail).getSemanticsData().label, 'Иллюстрация 3');
      await tester.tap(thumbnail);
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
