import 'pembayaran_model.dart';

class TransaksiModel {
  const TransaksiModel({
    required this.id,
    required this.kodeStruk,
    required this.pestaId,
    required this.jenisHewan,
    required this.nominal,
    required this.metode,
    required this.status,
    this.paidAt,
    this.createdAt,
    this.voidReason,
    this.namaPesta,
    this.namaPemilik,
    this.kecamatan,
    this.lembang,
    this.pembayaran,
    this.wajibPajakNama,
    this.wajibPajakAlamat,
    this.wajibPajakHp,
    this.yangDituju,
    this.untukKeperluan,
    this.keterangan,
    this.biayaAdmin = 0,
    this.totalBayar,
    this.petugasNama,
    this.pestaKategori,
    this.pestaAlamat,
    this.pestaAlamatPesta,
    this.pestaDitujukanUntuk,
    this.tanggalAcara,
  });

  final int id;
  final String kodeStruk;
  final int pestaId;
  final String jenisHewan;
  final int nominal;
  final String metode;
  final String status;
  final DateTime? paidAt;
  final DateTime? createdAt;
  final String? voidReason;
  final String? namaPesta;
  final String? namaPemilik;
  final String? kecamatan;
  final String? lembang;

  /// Sesi pembayaran QRISGate terakhir untuk transaksi ini (bila ada).
  final PembayaranModel? pembayaran;

  final String? wajibPajakNama;
  final String? wajibPajakAlamat;
  final String? wajibPajakHp;
  final String? yangDituju;
  final String? untukKeperluan;
  final String? keterangan;
  final int biayaAdmin;
  final int? totalBayar;
  final String? petugasNama;
  final String? pestaKategori;
  final String? pestaAlamat;
  final String? pestaAlamatPesta;
  final String? pestaDitujukanUntuk;
  final DateTime? tanggalAcara;

  bool get isLunas => status == 'LUNAS';
  bool get isVoid => status == 'VOID';

  int get totalBayarEffective => totalBayar ?? (nominal + biayaAdmin);

  String get namaWajibPajakTampil => (wajibPajakNama?.trim().isNotEmpty == true)
      ? wajibPajakNama!.trim()
      : (namaPemilik?.trim().isNotEmpty == true ? namaPemilik!.trim() : '-');

  String get alamatWajibPajakTampil =>
      (wajibPajakAlamat?.trim().isNotEmpty == true)
      ? wajibPajakAlamat!.trim()
      : (pestaAlamat?.trim().isNotEmpty == true
            ? pestaAlamat!.trim()
            : lokasiLengkap);

  String get lokasiLengkap {
    final alamatUtama =
        (pestaAlamatPesta != null && pestaAlamatPesta!.trim().isNotEmpty)
        ? pestaAlamatPesta!.trim()
        : (pestaAlamat != null && pestaAlamat!.trim().isNotEmpty
              ? pestaAlamat!.trim()
              : null);
    final lowerUtama = alamatUtama?.toLowerCase() ?? '';
    final lembangClean = lembang?.trim();
    final kecamatanClean = kecamatan?.trim();

    final parts = <String>[
      ?alamatUtama,
      if (lembangClean != null &&
          lembangClean.isNotEmpty &&
          !lowerUtama.contains(lembangClean.toLowerCase()))
        lembangClean,
      if (kecamatanClean != null &&
          kecamatanClean.isNotEmpty &&
          !lowerUtama.contains(kecamatanClean.toLowerCase()) &&
          (lembangClean == null ||
              !lembangClean.toLowerCase().contains(
                kecamatanClean.toLowerCase(),
              )))
        kecamatanClean,
    ];
    if (parts.isEmpty) return '-';
    final hasKab = parts.any(
      (part) => part.toLowerCase().contains('tana toraja'),
    );
    if (!hasKab) parts.add('Kab. Tana Toraja');
    return parts.join(', ');
  }

  String get jenisTangkeanLabel => jenisHewan.toUpperCase() == 'KERBAU'
      ? 'Kerbau'
      : (jenisHewan.toUpperCase() == 'BABI' ? 'Babi' : jenisHewan);

  String get yangDitujuTampil => (yangDituju?.trim().isNotEmpty == true)
      ? yangDituju!.trim()
      : (pestaDitujukanUntuk?.trim().isNotEmpty == true
            ? pestaDitujukanUntuk!.trim()
            : '-');

  factory TransaksiModel.fromJson(Map<String, dynamic> json) {
    final pesta = json['pesta'];
    Map<String, dynamic>? pestaMap;
    if (pesta is Map) pestaMap = Map<String, dynamic>.from(pesta);

    final petugas = json['petugas'];
    Map<String, dynamic>? petugasMap;
    if (petugas is Map) petugasMap = Map<String, dynamic>.from(petugas);

    final pembayaran = json['pembayaran'];
    PembayaranModel? pembayaranModel;
    if (pembayaran is Map) {
      pembayaranModel = PembayaranModel.fromJson(
        Map<String, dynamic>.from(pembayaran),
      );
    }

    return TransaksiModel(
      id: _asInt(json['id']) ?? 0,
      kodeStruk: json['kodeStruk'] as String? ?? '',
      pestaId: _asInt(json['pestaId']) ?? 0,
      jenisHewan: json['jenisHewan'] as String? ?? '',
      nominal: _asInt(json['nominal']) ?? 0,
      metode: json['metode'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      voidReason: json['voidReason'] as String?,
      namaPesta:
          pestaMap?['namaPesta'] as String? ?? json['namaPesta'] as String?,
      namaPemilik:
          pestaMap?['namaPemilik'] as String? ?? json['namaPemilik'] as String?,
      kecamatan:
          pestaMap?['kecamatan'] as String? ?? json['kecamatan'] as String?,
      lembang: pestaMap?['lembang'] as String? ?? json['lembang'] as String?,
      pembayaran: pembayaranModel,
      wajibPajakNama: _asString(json['wajibPajakNama']),
      wajibPajakAlamat: _asString(json['wajibPajakAlamat']),
      wajibPajakHp: _asString(json['wajibPajakHp']),
      yangDituju: _asString(json['yangDituju']),
      untukKeperluan: _asString(json['untukKeperluan']),
      keterangan: _asString(json['keterangan']),
      biayaAdmin: _asInt(json['biayaAdmin']) ?? 0,
      totalBayar: _asInt(json['totalBayar']),
      petugasNama:
          _asString(json['petugasNama']) ??
          _asString(petugasMap?['name']) ??
          _asString(petugasMap?['email']),
      pestaKategori:
          _asString(pestaMap?['kategori']) ?? _asString(json['pestaKategori']),
      pestaAlamat:
          _asString(pestaMap?['alamat']) ?? _asString(json['pestaAlamat']),
      pestaAlamatPesta: _asString(pestaMap?['alamatPesta']),
      pestaDitujukanUntuk:
          _asString(pestaMap?['ditujukanUntuk']) ??
          _asString(json['pestaDitujukanUntuk']),
      tanggalAcara: DateTime.tryParse(
        (pestaMap?['tanggalAcara'] ?? json['tanggalAcara'])?.toString() ?? '',
      ),
    );
  }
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
