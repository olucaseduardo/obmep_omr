import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ommc_gabaritos/main.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OmmcGabaritosApp(firebaseEnabled: false));
    await tester.pumpAndSettle();
  }

  Future<void> signInWithCredentials(WidgetTester tester) async {
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.first, 'professor@ifma.edu.br');
    await tester.enterText(fields.last, 'senhaSegura123');
    await tester.tap(find.text('Entrar na plataforma'));
    await tester.pumpAndSettle();
  }

  testWidgets('Login validates email and short password before authenticating', (
    tester,
  ) async {
    await pumpApp(tester, const Size(1280, 960));

    await tester.tap(find.text('Entrar na plataforma'));
    await tester.pumpAndSettle();
    expect(
      find.text('Informe um e-mail institucional válido.'),
      findsOneWidget,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'professor@ifma.edu.br');
    await tester.tap(find.text('Entrar na plataforma'));
    await tester.pumpAndSettle();
    expect(
      find.text('A senha deve ter pelo menos 6 caracteres.'),
      findsOneWidget,
    );
  });

  testWidgets('Desktop flow navigates cleanly with zero mock data', (
    tester,
  ) async {
    await pumpApp(tester, const Size(1280, 960));

    // 1. Login Desktop
    expect(find.text('Entrar na OMMC'), findsOneWidget);
    expect(
      find.text('Secretaria Municipal de Educação de Caxias'),
      findsOneWidget,
    );

    await signInWithCredentials(tester);

    // 2. Home Desktop (clean empty database state)
    expect(find.text('Visão Geral'), findsOneWidget);
    expect(find.text('Nenhuma prova cadastrada ainda'), findsOneWidget);
    expect(find.text('Nenhum lote de gabaritos enviado ainda.'), findsOneWidget);

    // 3. Cadastro de Prova e Gabarito Desktop
    await tester.tap(find.text('Provas e gabaritos'));
    await tester.pumpAndSettle();
    expect(find.text('Cadastro de prova e gabarito oficial'), findsOneWidget);
    expect(find.text('0 / 20 preenchidas'), findsOneWidget);

    // 4. Estados da Aplicação / Enviar Fotos Desktop
    await tester.tap(find.text('Enviar fotos'));
    await tester.pumpAndSettle();
    expect(find.text('Estados da aplicação'), findsOneWidget);
    expect(find.text('Aguardando envio de lote...'), findsOneWidget);

    // 5. Revisão Desktop (empty queue)
    await tester.tap(find.text('Revisão'));
    await tester.pumpAndSettle();
    expect(find.text('Revisão de marcações ambíguas'), findsOneWidget);
    expect(find.text('Nenhuma marcação ambígua pendente'), findsOneWidget);

    // 6. Ranking Geral Desktop (empty classification)
    await tester.tap(find.text('Ranking geral'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking geral de pontuação'), findsOneWidget);
    expect(
      find.text('Nenhum estudante classificado neste nível ainda.'),
      findsOneWidget,
    );
  });

  testWidgets('Mobile flow navigates cleanly with zero mock data', (
    tester,
  ) async {
    await pumpApp(tester, const Size(390, 844));

    // 1. Login Mobile
    expect(find.text('Entrar na OMMC'), findsOneWidget);
    expect(find.text('IFMA • Caxias'), findsOneWidget);

    await signInWithCredentials(tester);

    // 2. Home Mobile
    expect(find.text('Visão geral da correção'), findsOneWidget);
    expect(find.text('Nenhuma prova cadastrada'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    // Pull-to-refresh gesture
    await tester.fling(
      find.text('Visão geral da correção'),
      const Offset(0, 300),
      800,
    );
    await tester.pumpAndSettle();

    // 3. Cadastro de Prova Mobile
    await tester.tap(find.text('Cadastrar prova'));
    await tester.pumpAndSettle();
    expect(find.text('Cadastrar prova'), findsOneWidget);
    expect(find.text('0/20'), findsOneWidget);

    // 4. Estados do Sistema Mobile
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('Estados do sistema'), findsOneWidget);

    // 5. Revisão Mobile
    await tester.tap(find.text('Revisão'));
    await tester.pumpAndSettle();
    expect(find.text('Revisão de rasuras'), findsOneWidget);

    // 6. Ranking Mobile
    await tester.tap(find.text('Ranking'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking geral'), findsOneWidget);
  });

  testWidgets(
    'Saving a new exam populates Home without mock records',
    (tester) async {
      await pumpApp(tester, const Size(1280, 960));
      await signInWithCredentials(tester);

      // Open Provas e gabaritos and save first exam
      await tester.tap(find.text('Provas e gabaritos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar prova e gabarito'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Prova e gabarito oficial salvos'),
        findsOneWidget,
      );

      // Return to Home and verify the saved exam is listed
      await tester.tap(find.text('Visão geral'));
      await tester.pumpAndSettle();
      expect(find.text('Nível 1'), findsOneWidget);
      expect(find.text('Nenhuma prova cadastrada ainda'), findsNothing);
    },
  );
}
