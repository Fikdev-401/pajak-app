import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/formatters.dart';
import '../models/laporan_model.dart';
import '../models/pembayaran_model.dart';
import '../models/pesta_model.dart';
import '../models/petua_model.dart';
import '../models/tarif_model.dart';
import '../models/transaksi_model.dart';

/// Endpoint operasional pajak potong hewan.
class OperasionalRepository {
  OperasionalRepository(this._api);

  final ApiClient _api;

  Future<List<PestaModel>> getPesta({String? q}) async {
    final json = await _api.getJson(
      '/pesta',
      query: (q != null && q.trim().isNotEmpty) ? {'q': q.trim()} : null,
    );
    return _parseList(json).map(PestaModel.fromJson).toList();
  }

  Future<PestaModel> createPesta({
    required String namaPesta,
    required DateTime tanggalAcara,
    required String namaPemilik,
    required String nik,
    required String alamat,
    required String noHp,
    required String kecamatan,
    required String lembang,
    required String noSuratIzin,
    String? ditujukanUntuk,
    String? catatan,
    String? pemilikEmail,
  }) async {
    final json = await _api.postJson(
      '/pesta',
      body: {
        'namaPesta': namaPesta,
        'tanggalAcara': tanggalAcara.toUtc().toIso8601String(),
        'namaPemilik': namaPemilik,
        'nik': nik,
        'alamat': alamat,
        'noHp': noHp,
        'kecamatan': kecamatan,
        'lembang': lembang,
        'noSuratIzin': noSuratIzin,
        'ditujukanUntuk': ditujukanUntuk,
        'catatan': catatan,
        'pemilikEmail': pemilikEmail,
      },
    );
    return PestaModel.fromJson(_parseData(json));
  }

  Future<List<TransaksiModel>> getTransaksi({
    String? status,
    DateTime? dari,
    DateTime? sampai,
  }) async {
    final query = <String, dynamic>{
      if (status != null && status.isNotEmpty) 'status': status,
      if (dari != null) 'dari': dari.toUtc().toIso8601String(),
      if (sampai != null) 'sampai': sampai.toUtc().toIso8601String(),
    };
    final json = await _api.getJson(
      '/transaksi',
      query: query.isEmpty ? null : query,
    );
    return _parseList(json).map(TransaksiModel.fromJson).toList();
  }

  Future<TransaksiModel> createTransaksi({
    required int pestaId,
    required String jenisHewan,
    required String metode,
  }) async {
    final json = await _api.postJson(
      '/transaksi',
      body: {'pestaId': pestaId, 'jenisHewan': jenisHewan, 'metode': metode},
    );
    return TransaksiModel.fromJson(_parseData(json));
  }

  Future<TransaksiModel> getTransaksiByKode(String kode) async {
    final json = await _api.getJson('/transaksi/$kode');
    return TransaksiModel.fromJson(_parseData(json));
  }

  Future<PembayaranModel> createPembayaranTransaksi(
    int transaksiId, {
    String paymentMethod = 'QRIS',
  }) async {
    final json = await _api.postJson(
      '/payments/qrisgate/transaksi',
      body: {'transaksiId': transaksiId, 'paymentMethod': paymentMethod},
    );
    return PembayaranModel.fromJson(_parseData(json));
  }

  Future<PembayaranModel> getPembayaran(String externalOrderId) async {
    final json = await _api.getJson(
      '/payments/qrisgate/${Uri.encodeComponent(externalOrderId)}',
    );
    return PembayaranModel.fromJson(_parseData(json));
  }

  Future<void> voidTransaksi(int id, String reason) async {
    await _api.postJson('/transaksi/$id/void', body: {'reason': reason});
  }

  Future<List<TarifModel>> getTarif() async {
    final json = await _api.getJson('/tarif');
    return _parseList(json).map(TarifModel.fromJson).toList();
  }

  Future<void> saveTarif(String jenisHewan, int nominal) async {
    await _api.putJson('/tarif/$jenisHewan', body: {'nominal': nominal});
  }

  Future<List<PetuaModel>> getPetua() async {
    final json = await _api.getJson('/petua');
    return _parseList(json).map(PetuaModel.fromJson).toList();
  }

  Future<PetuaModel> createPetua({
    required String namaPesta,
    required DateTime tanggalAcara,
    required String jenis,
    required String namaPemberi,
    required String ditujukanKepada,
    int? nominal,
    String? jenisHewan,
    int? jumlahHewan,
    String? catatan,
  }) async {
    final json = await _api.postJson(
      '/petua',
      body: {
        'namaPesta': namaPesta,
        'tanggalAcara': tanggalAcara.toUtc().toIso8601String(),
        'jenis': jenis,
        'namaPemberi': namaPemberi,
        'ditujukanKepada': ditujukanKepada,
        'nominal': nominal,
        'jenisHewan': jenisHewan,
        'jumlahHewan': jumlahHewan,
        'catatan': catatan,
      },
    );
    return PetuaModel.fromJson(_parseData(json));
  }

  Future<LaporanModel> getLaporan({DateTime? dari, DateTime? sampai}) async {
    final json = await _api.getJson(
      '/laporan/ringkasan',
      query: {
        if (dari != null) 'dari': '${formatIsoDate(dari)}T00:00:00',
        if (sampai != null) 'sampai': '${formatIsoDate(sampai)}T23:59:59',
      },
    );
    return LaporanModel.fromJson(_parseData(json));
  }

  Future<Map<String, dynamic>> verifikasi(String kode) async {
    final json = await _api.getJson('/public/verifikasi/$kode');
    return _parseData(json);
  }

  List<Map<String, dynamic>> _parseList(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _parseData(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map) {
      throw ApiException(
        message: 'Data tidak ditemukan pada respons server.',
        statusCode: 500,
      );
    }
    return Map<String, dynamic>.from(data);
  }
}
