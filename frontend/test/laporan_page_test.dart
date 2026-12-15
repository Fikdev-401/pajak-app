import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/core/network/api_client.dart';
import 'package:pajak_toraja/core/network/api_exception.dart';
import 'package:pajak_toraja/core/storage/token_storage.dart';
import 'package:pajak_toraja/data/local/app_database.dart';
import 'package:pajak_toraja/data/models/laporan_acara_model.dart';
import 'package:pajak_toraja/data/models/laporan_model.dart';
import 'package:pajak_toraja/data/models/laporan_rekap_model.dart';
import 'package:pajak_toraja/data/models/pesta_model.dart';
import 'package:pajak_toraja/data/models/rekap_kecamatan_model.dart';
import 'package:pajak_toraja/data/models/rekap_penyetor_model.dart';
import 'package:pajak_toraja/data/models/user_model.dart';
import 'package:pajak_toraja/data/repositories/auth_repository.dart';
import 'package:pajak_toraja/data/repositories/operasional_repository.dart';
import 'package:pajak_toraja/data/repositories/user_repository.dart';
import 'package:pajak_toraja/features/auth/bloc/auth_bloc.dart';
import 'package:pajak_toraja/features/auth/bloc/auth_state.dart';
import 'package:pajak_toraja/features/auth/services/google_auth_service.dart';
import 'package:pajak_toraja/features/operasional/presentation/laporan_acara_detail_page.dart';
import 'package:pajak_toraja/features/operasional/presentation/laporan_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOperasionalRepository extends OperasionalRepository {
  _FakeOperasionalRepository(super.api, super.db, {this.offline = false});

  final bool offline;
  int daftarPestaCalls = 0;

  @override
  Future<RekapKecamatanModel> getRekapKecamatan({
    String? kecamatan,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    return RekapKecamatanModel.fromJson({
      'kecamatanList': ['Sanggalla', 'Mengkendek'],
      'selectedKecamatan': kecamatan,
      'ringkasan': {
        'rambuSoloPesta': 1,
        'rambuSoloNominal': 350000,
        'rambuTukaPesta': 1,
        'rambuTukaNominal': 250000,
        'kerbauPesta': 1,
        'kerbauCount': 1,
        'kerbauNominal': 350000,
        'babiPesta': 1,
        'babiCount': 1,
        'babiNominal': 250000,
        'totalPesta': 2,
        'totalPenerimaan': 600000,
      },
      'items': [
        {
          'no': 1,
          'pestaId': 7,
          'tanggal': '2026-12-10T02:00:00.000Z',
          'namaPesta': "Rambu Solo' Keluarga Rante",
          'kategori': 'RAMBU_SOLO',
          'kategoriLabel': 'Rambu Solo',
          'kecamatan': 'Sanggalla',
          'jenisTangkeanSura': 'Kerbau',
          'nilaiPajak': 350000,
          'jumlahTransaksi': 1,
          'keterangan': 'Adat',
        },
      ],
    });
  }

  @override
  Future<RekapPenyetorModel> getRekapPenyetor({
    DateTime? dari,
    DateTime? sampai,
    String? kecamatan,
  }) async {
    return RekapPenyetorModel.fromJson({
      'ringkasan': {
        'kerbauCount': 1,
        'kerbauTarif': 350000,
        'kerbauTotal': 350000,
        'babiCount': 1,
        'babiTarif': 250000,
        'babiTotal': 250000,
        'totalTransaksi': 2,
        'totalPenerimaan': 600000,
        'totalBiayaAdmin': 19000,
        'totalBayarSemua': 619000,
      },
      'items': [
        {
          'no': 1,
          'transaksiId': 1,
          'kodeStruk': 'TRX-20261210-A001',
          'tanggal': '2026-12-10T02:00:00.000Z',
          'namaPenyetor': 'Yohanes Tandi',
          'jenisTangkeanSura': 'Kerbau',
          'tarifPajak': 350000,
          'nilaiPajak': 350000,
          'biayaAdmin': 9500,
          'totalBayar': 359500,
          'keterangan': "Rambu Solo'",
          'namaPesta': "Rambu Solo' Keluarga Rante",
          'kecamatan': 'Sanggalla',
        },
      ],
    });
  }

  @override
  Future<LaporanRekapModel> getLaporanRekap({
    required String mode,
    required DateTime dari,
    required DateTime sampai,
  }) async {
    return LaporanRekapModel.fromJson({
      'mode': mode,
      'dari': dari.toIso8601String(),
      'sampai': sampai.toIso8601String(),
      'tzOffsetMinutes': 480,
      'kategori': [
        {'kode': 'RAMBU_SOLO', 'label': 'Rambu Solo'},
        {'kode': 'RAMBU_TUKA', 'label': 'Rambu Tuka'},
        {'kode': 'TANPA_KATEGORI', 'label': 'Belum ditentukan'},
      ],
      'total': {'total': 0, 'jumlahTransaksi': 0, 'perKategori': {}},
      'periode': const [],
    });
  }

  @override
  Future<LaporanModel> getLaporan({DateTime? dari, DateTime? sampai}) async {
    return LaporanModel.fromJson({
      'totalNominal': 25000,
      'jumlahLunas': 1,
      'jumlahPending': 0,
      'jumlahVoid': 0,
      'perJenis': {'BABI': 25000},
      'perMetode': {'TUNAI': 25000},
      'rekonsiliasi': {},
    });
  }

  @override
  Future<List<PestaModel>> getLaporanDaftarPesta({
    String? q,
    String? kategori,
  }) async {
    daftarPestaCalls++;
    if (offline) {
      throw ApiException(message: 'Laporan acara memerlukan koneksi internet.');
    }
    return const [];
  }

  @override
  Future<LaporanAcaraModel> getLaporanAcara(int pestaId) async {
    return LaporanAcaraModel.fromJson({
      'pesta': {
        'id': pestaId,
        'namaPesta': "Rambu Solo' Keluarga Rante",
        'tanggalAcara': '2026-12-10T02:00:00.000Z',
        'kategori': 'RAMBU_SOLO',
        'namaPemilik': 'Yohanes Rante',
        'alamat': 'Mengkendek',
        'noHp': '0812',
        'kecamatan': 'Mengkendek',
        'lembang': 'Rinding',
        'noSuratIzin': '001/LJI/XII/2026',
      },
      'ringkasan': {
        'totalNominal': 25000,
        'jumlahLunas': 1,
        'jumlahPending': 1,
        'jumlahVoid': 1,
        'perJenis': {
          'BABI': {'total': 25000, 'jumlah': 1},
        },
        'perMetode': {
          'TUNAI': {'total': 25000, 'jumlah': 1},
        },
        'perPetugas': [
          {
            'petugasId': 8,
            'nama': 'Petugas Pemungut',
            'email': 'petugas@pajaktoraja.local',
            'total': 25000,
            'jumlah': 1,
          },
        ],
      },
      'transaksi': [
        {
          'id': 1,
          'kodeStruk': 'TRX-20261210-A001',
          'jenisHewan': 'BABI',
          'nominal': 25000,
          'metode': 'TUNAI',
          'status': 'LUNAS',
          'paidAt': '2026-12-10T03:00:00.000Z',
          'createdAt': '2026-12-10T02:30:00.000Z',
          'petugasId': 8,
          'petugasNama': 'Petugas Pemungut',
          'petugasEmail': 'petugas@pajaktoraja.local',
        },
        {
          'id': 2,
          'kodeStruk': 'TRX-20261210-A002',
          'jenisHewan': 'KERBAU',
          'nominal': 50000,
          'metode': 'QRIS',
          'status': 'PENDING',
          'createdAt': '2026-12-10T04:00:00.000Z',
          'petugasId': 8,
          'petugasNama': 'Petugas Pemungut',
          'petugasEmail': 'petugas@pajaktoraja.local',
        },
        {
          'id': 3,
          'kodeStruk': 'TRX-20261210-A003',
          'jenisHewan': 'BABI',
          'nominal': 25000,
          'metode': 'TUNAI',
          'status': 'VOID',
          'voidReason': 'Salah input jenis hewan',
          'voidAt': '2026-12-10T04:15:00.000Z',
          'createdAt': '2026-12-10T04:10:00.000Z',
          'petugasId': 8,
          'petugasNama': 'Petugas Pemungut',
          'petugasEmail': 'petugas@pajaktoraja.local',
        },
      ],
      'riwayatKategori': const [],
    });
  }
}

