import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/core/monetization/plan_option.dart';

void main() {
  testWidgets(
      'international team price stays complete on a compact phone with large text',
      (tester) async {
    const price = 'IDR 1.299.000,00 / year';
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
                child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: PlanOption(
                        title: '50 employees',
                        price: const Text(price),
                        selected: false,
                        detail: '1 admin included · Yearly team total',
                        onSelect: () => taps++))))));
    final label = find.text(price);
    expect(label, findsOneWidget);
    expect(tester.getRect(label).right, lessThan(320));
    expect(tester.takeException(), isNull);
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
}
