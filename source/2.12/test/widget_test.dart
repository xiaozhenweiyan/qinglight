import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';

void main() {
  testWidgets('QingLight app boots', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.text('轻light'), findsWidgets);
  });
}
