import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ngaouni_edt/app.dart';
import 'package:ngaouni_edt/data/seed.dart';
import 'package:ngaouni_edt/state/app_state.dart';

void main() {
  testWidgets('affiche l’écran de connexion au démarrage', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = AppState.memory(Seed.build());
    await tester.pumpWidget(NgaoUniApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
