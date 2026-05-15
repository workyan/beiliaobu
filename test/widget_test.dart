import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:beiliaobu/src/app.dart';

void main() {
  testWidgets('renders primary tabs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PrepLedgerApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('首页'), findsWidgets);
    expect(find.text('原料'), findsWidgets);
    expect(find.text('补货'), findsWidgets);
    expect(find.text('统计'), findsWidgets);
  });
}
