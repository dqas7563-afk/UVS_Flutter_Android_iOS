import 'package:flutter_test/flutter_test.dart';
import 'package:uvs_premium_messaging/main.dart';
void main() { testWidgets('Splash branding', (tester) async { await tester.pumpWidget(const UVS()); expect(find.text('UVS'), findsOneWidget); }); }
