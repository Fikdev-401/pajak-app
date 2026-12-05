class PetuaModel {
  const PetuaModel({
    required this.id,
    required this.namaPesta,
    required this.tanggalAcara,
    required this.jenis,
    required this.namaPemberi,
    required this.ditujukanKepada,
    this.nominal,
    this.jenisHewan,
    this.jumlahHewan,
    this.catatan,
  });

  final int id;
  final String namaPesta;
  final DateTime? tanggalAcara;
  final String jenis;
  final String namaPemberi;
  final String ditujukanKepada;
  final int? nominal;
  final String? jenisHewan;
  final int? jumlahHewan;
  final String? catatan;

  bool get isUang => jenis == 'UANG';

  String get ringkasan => isUang
      ? 'Uang'
      : '${jumlahHewan ?? 1} ${(jenisHewan ?? '').toLowerCase()}';

  factory PetuaModel.fromJson(Map<String, dynamic> json) {
    return PetuaModel(
      id: _asInt(json['id']) ?? 0,
      namaPesta: json['namaPesta'] as String? ?? '',
      tanggalAcara: DateTime.tryParse(json['tanggalAcara']?.toString() ?? ''),
      jenis: json['jenis'] as String? ?? 'UANG',
      namaPemberi: json['namaPemberi'] as String? ?? '',
      ditujukanKepada: json['ditujukanKepada'] as String? ?? '',
      nominal: _asInt(json['nominal']),
      jenisHewan: json['jenisHewan'] as String?,
      jumlahHewan: _asInt(json['jumlahHewan']),
      catatan: json['catatan'] as String?,
    );
  }
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
