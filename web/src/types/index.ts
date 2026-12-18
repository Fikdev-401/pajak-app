export type AllowedRole =
  | 'ADMIN_BAPENDA'
  | 'PIMPINAN_BAPENDA'
  | 'BKAD'
  | 'SEKDA'
  | 'BUPATI'
  | 'WAKIL_BUPATI'
  | 'ADMIN'
  | 'SUPER_ADMIN'
  | 'PIMPINAN';

export interface User {
  id: number;
  name: string | null;
  email: string;
  role: string;
  avatarUrl?: string | null;
}

export interface TarifPajak {
  id: number;
  jenisHewan: string;
  nominal: number;
  updatedAt?: string;
}

export interface PestaItem {
  id: number;
  namaPesta: string;
  tanggalAcara: string;
  kategori: string | null;
  namaPemilik: string | null;
  alamat: string | null;
  noHp?: string | null;
  kecamatan: string | null;
  lembang?: string | null;
  noSuratIzin?: string | null;
  catatan?: string | null;
}

export interface TransaksiItem {
  id: number;
  kodeStruk: string;
  pestaId: number;
  jenisHewan: string;
  nominal: number;
  biayaAdmin?: number | null;
  totalBayar?: number | null;
  metode: string;
  status: 'LUNAS' | 'PENDING' | 'VOID' | string;
  wajibPajakNama?: string | null;
  keterangan?: string | null;
  paidAt?: string | null;
  createdAt: string;
  pesta?: PestaItem | null;
}

export interface RekapKecamatanItem {
  no: number;
  pestaId: number;
  tanggal: string | null;
  namaPesta: string;
  kategori: string;
  kategoriLabel: string;
  kecamatan: string;
  jenisTangkeanSura: string;
  nilaiPajak: number;
  jumlahTransaksi: number;
  keterangan: string;
}

export interface RekapKecamatanResponse {
  kecamatanList: string[];
  selectedKecamatan: string | null;
  dari: string | null;
  sampai: string | null;
  tzOffsetMinutes: number;
  ringkasan: {
    rambuSoloPesta: number;
    rambuSoloNominal: number;
    rambuTukaPesta: number;
    rambuTukaNominal: number;
    kerbauCount: number;
    kerbauPesta: number;
    kerbauNominal: number;
    babiCount: number;
    babiPesta: number;
    babiNominal: number;
    totalPesta: number;
    totalPenerimaan: number;
  };
  items: RekapKecamatanItem[];
}

export interface RekapPenyetorItem {
  no: number;
  transaksiId: number;
  kodeStruk: string;
  tanggal: string | null;
  namaPenyetor: string;
  jenisTangkeanSura: string;
  tarifPajak: number;
  nilaiPajak: number;
  biayaAdmin: number;
  totalBayar: number;
  keterangan: string;
  namaPesta: string;
  kecamatan: string;
  lembang?: string;
  yangDituju?: string;
}

export interface RekapPenyetorResponse {
  kecamatanList: string[];
  selectedKecamatan: string | null;
  dari: string | null;
  sampai: string | null;
  tzOffsetMinutes: number;
  ringkasan: {
    kerbauCount: number;
    kerbauTarif: number;
    kerbauTotal: number;
    babiCount: number;
    babiTarif: number;
    babiTotal: number;
    totalTransaksi: number;
    totalPenerimaan: number;
    totalBiayaAdmin: number;
    totalBayarSemua: number;
  };
  items: RekapPenyetorItem[];
}
