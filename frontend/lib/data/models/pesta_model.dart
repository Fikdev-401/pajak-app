class PestaModel {
  const PestaModel({
    required this.id,
    required this.namaPesta,
    required this.tanggalAcara,
    required this.namaPemilik,
    required this.nik,
    required this.alamat,
    required this.noHp,
    required this.kecamatan,
    required this.lembang,
    required this.noSuratIzin,
    this.ditujukanUntuk,
    this.catatan,
    this.jumlahTransaksi = 0,
  });

  final int id;
  final String namaPesta;
  final DateTime? tanggalAcara;
  final String namaPemilik;
  final String nik;
  final String alamat;
  final String noHp;
  final String kecamatan;
  final String lembang;
  final String noSuratIzin;
  final String? ditujukanUntuk;
  final String? catatan;
  final int jumlahTransaksi;

  factory PestaModel.fromJson(Map<String, dynamic> json) {
    final count = json['_count'];
    return PestaModel(
      id: _asInt(json['id']) ?? 0,
      namaPesta: json['namaPesta'] as String? ?? '',
      tanggalAcara: DateTime.tryParse(json['tanggalAcara']?.toString() ?? ''),
      namaPemilik: json['namaPemilik'] as String? ?? '',
      nik: json['nik'] as String? ?? '',
      alamat: json['alamat'] as String? ?? '',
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
