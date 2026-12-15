import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/core/network/api_client.dart';
import 'package:pajak_toraja/core/storage/token_storage.dart';
import 'package:pajak_toraja/data/local/app_database.dart';
import 'package:pajak_toraja/data/models/transaksi_model.dart';
import 'package:pajak_toraja/data/repositories/operasional_repository.dart';
import 'package:pajak_toraja/features/operasional/presentation/petua_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePetuaTransaksiRepo extends OperasionalRepository {
  _FakePetuaTransaksiRepo(super.api, super.db);

  @override
  Future<List<TransaksiModel>> getTransaksi({
    String? status,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    return [
      TransaksiModel.fromJson({
        'id': 1,
        'kodeStruk': 'PPTH-20261215-0001',
        'pestaId': 5,
        'jenisHewan': 'BABI',
        'nominal': 250000,
        'metode': 'TUNAI',
        'status': 'LUNAS',
        'createdAt': '2026-12-15T04:00:00.000Z',
        'wajibPajakNama': 'Andarias Duma',
        'yangDituju': 'Ekawanto Saba',
        'untukKeperluan': "Petua' ke Tobalu",
        'pesta': {
          'namaPesta': "Rambu Solo' Ibu Elisabeth",
          'namaPemilik': 'Ekawanto Saba',
        },
      }),
    ];
  }
}

void main() {
  testWidgets(
    'PetuaListPage tidak punya tombol tambah dan mengambil data dari transaksi',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = TokenStorage();
      await storage.init();
      final api = ApiClient(storage);
      final db = AppDatabase.instance;

      await tester.pumpWidget(
        RepositoryProvider<OperasionalRepository>.value(
          value: _FakePetuaTransaksiRepo(api, db),
          child: const MaterialApp(home: PetuaListPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text("Rambu Solo' Ibu Elisabeth"), findsOneWidget);
      expect(find.text('Andarias Duma → Ekawanto Saba'), findsOneWidget);
      expect(find.text('Babi'), findsOneWidget);
      expect(find.text("Petua' ke Tobalu"), findsOneWidget);
    },
  );
}
