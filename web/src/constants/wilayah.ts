export const KECAMATAN_TANA_TORAJA: string[] = [
  'Bittuang',
  'Bonggakaradeng',
  'Gandangbatu Sillanan',
  'Kurra',
  'Makale',
  'Makale Selatan',
  'Makale Utara',
  "Malimbong Balepe'",
  'Mappak',
  'Masanda',
  'Mengkendek',
  'Rano',
  'Rantetayo',
  'Rembon',
  'Saluputti',
  'Sangalla',
  'Sangalla Selatan',
  'Sangalla Utara',
  'Simbuang',
];

export const NAMA_BULAN: { value: number; label: string }[] = [
  { value: 1, label: 'Januari' },
  { value: 2, label: 'Februari' },
  { value: 3, label: 'Maret' },
  { value: 4, label: 'April' },
  { value: 5, label: 'Mei' },
  { value: 6, label: 'Juni' },
  { value: 7, label: 'Juli' },
  { value: 8, label: 'Agustus' },
  { value: 9, label: 'September' },
  { value: 10, label: 'Oktober' },
  { value: 11, label: 'November' },
  { value: 12, label: 'Desember' },
];

export const ALLOWED_WEB_ROLES = new Set([
  'ADMIN_BAPENDA',
  'PIMPINAN_BAPENDA',
  'BKAD',
  'SEKDA',
  'BUPATI',
  'WAKIL_BUPATI',
  'ADMIN',
  'SUPER_ADMIN',
  'PIMPINAN',
]);

export const ROLE_LABELS: Record<string, string> = {
  ADMIN_BAPENDA: 'Admin BAPENDA',
  PIMPINAN_BAPENDA: 'Pimpinan BAPENDA',
  BKAD: 'BKAD',
  SEKDA: 'Sekretaris Daerah',
  BUPATI: 'Bupati Tana Toraja',
  WAKIL_BUPATI: 'Wakil Bupati Tana Toraja',
  ADMIN: 'Administrator',
  SUPER_ADMIN: 'Super Admin',
  PIMPINAN: 'Pimpinan Daerah',
};

export function formatRupiah(nominal: number | null | undefined, withDash = true): string {
  const num = Number(nominal) || 0;
  const formatted = new Intl.NumberFormat('id-ID').format(Math.round(num));
  return withDash ? `Rp ${formatted},-` : `Rp ${formatted}`;
}

export function formatTanggalId(dateStr: string | null | undefined): string {
  if (!dateStr) return '-';
  const d = new Date(dateStr);
  if (Number.isNaN(d.getTime())) return '-';
  return d.toLocaleDateString('id-ID', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
}

export function getMonthRange(bulan: number, tahun: number): { dari: string; sampai: string; label: string } {
  const mm = String(bulan).padStart(2, '0');
  const lastDay = new Date(tahun, bulan, 0).getDate();
  const ddEnd = String(lastDay).padStart(2, '0');
  const bulanNama = NAMA_BULAN.find((b) => b.value === bulan)?.label || mm;
  return {
    dari: `${tahun}-${mm}-01`,
    sampai: `${tahun}-${mm}-${ddEnd}`,
    label: `${bulanNama} ${tahun}`,
  };
}
