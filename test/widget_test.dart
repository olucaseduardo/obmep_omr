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

  Future<void> signInWithPassword(WidgetTester tester) async {
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.last, 'senhaSegura123');
    await tester.tap(find.text('Entrar na plataforma'));
    await tester.pumpAndSettle();
  }

  testWidgets('Login validates short/empty password before authenticating', (
    tester,
  ) async {
    await pumpApp(tester, const Size(1280, 960));

    await tester.tap(find.text('Entrar na plataforma'));
    await tester.pumpAndSettle();
    expect(
      find.text('A senha deve ter pelo menos 6 caracteres.'),
      findsOneWidget,
    );
  });

  testWidgets('Desktop flow navigates through all 7 Figma desktop screens', (
    tester,
  ) async {
    await pumpApp(tester, const Size(1280, 960));

    // 1. Login Desktop (1:2)
    expect(find.text('Entrar na OMMC'), findsOneWidget);
    expect(find.text('Secretaria Municipal de Educação de Caxias'), findsOneWidget);

    await signInWithPassword(tester);

    // 2. Home Desktop (1:50)
    expect(find.text('Visão Geral'), findsOneWidget);
    expect(find.text('1.248'), findsOneWidget);
    expect(find.text('Provas ativas — OMMC 2026'), findsOneWidget);

    // 3. Cadastro de Prova e Gabarito Desktop (1:556)
    await tester.tap(find.text('Provas e gabaritos'));
    await tester.pumpAndSettle();
    expect(find.text('Cadastro de prova e gabarito oficial'), findsOneWidget);
    expect(find.text('20 / 20 preenchidas'), findsOneWidget);

    // 4. Estados da Aplicação / Enviar Fotos Desktop (1:2770)
    await tester.tap(find.text('Enviar fotos'));
    await tester.pumpAndSettle();
    expect(find.text('Estados da aplicação'), findsOneWidget);
    expect(find.text('Carregando / Processamento YOLO26n'), findsOneWidget);

    // 5. Revisão de Marcações Ambíguas Desktop (1:1369)
    await tester.tap(find.text('Revisão'));
    await tester.pumpAndSettle();
    expect(find.text('Revisão de marcações ambíguas'), findsOneWidget);
    expect(find.text('Ana Clara Sousa — Questão 07'), findsOneWidget);

    // 6. Ranking Geral Desktop (1:1735)
    await tester.tap(find.text('Ranking geral'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking geral de pontuação'), findsOneWidget);
    expect(find.text('Gabrielly Mendes Rocha'), findsWidgets);

    // 7. Resultado do Estudante / Ver Prova Desktop (1:2098)
    await tester.tap(find.text('Ver prova').first);
    await tester.pumpAndSettle();
    expect(find.text('Voltar para o ranking'), findsOneWidget);
    expect(find.text('Comparativo questão a questão'), findsOneWidget);
  });

  testWidgets('Mobile flow navigates through all 7 Figma mobile screens', (
    tester,
  ) async {
    await pumpApp(tester, const Size(390, 844));

    // 1. Login Mobile (1:320)
    expect(find.text('Entrar na OMMC'), findsOneWidget);
    expect(find.text('IFMA • Caxias'), findsOneWidget);

    await signInWithPassword(tester);

    // 2. Home Mobile (1:379)
    expect(find.text('Visão geral da correção'), findsOneWidget);

    // 3. Cadastro de Prova Mobile (1:987)
    await tester.tap(find.text('Cadastrar prova'));
    await tester.pumpAndSettle();
    expect(find.text('Cadastrar prova'), findsOneWidget);
    expect(find.text('20/20'), findsOneWidget);

    // 4. Estados do Sistema Mobile (1:2914)
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('Estados do sistema'), findsOneWidget);
    expect(find.text('Carregando YOLO26n'), findsOneWidget);

    // 5. Revisão Mobile (1:1595)
    await tester.tap(find.text('Revisão'));
    await tester.pumpAndSettle();
    expect(find.text('Revisão de rasuras'), findsOneWidget);

    // 6. Ranking Mobile (1:1976)
    await tester.tap(find.text('Ranking'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking geral'), findsOneWidget);

    // 7. Resultado do Estudante Mobile (1:2475)
    await tester.tap(find.text('Ver prova'));
    await tester.pumpAndSettle();
    expect(find.text('Resultado da prova'), findsOneWidget);
    expect(find.text('Gabarito comparado (YOLO26n)'), findsOneWidget);
  });

  testWidgets(
    'Interactive actions update exam key, review queue, and ranking filter',
    (tester) async {
      await pumpApp(tester, const Size(1280, 960));

      await signInWithPassword(tester);

      // Open Provas e gabaritos and save official answer key
      await tester.tap(find.text('Provas e gabaritos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar prova e gabarito'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Prova e gabarito oficial salvos'),
        findsOneWidget,
      );

      // Open Revisão and confirm Ana Clara Sousa Q07
      await tester.tap(find.text('Revisão'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Clara Sousa — Questão 07'), findsOneWidget);
      await tester.tap(find.text('Confirmar e ir para próxima'));
      await tester.pumpAndSettle();
      expect(find.text('Pedro Henrique Lima — Questão 14'), findsOneWidget);

      // Open Ranking and switch to Nível 1
      await tester.tap(find.text('Ranking geral'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nível 1'));
      await tester.pumpAndSettle();
      expect(find.text('Sofia Alencar Martins'), findsWidgets);
    },
  );
}
