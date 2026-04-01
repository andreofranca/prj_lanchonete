import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lanchonete_controle/models/loja.dart';
import 'package:lanchonete_controle/screens/gestao_lojas_screen.dart';

void main() {
  Finder campoPorLabel(String label) {
    return find.ancestor(
      of: find.text(label),
      matching: find.byType(TextFormField),
    );
  }

  Future<void> abrirDialogNovaLoja(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Nova Loja'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> preencherFormularioBase(WidgetTester tester) async {
    await tester.enterText(
      campoPorLabel('Nome da Loja *'),
      'Loja Centro',
    );
    await tester.enterText(
      campoPorLabel('CEP *'),
      '21310230',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      campoPorLabel('Numero *'),
      '100',
    );
    await tester.enterText(
      campoPorLabel('WhatsApp da Loja *'),
      '21999999999',
    );
    await tester.enterText(
      campoPorLabel('Valor por KM (R\$) *'),
      '8,50',
    );
    await tester.pump();
  }

  Widget criarTelaTeste({
    required Future<void> Function(Loja loja) onCriarLoja,
    Future<Map<String, dynamic>?> Function(String cep)? onBuscarCep,
    Future<LatLng?> Function(String endereco)? onGeocodificar,
  }) {
    return MaterialApp(
      home: TelaGestaoLojas(
        observarLojas: () => Stream.value(const <Loja>[]),
        criarLoja: onCriarLoja,
        buscarEnderecoPorCep: onBuscarCep,
        geocodificarEndereco: onGeocodificar,
      ),
    );
  }

  testWidgets('preenche endereco e coordenadas automaticamente pelo CEP', (
    tester,
  ) async {
    await tester.pumpWidget(
      criarTelaTeste(
        onCriarLoja: (_) async {},
        onBuscarCep: (_) async => {
          'logradouro': 'Rua do Catete',
          'bairro': 'Catete',
          'localidade': 'Rio de Janeiro',
          'uf': 'RJ',
        },
        onGeocodificar: (_) async => const LatLng(-22.9251, -43.1767),
      ),
    );

    await tester.pumpAndSettle();
    await abrirDialogNovaLoja(tester);
    await tester.enterText(
      campoPorLabel('CEP *'),
      '21310230',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Rua do Catete'), findsOneWidget);
    expect(find.text('Catete'), findsOneWidget);
    expect(find.text('Rio de Janeiro'), findsOneWidget);
    expect(find.textContaining('-22.925100'), findsOneWidget);
  });

  testWidgets('salva loja e mostra sucesso', (tester) async {
    Loja? lojaCriada;

    await tester.pumpWidget(
      criarTelaTeste(
        onCriarLoja: (loja) async {
          lojaCriada = loja;
        },
        onBuscarCep: (_) async => {
          'logradouro': 'Rua do Catete',
          'bairro': 'Catete',
          'localidade': 'Rio de Janeiro',
          'uf': 'RJ',
        },
        onGeocodificar: (_) async => const LatLng(-22.9251, -43.1767),
      ),
    );

    await tester.pumpAndSettle();
    await abrirDialogNovaLoja(tester);
    await preencherFormularioBase(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
    await tester.pumpAndSettle();

    expect(lojaCriada, isNotNull);
    expect(lojaCriada!.nome, 'Loja Centro');
    expect(lojaCriada!.cep, '21310230');
    expect(lojaCriada!.logradouro, 'Rua do Catete');
    expect(lojaCriada!.bairro, 'Catete');
    expect(lojaCriada!.cidade, 'Rio de Janeiro');
    expect(lojaCriada!.uf, 'RJ');
    expect(lojaCriada!.latitude, -22.9251);
    expect(lojaCriada!.longitude, -43.1767);
    expect(find.text('Loja cadastrada com sucesso.'), findsOneWidget);
  });

  testWidgets('mostra erro detalhado de RLS ao salvar loja', (tester) async {
    await tester.pumpWidget(
      criarTelaTeste(
        onCriarLoja: (_) async {
          throw const PostgrestException(
            code: '54001',
            message: 'stack depth limit exceeded',
          );
        },
        onBuscarCep: (_) async => {
          'logradouro': 'Rua do Catete',
          'bairro': 'Catete',
          'localidade': 'Rio de Janeiro',
          'uf': 'RJ',
        },
        onGeocodificar: (_) async => const LatLng(-22.9251, -43.1767),
      ),
    );

    await tester.pumpAndSettle();
    await abrirDialogNovaLoja(tester);
    await preencherFormularioBase(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('recursao no RLS da tabela lojas'),
      findsOneWidget,
    );
  });
}
