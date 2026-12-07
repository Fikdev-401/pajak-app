import 'pesta_model.dart';

/// Detail pemasukan satu acara, termasuk petugas penerima per transaksi.
class LaporanAcaraModel {
  const LaporanAcaraModel({
    required this.pesta,
    required this.ringkasan,
    required this.transaksi,
    required this.riwayatKategori,
  });

  final PestaModel pesta;
  final RingkasanAcaraModel ringkasan;
  final List<TransaksiAcaraModel> transaksi;
  final List<RiwayatKategoriModel> riwayatKategori;

  factory LaporanAcaraModel.fromJson(Map<String, dynamic> json) {
    final pesta = json['pesta'];
    return LaporanAcaraModel(
      pesta: PestaModel.fromJson(
        pesta is Map ? Map<String, dynamic>.from(pesta) : const {},
      ),
      ringkasan: RingkasanAcaraModel.fromJson(json['ringkasan']),
      transaksi: _list(
        json['transaksi'],
      ).map(TransaksiAcaraModel.fromJson).toList(),
      riwayatKategori: _list(
        json['riwayatKategori'],
      ).map(RiwayatKategoriModel.fromJson).toList(),
    );
  }
}

class RingkasanKelompokModel {
  const RingkasanKelompokModel({this.total = 0, this.jumlah = 0});

  final int total;
  final int jumlah;

  factory RingkasanKelompokModel.fromJson(dynamic value) {
    if (value is num) {
      return RingkasanKelompokModel(total: value.toInt(), jumlah: 0);
    }
    if (value is Map) {
      final json = Map<String, dynamic>.from(value);
      return RingkasanKelompokModel(
        total: _asInt(json['total']) ?? 0,
        jumlah: _asInt(json['jumlah']) ?? 0,
      );
    }
    final parsed = _asInt(value);
    if (parsed != null) {
      return RingkasanKelompokModel(total: parsed, jumlah: 0);
    }
    return const RingkasanKelompokModel();
  }
}

class RingkasanAcaraModel {
  const RingkasanAcaraModel({
    this.totalNominal = 0,
    this.jumlahLunas = 0,
    this.jumlahPending = 0,
    this.jumlahVoid = 0,
    this.perJenis = const {},
    this.perMetode = const {},
    this.perPetugas = const [],
  });

  final int totalNominal;
  final int jumlahLunas;
  final int jumlahPending;
  final int jumlahVoid;
  final Map<String, RingkasanKelompokModel> perJenis;
  final Map<String, RingkasanKelompokModel> perMetode;
  final List<PetugasPenerimaModel> perPetugas;

  factory RingkasanAcaraModel.fromJson(dynamic value) {
    if (value is! Map) return const RingkasanAcaraModel();
    final json = Map<String, dynamic>.from(value);
    return RingkasanAcaraModel(
      totalNominal: _asInt(json['totalNominal']) ?? 0,
      jumlahLunas: _asInt(json['jumlahLunas']) ?? 0,
      jumlahPending: _asInt(json['jumlahPending']) ?? 0,
      jumlahVoid: _asInt(json['jumlahVoid']) ?? 0,
      perJenis: _asKelompokMap(json['perJenis']),
      perMetode: _asKelompokMap(json['perMetode']),
      perPetugas: _list(
        json['perPetugas'],
      ).map(PetugasPenerimaModel.fromJson).toList(),
    );
  }
}

class PetugasPenerimaModel {
  const PetugasPenerimaModel({
    required this.petugasId,
    required this.nama,
    this.email,
    this.total = 0,
    this.jumlah = 0,
  });

  final int? petugasId;
  final String nama;
  final String? email;
  final int total;
  final int jumlah;

  factory PetugasPenerimaModel.fromJson(Map<String, dynamic> json) {
    return PetugasPenerimaModel(
      petugasId: _asInt(json['petugasId']),
      nama: (json['nama'] ?? json['petugasNama'] ?? 'Petugas').toString(),
      email: _asString(json['email'] ?? json['petugasEmail']),
      total: _asInt(json['total']) ?? 0,
      jumlah: _asInt(json['jumlah']) ?? 0,
    );
  }
}

class TransaksiAcaraModel {
  const TransaksiAcaraModel({
    required this.id,
    required this.kodeStruk,
    required this.jenisHewan,
    required this.nominal,
    required this.metode,
    required this.status,
    this.petugasId,
    this.petugasNama,
    this.petugasEmail,
    this.paidAt,
    this.createdAt,
    this.voidReason,
    this.voidAt,
  });

  final int id;
  final String kodeStruk;
  final String jenisHewan;
  final int nominal;
  final String metode;
  final String status;
  final int? petugasId;
  final String? petugasNama;
  final String? petugasEmail;
  final DateTime? paidAt;
  final DateTime? createdAt;
  final String? voidReason;
  final DateTime? voidAt;

  bool get lunas => status == 'LUNAS';

  DateTime? get waktu => paidAt ?? createdAt;

  factory TransaksiAcaraModel.fromJson(Map<String, dynamic> json) {
    return TransaksiAcaraModel(
      id: _asInt(json['id']) ?? 0,
      kodeStruk: (json['kodeStruk'] ?? '').toString(),
      jenisHewan: (json['jenisHewan'] ?? '').toString(),
      nominal: _asInt(json['nominal']) ?? 0,
      metode: (json['metode'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      petugasId: _asInt(json['petugasId']),
      petugasNama: _asString(json['petugasNama']),
      petugasEmail: _asString(json['petugasEmail']),
      paidAt: _asDate(json['paidAt']),
      createdAt: _asDate(json['createdAt']),
      voidReason: _asString(json['voidReason']),
      voidAt: _asDate(json['voidAt']),
    );
  }
}

class RiwayatKategoriModel {
  const RiwayatKategoriModel({
    required this.dari,
    required this.ke,
    this.pada,
    this.olehNama,
  });

  final String dari;
  final String ke;
  final DateTime? pada;
  final String? olehNama;

  factory RiwayatKategoriModel.fromJson(Map<String, dynamic> json) {
    final oleh = json['oleh'];
    final olehMap = oleh is Map ? Map<String, dynamic>.from(oleh) : null;
    return RiwayatKategoriModel(
      dari: (json['dari'] ?? '').toString(),
      ke: (json['ke'] ?? '').toString(),
      pada: _asDate(json['pada']),
      olehNama: _asString(olehMap?['nama']),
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

Map<String, RingkasanKelompokModel> _asKelompokMap(dynamic value) {
  if (value is! Map) return const {};
  return value.map(
    (key, item) =>
        MapEntry(key.toString(), RingkasanKelompokModel.fromJson(item)),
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
