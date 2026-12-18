import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/core/network/api_client.dart';
import 'package:pajak_toraja/core/storage/app_settings_storage.dart';
import 'package:pajak_toraja/core/storage/token_storage.dart';
import 'package:pajak_toraja/data/local/app_database.dart';
import 'package:pajak_toraja/data/models/pesta_model.dart';
import 'package:pajak_toraja/data/models/tarif_model.dart';
import 'package:pajak_toraja/data/repositories/operasional_repository.dart';
import 'package:pajak_toraja/features/operasional/presentation/transaksi_form_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePickerRepo extends OperasionalRepository {
  _FakePickerRepo(super.api, super.db);

  @override
  Future<List<PestaModel>> getPesta({String? q}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      PestaModel(
        id: 3,
        namaPesta: 'Pesta Sudah Lewat',
        tanggalAcara: today.subtract(const Duration(days: 10)),
        tanggalSelesai: today.subtract(const Duration(days: 9)),
        namaPemilik: 'Yohanis Lewat',
        nik: '7300',
        alamat: 'Rantepao',
        noHp: '080000',
        kecamatan: 'Rantepao',
        lembang: 'Malango',
        noSuratIzin: '000/X/2026',
        kategori: PestaModel.kategoriRambuTuka,
      ),
      PestaModel(
        id: 1,
        namaPesta: 'Pesta Hari Ini',
        tanggalAcara: today,
        tanggalSelesai: today,
        namaPemilik: 'Anton Hari Ini',
        nik: '7301',
        alamat: 'Makale',
        noHp: '081111',
        kecamatan: 'Makale',
        lembang: 'Bombongan',
        noSuratIzin: '001/XII/2026',
        kategori: PestaModel.kategoriRambuTuka,
      ),
      PestaModel(
        id: 2,
        namaPesta: 'Pesta Mendatang',
        tanggalAcara: today.add(const Duration(days: 5)),
        tanggalSelesai: today.add(const Duration(days: 6)),
        namaPemilik: 'Elisabeth Baru',
        nik: '7302',
        alamat: 'Tongkonan Bamba',
        noHp: '082222',
        kecamatan: 'Sanggalla',
        lembang: 'Buntu Masakke',
        noSuratIzin: '099/XII/2026',
        kategori: PestaModel.kategoriRambuSolo,
      ),
    ];
  }

  @override
  Future<List<TarifModel>> getTarif() async {
    return const [
      TarifModel(jenisHewan: 'KERBAU', nominal: 350000),
      TarifModel(jenisHewan: 'BABI', nominal: 250000),
    ];
  }
}

void main() {
  testWidgets(
    'TransaksiFormPage mengurutkan pesta terbaru di atas dan mendukung pencarian',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tokenStorage = TokenStorage();
      await tokenStorage.init();
      final settingsStorage = AppSettingsStorage();
      await settingsStorage.init();
      final api = ApiClient(tokenStorage);
      final db = AppDatabase.instance;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppSettingsStorage>.value(
          value: settingsStorage,
          child: RepositoryProvider<OperasionalRepository>.value(
            value: _FakePickerRepo(api, db),
            child: const MaterialApp(home: TransaksiFormPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pesta terbaru otomatis terpilih pertama, dan field wajib pajak tetap kosong.
      expect(find.text('Pesta Mendatang'), findsOneWidget);
      expect(find.textContaining('Elisabeth Baru'), findsOneWidget);

      // Buka pemilih pesta.
      await tester.tap(find.text('Pesta Mendatang'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Kegiatan Pesta'), findsOneWidget);
      expect(find.text('Terbaru'), findsWidgets);

      // Pastikan pesta yang sudah lewat tidak ditampilkan, hanya hari ini & mendatang.
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Pesta Sudah Lewat'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Pesta Mendatang'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Pesta Hari Ini')),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'Anton Hari Ini',
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: sheet, matching: find.text('Pesta Hari Ini')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Pesta Mendatang'),
        ),
        findsNothing,
      );

      // Pilih pesta hasil pencarian dan pastikan field wajib pajak tetap kosong.
      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Pesta Hari Ini')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pesta Hari Ini'), findsOneWidget);
      expect(find.textContaining('Anton Hari Ini'), findsOneWidget);
      expect(find.text('Anton Hari Ini'), findsNothing);
    },
  );
}
