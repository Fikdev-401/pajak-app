import 'pesta_model.dart';

/// Model rekapitulasi penerimaan pajak potong hewan per kecamatan
/// (`/api/laporan/rekap/kecamatan`).
class RekapKecamatanModel {
  const RekapKecamatanModel({
    this.kecamatanList = const [],
    this.selectedKecamatan,
    this.dari,
    this.sampai,
    this.ringkasan = const RingkasanKecamatanModel(),
    this.items = const [],
  });

  final List<String> kecamatanList;
  final String? selectedKecamatan;
  final DateTime? dari;
  final DateTime? sampai;
  final RingkasanKecamatanModel ringkasan;
  final List<ItemRekapKecamatanModel> items;

  factory RekapKecamatanModel.fromJson(Map<String, dynamic> json) {
    return RekapKecamatanModel(
      kecamatanList: _asStringList(json['kecamatanList']),
      selectedKecamatan: _asString(
        json['selectedKecamatan'] ?? json['kecamatan'],
      ),
      dari: _asDate(json['dari']),
      sampai: _asDate(json['sampai']),
      ringkasan: RingkasanKecamatanModel.fromJson(json['ringkasan']),
      items: _list(
        json['items'],
      ).map(ItemRekapKecamatanModel.fromJson).toList(),
    );
  }
}

class RingkasanKecamatanModel {
  const RingkasanKecamatanModel({
    this.rambuSoloPesta = 0,
    this.rambuSoloNominal = 0,
    this.rambuTukaPesta = 0,
    this.rambuTukaNominal = 0,
    this.kerbauPesta = 0,
    this.kerbauCount = 0,
    this.kerbauNominal = 0,
    this.babiPesta = 0,
    this.babiCount = 0,
    this.babiNominal = 0,
    this.totalPesta = 0,
    this.totalPenerimaan = 0,
  });

  final int rambuSoloPesta;
  final int rambuSoloNominal;
  final int rambuTukaPesta;
  final int rambuTukaNominal;
  final int kerbauPesta;
  final int kerbauCount;
  final int kerbauNominal;
  final int babiPesta;
  final int babiCount;
  final int babiNominal;
  final int totalPesta;
  final int totalPenerimaan;

  factory RingkasanKecamatanModel.fromJson(dynamic value) {
    if (value is! Map) return const RingkasanKecamatanModel();
    final json = Map<String, dynamic>.from(value);
    final rambuSolo = _asMap(json['rambuSolo']);
    final rambuTuka = _asMap(json['rambuTuka']);
    final kerbau = _asMap(json['kerbau']);
    final babi = _asMap(json['babi']);

    return RingkasanKecamatanModel(
      rambuSoloPesta:
          _asInt(json['rambuSoloPesta']) ?? _asInt(rambuSolo?['pesta']) ?? 0,
      rambuSoloNominal:
          _asInt(json['rambuSoloNominal']) ??
          _asInt(rambuSolo?['nominal']) ??
          0,
      rambuTukaPesta:
          _asInt(json['rambuTukaPesta']) ?? _asInt(rambuTuka?['pesta']) ?? 0,
      rambuTukaNominal:
          _asInt(json['rambuTukaNominal']) ??
          _asInt(rambuTuka?['nominal']) ??
          0,
      kerbauPesta: _asInt(json['kerbauPesta']) ?? _asInt(kerbau?['pesta']) ?? 0,
      kerbauCount:
          _asInt(json['kerbauCount']) ??
          _asInt(kerbau?['count']) ??
          _asInt(kerbau?['jumlah']) ??
          0,
      kerbauNominal:
          _asInt(json['kerbauNominal']) ?? _asInt(kerbau?['nominal']) ?? 0,
      babiPesta: _asInt(json['babiPesta']) ?? _asInt(babi?['pesta']) ?? 0,
      babiCount:
          _asInt(json['babiCount']) ??
          _asInt(babi?['count']) ??
          _asInt(babi?['jumlah']) ??
          0,
      babiNominal: _asInt(json['babiNominal']) ?? _asInt(babi?['nominal']) ?? 0,
      totalPesta: _asInt(json['totalPesta']) ?? 0,
      totalPenerimaan:
          _asInt(json['totalPenerimaan']) ?? _asInt(json['totalNominal']) ?? 0,
    );
  }
}

class ItemRekapKecamatanModel {
  const ItemRekapKecamatanModel({
    this.no = 0,
    this.pestaId = 0,
    this.tanggal,
    this.namaPesta = '',
    this.kategori,
    this.kategoriLabel = 'Belum ditentukan',
    this.kecamatan = '',
    this.jenisTangkeanSura = '-',
    this.nilaiPajak = 0,
    this.jumlahTransaksi = 0,
    this.keterangan = '',
  });

  final int no;
  final int pestaId;
  final DateTime? tanggal;
  final String namaPesta;
  final String? kategori;
  final String kategoriLabel;
  final String kecamatan;
  final String jenisTangkeanSura;
  final int nilaiPajak;
  final int jumlahTransaksi;
  final String keterangan;

  factory ItemRekapKecamatanModel.fromJson(Map<String, dynamic> json) {
    final kategori = _asString(json['kategori']);
    return ItemRekapKecamatanModel(
      no: _asInt(json['no']) ?? 0,
      pestaId: _asInt(json['pestaId']) ?? 0,
      tanggal: _asDate(json['tanggal'] ?? json['tanggalAcara']),
      namaPesta: (json['namaPesta'] ?? '').toString(),
      kategori: kategori,
      kategoriLabel:
          _asString(json['kategoriLabel']) ??
          PestaModel.daftarKategori[kategori] ??
          'Belum ditentukan',
      kecamatan: (json['kecamatan'] ?? '').toString(),
      jenisTangkeanSura:
          (json['jenisTangkeanSura'] ?? json['jenisHewan'] ?? '-').toString(),
      nilaiPajak: _asInt(json['nilaiPajak']) ?? _asInt(json['nominal']) ?? 0,
      jumlahTransaksi: _asInt(json['jumlahTransaksi']) ?? 0,
      keterangan: (json['keterangan'] ?? '').toString(),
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

List<String> _asStringList(dynamic value) {
  if (value is! List) return const [];
  return value
      .map((item) {
        if (item is Map) {
          return (item['kecamatan'] ?? item['nama'] ?? '').toString().trim();
        }
        return item?.toString().trim() ?? '';
      })
      .where((item) => item.isNotEmpty)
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
