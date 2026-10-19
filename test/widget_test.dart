import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartwatch_app/data/mock_sensor_repository.dart';
import 'package:smartwatch_app/data/sensor_repository.dart';
import 'package:smartwatch_app/main.dart';

void main() {
  testWidgets('shows the smartwatch dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(
      Provider<SensorRepository>(
        create: (_) => MockSensorRepository(),
        child: const MyApp(),
      ),
    );

    expect(find.text('Smartwatch Monitor'), findsOneWidget);
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Goal: 10000 steps'), findsOneWidget);
  });
}
