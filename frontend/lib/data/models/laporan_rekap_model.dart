class LaporanRekapModel {
  const LaporanRekapModel({
    required this.mode,
    required this.periode,
    required this.total,
    this.dari,
    this.sampai,
    this.tzOffsetMinutes = 0,
    this.kategori = const [],
  });

  final String mode;
  final DateTime? dari;
  final DateTime? sampai;
  final int tzOffsetMinutes;
  final List<KategoriLaporanModel> kategori;
  final TotalRekapModel total;
  final List<PeriodeRekapModel> periode;

  factory LaporanRekapModel.fromJson(Map<String, dynamic> json) {
    return LaporanRekapModel(
      mode: (json['mode'] ?? 'bulan').toString(),
      dari: _asDate(json['dari']),
      sampai: _asDate(json['sampai']),
      tzOffsetMinutes: _asInt(json['tzOffsetMinutes']) ?? 0,
      kategori: _list(
        json['kategori'],
      ).map(KategoriLaporanModel.fromJson).toList(),
      total: TotalRekapModel.fromJson(json['total']),
      periode: _list(json['periode']).map(PeriodeRekapModel.fromJson).toList(),
    );
  }
}

class KategoriLaporanModel {
  const KategoriLaporanModel({required this.kode, required this.label});

  final String kode;
  final String label;

  factory KategoriLaporanModel.fromJson(Map<String, dynamic> json) {
    return KategoriLaporanModel(
      kode: (json['kode'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }
}

class TotalRekapModel {
  const TotalRekapModel({
    this.total = 0,
    this.jumlahTransaksi = 0,
    this.perKategori = const {},
  });

  final int total;
  final int jumlahTransaksi;
  final Map<String, KategoriTotalModel> perKategori;

  factory TotalRekapModel.fromJson(dynamic value) {
    if (value is! Map) return const TotalRekapModel();
    final json = Map<String, dynamic>.from(value);
    return TotalRekapModel(
      total: _asInt(json['total']) ?? 0,
      jumlahTransaksi: _asInt(json['jumlahTransaksi']) ?? 0,
      perKategori: _asKategoriMap(json['perKategori']),
    );
  }

  KategoriTotalModel untuk(String kode) =>
      perKategori[kode] ?? const KategoriTotalModel();
}

class PeriodeRekapModel {
  const PeriodeRekapModel({
    required this.key,
    required this.label,
    this.total = 0,
    this.jumlahTransaksi = 0,
    this.perKategori = const {},
  });

  final String key;
  final String label;
  final int total;
  final int jumlahTransaksi;
  final Map<String, KategoriTotalModel> perKategori;

  factory PeriodeRekapModel.fromJson(Map<String, dynamic> json) {
    return PeriodeRekapModel(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      total: _asInt(json['total']) ?? 0,
      jumlahTransaksi: _asInt(json['jumlahTransaksi']) ?? 0,
      perKategori: _asKategoriMap(json['perKategori']),
    );
  }

  KategoriTotalModel untuk(String kode) =>
      perKategori[kode] ?? const KategoriTotalModel();
}

class KategoriTotalModel {
  const KategoriTotalModel({this.total = 0, this.jumlah = 0});

  final int total;
  final int jumlah;

  factory KategoriTotalModel.fromJson(dynamic value) {
    if (value is! Map) return const KategoriTotalModel();
    final json = Map<String, dynamic>.from(value);
    return KategoriTotalModel(
      total: _asInt(json['total']) ?? 0,
      jumlah: _asInt(json['jumlah']) ?? 0,
    );
  }
}

/// Hasil drill-down: daftar acara pada satu periode.
class RekapAcaraModel {
  const RekapAcaraModel({
    required this.periode,
    required this.label,
    required this.acara,
    this.mode = 'bulan',
    this.kategori,
    this.total = 0,
  });

  final String mode;
  final String periode;
  final String label;
  final String? kategori;
  final int total;
  final List<AcaraRekapModel> acara;

  factory RekapAcaraModel.fromJson(Map<String, dynamic> json) {
    return RekapAcaraModel(
      mode: (json['mode'] ?? 'bulan').toString(),
      periode: (json['periode'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      kategori: _asString(json['kategori']),
      total: _asInt(json['total']) ?? 0,
      acara: _list(json['acara']).map(AcaraRekapModel.fromJson).toList(),
    );
  }
}

class AcaraRekapModel {
  const AcaraRekapModel({
    required this.pestaId,
    required this.namaPesta,
    required this.total,
    this.tanggalAcara,
    this.kategori = 'TANPA_KATEGORI',
    this.kategoriLabel = 'Belum ditentukan',
    this.kecamatan,
    this.namaPemilik,
    this.jumlahTransaksi = 0,
  });

  final int pestaId;
  final String namaPesta;
  final DateTime? tanggalAcara;
  final String kategori;
  final String kategoriLabel;
  final String? kecamatan;
  final String? namaPemilik;
  final int total;
  final int jumlahTransaksi;

  factory AcaraRekapModel.fromJson(Map<String, dynamic> json) {
    return AcaraRekapModel(
      pestaId: _asInt(json['pestaId']) ?? 0,
      namaPesta: (json['namaPesta'] ?? '').toString(),
      tanggalAcara: _asDate(json['tanggalAcara']),
      kategori: (json['kategori'] ?? 'TANPA_KATEGORI').toString(),
      kategoriLabel: (json['kategoriLabel'] ?? 'Belum ditentukan').toString(),
      kecamatan: _asString(json['kecamatan']),
      namaPemilik: _asString(json['namaPemilik']),
      total: _asInt(json['total']) ?? 0,
      jumlahTransaksi: _asInt(json['jumlahTransaksi']) ?? 0,
    );
  }
}

List<Map<String, dynamic>> _list(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

Map<String, KategoriTotalModel> _asKategoriMap(dynamic value) {
  if (value is! Map) return const {};
  return value.map(
    (key, item) => MapEntry(key.toString(), KategoriTotalModel.fromJson(item)),
  );
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

String? _asString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}
