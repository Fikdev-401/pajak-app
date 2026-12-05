class LaporanModel {
  const LaporanModel({
    required this.totalNominal,
    required this.jumlahLunas,
    required this.jumlahPending,
    required this.jumlahVoid,
    required this.perJenis,
    required this.perMetode,
    this.rekonsiliasi = const RekonsiliasiModel(),
  });

  final int totalNominal;
  final int jumlahLunas;
  final int jumlahPending;
  final int jumlahVoid;
  final Map<String, int> perJenis;
  final Map<String, int> perMetode;
  final RekonsiliasiModel rekonsiliasi;

  factory LaporanModel.fromJson(Map<String, dynamic> json) {
    return LaporanModel(
      totalNominal: _asInt(json['totalNominal']) ?? 0,
      jumlahLunas: _asInt(json['jumlahLunas']) ?? 0,
      jumlahPending: _asInt(json['jumlahPending']) ?? 0,
      jumlahVoid: _asInt(json['jumlahVoid']) ?? 0,
      perJenis: _asIntMap(json['perJenis']),
      perMetode: _asIntMap(json['perMetode']),
      rekonsiliasi: RekonsiliasiModel.fromJson(json['rekonsiliasi']),
    );
  }
}

/// Pemisahan kode unik QRISGate dari pajak resmi.
class RekonsiliasiModel {
  const RekonsiliasiModel({
    this.totalPajakGateway = 0,
    this.totalKodeUnik = 0,
    this.totalDiterimaGateway = 0,
    this.selisih = 0,
    this.kelebihanBayar = 0,
    this.jumlahPembayaranGateway = 0,
    this.jumlahLunasTanpaGateway = 0,
  });

  final int totalPajakGateway;
  final int totalKodeUnik;
  final int totalDiterimaGateway;
  final int selisih;
  final int kelebihanBayar;
  final int jumlahPembayaranGateway;
  final int jumlahLunasTanpaGateway;

  factory RekonsiliasiModel.fromJson(dynamic value) {
    if (value is! Map) return const RekonsiliasiModel();
    final json = Map<String, dynamic>.from(value);
    return RekonsiliasiModel(
      totalPajakGateway: _asInt(json['totalPajakGateway']) ?? 0,
      totalKodeUnik: _asInt(json['totalKodeUnik']) ?? 0,
      totalDiterimaGateway: _asInt(json['totalDiterimaGateway']) ?? 0,
      selisih: _asInt(json['selisih']) ?? 0,
      kelebihanBayar: _asInt(json['kelebihanBayar']) ?? 0,
      jumlahPembayaranGateway: _asInt(json['jumlahPembayaranGateway']) ?? 0,
      jumlahLunasTanpaGateway: _asInt(json['jumlahLunasTanpaGateway']) ?? 0,
    );
  }
}

Map<String, int> _asIntMap(dynamic value) {
  if (value is! Map) return const {};
  return value.map(
    (key, item) => MapEntry(key.toString(), _asInt(item) ?? 0),
  );
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