Future<({ApiClient api, AppDatabase db, AuthBloc authBloc})> _setupDeps(
  WidgetTester tester,
) async {
  SharedPreferences.setMockInitialValues({});
  final storage = TokenStorage();
  await storage.init();
  final api = ApiClient(storage);
  final db = AppDatabase.instance;

  final authBloc = AuthBloc(
    authRepository: AuthRepository(api, db),
    userRepository: UserRepository(api, db),
    tokenStorage: storage,
    googleAuthService: GoogleAuthService(),
  );
  addTearDown(authBloc.close);
  authBloc.add(
    const AuthUserUpdated(
      UserModel(
        id: 1,
        email: 'admin@pajaktoraja.local',
        name: 'Admin Pajak',
        role: 'ADMIN',
      ),
    ),
  );
  return (api: api, db: db, authBloc: authBloc);
}

Widget _wrapWithProviders({
  required OperasionalRepository repo,
  required AuthBloc authBloc,
  required Widget home,
}) {
  return MultiRepositoryProvider(
    providers: [RepositoryProvider<OperasionalRepository>.value(value: repo)],
    child: BlocProvider<AuthBloc>.value(
      value: authBloc,
      child: MaterialApp(home: home),
    ),
  );
}

void main() {
  testWidgets(
    'LaporanPage menampilkan 4 tab dan pesan error offline pada sub-tab Per Acara',
    (tester) async {
      final deps = await _setupDeps(tester);
      final repo = _FakeOperasionalRepository(deps.api, deps.db, offline: true);

      await tester.pumpWidget(
        _wrapWithProviders(
          repo: repo,
          authBloc: deps.authBloc,
          home: const LaporanPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Per Kecamatan'), findsOneWidget);
      expect(find.text('Per Penyetor'), findsOneWidget);
      expect(find.text('Ringkasan'), findsOneWidget);
      expect(find.text('Bulanan & Acara'), findsOneWidget);
      expect(find.text("Rambu Solo' Keluarga Rante"), findsOneWidget);

      await tester.tap(find.text('Bulanan & Acara'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Per Acara'));
      await tester.pumpAndSettle();

      expect(
        find.text('Laporan acara memerlukan koneksi internet.'),
        findsOneWidget,
      );
      expect(find.text('Coba lagi'), findsOneWidget);

      final beforeRetry = repo.daftarPestaCalls;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(repo.daftarPestaCalls, greaterThan(beforeRetry));
    },
  );

  testWidgets(
    'LaporanAcaraDetailPage menampilkan ringkasan dan memisahkan transaksi lunas vs non-lunas',
    (tester) async {
      final deps = await _setupDeps(tester);
      final repo = _FakeOperasionalRepository(deps.api, deps.db);

      await tester.pumpWidget(
        _wrapWithProviders(
          repo: repo,
          authBloc: deps.authBloc,
          home: const LaporanAcaraDetailPage(
            pestaId: 7,
            judul: "Rambu Solo' Keluarga Rante",
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.text('Penerima petugas pajak'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('Penerima petugas pajak'), findsOneWidget);
      expect(
        find.text('Petugas Pemungut • petugas@pajaktoraja.local'),
        findsOneWidget,
      );
      expect(find.text('Rp 25.000 (1 trx)'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.text('Per jenis hewan (lunas)'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('Per jenis hewan (lunas)'), findsOneWidget);
      expect(find.text('BABI'), findsOneWidget);
      expect(find.text('Rp 25.000 (1 trx)'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.text('Per metode bayar (lunas)'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('Per metode bayar (lunas)'), findsOneWidget);
      expect(find.text('TUNAI'), findsOneWidget);

      // Ringkasan perJenis & perMetode menampilkan nominal benar (bukan Rp 0).
      expect(find.text('Rp 25.000 (1 trx)'), findsAtLeastNWidgets(1));
      expect(find.text('Rp 0'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Transaksi lunas (1)'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('Transaksi lunas (1)'), findsOneWidget);
      expect(find.text('TRX-20261210-A001 • BABI'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Menunggu & void — tidak masuk total (2)'),
        80,
        scrollable: scrollable,
      );
      expect(
        find.text('Menunggu & void — tidak masuk total (2)'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('TRX-20261210-A002 • KERBAU'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('TRX-20261210-A002 • KERBAU'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('TRX-20261210-A003 • BABI'),
        80,
        scrollable: scrollable,
      );
      expect(find.text('TRX-20261210-A003 • BABI'), findsOneWidget);
      expect(
        find.textContaining('Void: Salah input jenis hewan'),
        findsOneWidget,
      );
    },
  );
}
