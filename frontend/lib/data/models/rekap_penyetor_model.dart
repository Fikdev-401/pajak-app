/// Model rekapitulasi penerimaan pajak potong hewan per penyetor
/// (`/api/laporan/rekap/penyetor`).
class RekapPenyetorModel {
  const RekapPenyetorModel({
    this.dari,
    this.sampai,
    this.selectedKecamatan,
    this.ringkasan = const RingkasanPenyetorModel(),
    this.items = const [],
  });

  final DateTime? dari;
  final DateTime? sampai;
  final String? selectedKecamatan;
  final RingkasanPenyetorModel ringkasan;
  final List<ItemRekapPenyetorModel> items;

  factory RekapPenyetorModel.fromJson(Map<String, dynamic> json) {
    return RekapPenyetorModel(
      dari: _asDate(json['dari']),
      sampai: _asDate(json['sampai']),
      selectedKecamatan: _asString(
        json['selectedKecamatan'] ?? json['kecamatan'],
      ),
      ringkasan: RingkasanPenyetorModel.fromJson(json['ringkasan']),
      items: _list(json['items']).map(ItemRekapPenyetorModel.fromJson).toList(),
    );
  }
}

class RingkasanPenyetorModel {
  const RingkasanPenyetorModel({
    this.kerbauCount = 0,
    this.kerbauTarif = 0,
    this.kerbauTotal = 0,
    this.babiCount = 0,
    this.babiTarif = 0,
    this.babiTotal = 0,
    this.totalTransaksi = 0,
    this.totalPenerimaan = 0,
    this.totalBiayaAdmin = 0,
    this.totalBayarSemua = 0,
  });

  final int kerbauCount;
  final int kerbauTarif;
  final int kerbauTotal;
  final int babiCount;
  final int babiTarif;
  final int babiTotal;
  final int totalTransaksi;
  final int totalPenerimaan;
  final int totalBiayaAdmin;
  final int totalBayarSemua;

  factory RingkasanPenyetorModel.fromJson(dynamic value) {
    if (value is! Map) return const RingkasanPenyetorModel();
    final json = Map<String, dynamic>.from(value);
    final kerbau = _asMap(json['kerbau']);
    final babi = _asMap(json['babi']);

    final totalPenerimaan =
        _asInt(json['totalPenerimaan']) ?? _asInt(json['totalNominal']) ?? 0;
    final totalBiayaAdmin = _asInt(json['totalBiayaAdmin']) ?? 0;

    return RingkasanPenyetorModel(
      kerbauCount:
          _asInt(json['kerbauCount']) ??
          _asInt(kerbau?['count']) ??
          _asInt(kerbau?['jumlah']) ??
          0,
      kerbauTarif: _asInt(json['kerbauTarif']) ?? _asInt(kerbau?['tarif']) ?? 0,
      kerbauTotal:
          _asInt(json['kerbauTotal']) ??
          _asInt(kerbau?['total']) ??
          _asInt(kerbau?['nominal']) ??
          0,
      babiCount:
          _asInt(json['babiCount']) ??
          _asInt(babi?['count']) ??
          _asInt(babi?['jumlah']) ??
          0,
      babiTarif: _asInt(json['babiTarif']) ?? _asInt(babi?['tarif']) ?? 0,
      babiTotal:
          _asInt(json['babiTotal']) ??
          _asInt(babi?['total']) ??
          _asInt(babi?['nominal']) ??
          0,
      totalTransaksi: _asInt(json['totalTransaksi']) ?? 0,
      totalPenerimaan: totalPenerimaan,
      totalBiayaAdmin: totalBiayaAdmin,
      totalBayarSemua:
          _asInt(json['totalBayarSemua']) ??
          (totalPenerimaan + totalBiayaAdmin),
    );
  }
}

class ItemRekapPenyetorModel {
  const ItemRekapPenyetorModel({
    this.no = 0,
    this.transaksiId = 0,
    this.kodeStruk = '',
    this.tanggal,
    this.namaPenyetor = '-',
    this.jenisTangkeanSura = '-',
    this.tarifPajak = 0,
    this.nilaiPajak = 0,
    this.biayaAdmin = 0,
    this.totalBayar = 0,
    this.keterangan = '',
    this.namaPesta = '',
    this.kecamatan = '',
  });

  final int no;
  final int transaksiId;
  final String kodeStruk;
  final DateTime? tanggal;
  final String namaPenyetor;
  final String jenisTangkeanSura;
  final int tarifPajak;
  final int nilaiPajak;
  final int biayaAdmin;
  final int totalBayar;
  final String keterangan;
  final String namaPesta;
  final String kecamatan;

  factory ItemRekapPenyetorModel.fromJson(Map<String, dynamic> json) {
    final nilaiPajak =
        _asInt(json['nilaiPajak']) ?? _asInt(json['nominal']) ?? 0;
    final biayaAdmin = _asInt(json['biayaAdmin']) ?? 0;

    return ItemRekapPenyetorModel(
      no: _asInt(json['no']) ?? 0,
      transaksiId: _asInt(json['transaksiId'] ?? json['id']) ?? 0,
      kodeStruk: (json['kodeStruk'] ?? '').toString(),
      tanggal: _asDate(json['tanggal'] ?? json['paidAt'] ?? json['createdAt']),
      namaPenyetor:
          _asString(json['namaPenyetor'] ?? json['wajibPajakNama']) ?? '-',
      jenisTangkeanSura:
          (json['jenisTangkeanSura'] ?? json['jenisHewan'] ?? '-').toString(),
      tarifPajak: _asInt(json['tarifPajak']) ?? nilaiPajak,
      nilaiPajak: nilaiPajak,
      biayaAdmin: biayaAdmin,
      totalBayar: _asInt(json['totalBayar']) ?? (nilaiPajak + biayaAdmin),
      keterangan: (json['keterangan'] ?? '').toString(),
      namaPesta: (json['namaPesta'] ?? '').toString(),
      kecamatan: (json['kecamatan'] ?? '').toString(),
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

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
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
