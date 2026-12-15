class PestaModel {
  const PestaModel({
    required this.id,
    required this.namaPesta,
    required this.tanggalAcara,
    this.tanggalSelesai,
    required this.namaPemilik,
    required this.nik,
    required this.alamat,
    this.alamatPesta,
    required this.noHp,
    required this.kecamatan,
    required this.lembang,
    required this.noSuratIzin,
    this.ditujukanUntuk,
    this.catatan,
    this.jumlahTransaksi = 0,
    this.serverId,
    this.pemilikUserId,
    this.pemilikEmail,
    this.pemilikNama,
    this.kategori,
  });

  /// ID di server. Null jika pesta masih dibuat offline dan belum tersinkron.
  final int? serverId;
  final int id;
  final String namaPesta;
  final DateTime? tanggalAcara;
  final DateTime? tanggalSelesai;
  final String namaPemilik;
  final String nik;
  final String alamat;
  final String? alamatPesta;
  final String noHp;
  final String kecamatan;
  final String lembang;
  final String noSuratIzin;
  final String? ditujukanUntuk;
  final String? catatan;
  final int jumlahTransaksi;

  /// Akun warga yang ditautkan sebagai pemilik pesta (bila ada).
  final int? pemilikUserId;
  final String? pemilikEmail;
  final String? pemilikNama;

  /// `RAMBU_SOLO`, `RAMBU_TUKA`, atau null untuk data lama.
  final String? kategori;

  static const kategoriRambuSolo = 'RAMBU_SOLO';
  static const kategoriRambuTuka = 'RAMBU_TUKA';

  static const daftarKategori = <String, String>{
    kategoriRambuSolo: 'Rambu Solo',
    kategoriRambuTuka: 'Rambu Tuka',
  };

  String get kategoriLabel => daftarKategori[kategori] ?? 'Belum ditentukan';

  String get alamatPestaTampil =>
      (alamatPesta?.trim().isNotEmpty == true) ? alamatPesta!.trim() : alamat;

  factory PestaModel.fromJson(Map<String, dynamic> json) {
    final count = json['_count'];
    final pemilik = json['pemilik'];
    final pemilikMap = pemilik is Map
        ? Map<String, dynamic>.from(pemilik)
        : null;
    return PestaModel(
      id: _asInt(json['id']) ?? 0,
      serverId: json.containsKey('serverId')
          ? _asInt(json['serverId'])
          : _asInt(json['id']),
      pemilikUserId: _asInt(json['pemilikUserId']) ?? _asInt(pemilikMap?['id']),
      pemilikEmail:
          _asString(pemilikMap?['email']) ?? _asString(json['pemilikEmail']),
      pemilikNama:
          _asString(pemilikMap?['name']) ?? _asString(json['pemilikNama']),
      kategori: _asString(json['kategori']),
      namaPesta: json['namaPesta'] as String? ?? '',
      tanggalAcara: DateTime.tryParse(json['tanggalAcara']?.toString() ?? ''),
      tanggalSelesai: DateTime.tryParse(
        json['tanggalSelesai']?.toString() ?? '',
      ),
      namaPemilik: json['namaPemilik'] as String? ?? '',
      nik: json['nik'] as String? ?? '',
      alamat: json['alamat'] as String? ?? '',
      alamatPesta: _asString(json['alamatPesta']),
      noHp: json['noHp'] as String? ?? '',
      kecamatan: json['kecamatan'] as String? ?? '',
      lembang: json['lembang'] as String? ?? '',
      noSuratIzin: json['noSuratIzin'] as String? ?? '',
      ditujukanUntuk: json['ditujukanUntuk'] as String?,
      catatan: json['catatan'] as String?,
      jumlahTransaksi: count is Map ? (_asInt(count['transaksi']) ?? 0) : 0,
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
