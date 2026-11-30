import 'package:flutter_test/flutter_test.dart';
import 'package:qingcheng_swim/main.dart';

void main() {
  testWidgets('QingChengSwimApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const QingChengSwimApp());
  });
}
