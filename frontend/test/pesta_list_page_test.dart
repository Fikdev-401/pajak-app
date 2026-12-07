import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pajak_toraja/core/network/api_client.dart';
import 'package:pajak_toraja/core/storage/token_storage.dart';
import 'package:pajak_toraja/data/local/app_database.dart';
import 'package:pajak_toraja/data/models/pesta_model.dart';
import 'package:pajak_toraja/data/models/user_model.dart';
import 'package:pajak_toraja/data/repositories/auth_repository.dart';
import 'package:pajak_toraja/data/repositories/operasional_repository.dart';
import 'package:pajak_toraja/data/repositories/user_repository.dart';
import 'package:pajak_toraja/features/auth/bloc/auth_bloc.dart';
import 'package:pajak_toraja/features/auth/bloc/auth_state.dart';
import 'package:pajak_toraja/features/auth/services/google_auth_service.dart';
import 'package:pajak_toraja/features/operasional/presentation/pesta_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOperasionalRepository extends OperasionalRepository {
  _FakeOperasionalRepository(super.api, super.db);

  @override
  Future<List<PestaModel>> getPesta({String? q}) async {
    return [
      PestaModel(
        id: 1,
        namaPesta: 'Rambu Solo Keluarga Rante',
        tanggalAcara: DateTime(2026, 12, 10),
        namaPemilik: 'Yohanes Rante',
        nik: '7301010101010001',
        alamat: 'Lembang Rinding',
        noHp: '081234567801',
        kecamatan: 'Mengkendek',
        lembang: 'Rinding',
        noSuratIzin: '001/LJI/XII/2026',
      ),
    ];
  }
}

void main() {
  testWidgets('membuka detail pesta tidak melempar assertion', (tester) async {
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
          id: 9,
          email: 'user@pajaktoraja.local',
          name: 'User Demo',
          role: 'CUSTOMER',
        ),
      ),
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<OperasionalRepository>.value(
            value: _FakeOperasionalRepository(api, db),
          ),
        ],
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: const MaterialApp(home: Scaffold(body: PestaListPage())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rambu Solo Keluarga Rante'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Surat izin'), findsOneWidget);
    expect(find.text('001/LJI/XII/2026'), findsOneWidget);
  });
}
