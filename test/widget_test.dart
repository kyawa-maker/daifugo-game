import 'package:flutter_test/flutter_test.dart';
import 'package:daifugo_game/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const DaifugoApp());
    expect(find.text('大富豪'), findsOneWidget);
  });
}
