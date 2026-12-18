import jsPDF from 'jspdf';
import autoTable from 'jspdf-autotable';
import { formatRupiah, formatTanggalId } from '../constants/wilayah';

function addOfficialHeader(doc: jsPDF, title: string, subtitle: string): number {
  const pageWidth = doc.internal.pageSize.getWidth();

  doc.setFillColor(10, 54, 120);
  doc.rect(0, 0, pageWidth, 26, 'F');

  doc.setTextColor(255, 255, 255);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(11);
  doc.text('PEMERINTAH KABUPATEN TANA TORAJA', 14, 10);

  doc.setFontSize(9.5);
  doc.text('DINAS PENDAPATAN DAERAH KABUPATEN TANA TORAJA', 14, 15.5);

  doc.setFont('helvetica', 'italic');
  doc.setFontSize(8.5);
  doc.text('Smart Katongkonan — Sistem Informasi Pelaporan Pajak Adat', 14, 21);

  doc.setTextColor(30, 41, 59);
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(12);
  doc.text(title, 14, 35);

  doc.setFont('helvetica', 'normal');
  doc.setFontSize(9.5);
  doc.setTextColor(71, 85, 105);
  doc.text(subtitle, 14, 41);

  return 46;
}

function addFooter(doc: jsPDF): void {
  const pageCount = doc.getNumberOfPages();
  const pageWidth = doc.internal.pageSize.getWidth();
  const pageHeight = doc.internal.pageSize.getHeight();
  const nowStr = new Date().toLocaleString('id-ID', {
    day: '2-digit',
    month: 'long',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });

  for (let i = 1; i <= pageCount; i += 1) {
    doc.setPage(i);
    doc.setFontSize(8);
    doc.setTextColor(100, 116, 139);
    doc.text(
      `Dicetak melalui Smart Katongkonan Web Report • ${nowStr} WITA`,
      14,
      pageHeight - 8,
    );
    doc.text(`Halaman ${i} dari ${pageCount}`, pageWidth - 14, pageHeight - 8, {
      align: 'right',
    });
  }
}

export interface KecamatanSummaryRow {
  kecamatan: string;
  jumlahPesta: number;
  rambuTuka: number;
  rambuSolo: number;
  kerbau: number;
  babi: number;
  total: number;
}

export function exportRekapKecamatanPdf(params: {
  periodeLabel: string;
  rows: KecamatanSummaryRow[];
  totalRambuTuka: number;
  totalRambuSolo: number;
  totalKerbau: number;
  totalBabi: number;
  grandTotal: number;
}): void {
  const doc = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' });
  const startY = addOfficialHeader(
    doc,
    'REKAPITULASI PENERIMAAN PAJAK PER KECAMATAN',
    `Periode Laporan: ${params.periodeLabel} • Kabupaten Tana Toraja`,
  );

  autoTable(doc, {
    startY,
    head: [
      [
        'No',
        'Kecamatan',
        'Jml Pesta',
        'Rambu Tuka (Rp)',
        "Rambu Solo' (Rp)",
        'Kerbau (Rp)',
        'Babi (Rp)',
        'Total Penerimaan (Rp)',
      ],
    ],
    body: [
      ...params.rows.map((r, idx) => [
        String(idx + 1),
        r.kecamatan,
        String(r.jumlahPesta),
        formatRupiah(r.rambuTuka),
        formatRupiah(r.rambuSolo),
        formatRupiah(r.kerbau),
        formatRupiah(r.babi),
        formatRupiah(r.total),
      ]),
      [
        '',
        'TOTAL KABUPATEN TANA TORAJA',
        String(params.rows.reduce((acc, r) => acc + r.jumlahPesta, 0)),
        formatRupiah(params.totalRambuTuka),
        formatRupiah(params.totalRambuSolo),
        formatRupiah(params.totalKerbau),
        formatRupiah(params.totalBabi),
        formatRupiah(params.grandTotal),
      ],
    ],
    styles: { fontSize: 8.5, cellPadding: 2.5 },
    headStyles: { fillColor: [10, 54, 120], textColor: 255, fontStyle: 'bold' },
    didParseCell(data) {
      if (data.row.index === params.rows.length) {
        data.cell.styles.fontStyle = 'bold';
        data.cell.styles.fillColor = [226, 232, 240];
      }
    },
    columnStyles: {
      0: { halign: 'center', cellWidth: 12 },
      2: { halign: 'center', cellWidth: 20 },
      3: { halign: 'right' },
      4: { halign: 'right' },
      5: { halign: 'right' },
      6: { halign: 'right' },
      7: { halign: 'right' },
    },
  });

  addFooter(doc);
  doc.save(`Rekap_Kecamatan_${params.periodeLabel.replace(/\s+/g, '_')}.pdf`);
}

export function exportRekapKelurahanPdf(params: {
  periodeLabel: string;
  wilayahLabel: string;
  items: Array<{
    no: number;
    tanggal: string | null;
    namaPesta: string;
    namaPenyetor: string;
    jenisTangkeanSura: string;
    nilaiPajak: number;
    yangDituju: string;
    keterangan: string;
  }>;
  pajakKerbau: number;
  pajakBabi: number;
  totalPenerimaan: number;
}): void {
  const doc = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' });
  const startY = addOfficialHeader(
    doc,
    'REKAPITULASI PENERIMAAN PAJAK PER KELURAHAN / LEMBANG',
    `Periode: ${params.periodeLabel} • Wilayah: ${params.wilayahLabel}`,
  );

  autoTable(doc, {
    startY,
    head: [
      [
        'No',
        'Tanggal',
        'Nama Pesta',
        'Nama Wajib Pajak',
        "Jenis Tangkean Sura'",
        'Nilai Pajak (Rp)',
        'Yang Dituju',
        'Keterangan',
      ],
    ],
    body: [
      ...params.items.map((item) => [
        String(item.no),
        formatTanggalId(item.tanggal),
        item.namaPesta,
        item.namaPenyetor,
        item.jenisTangkeanSura,
        formatRupiah(item.nilaiPajak),
        item.yangDituju,
        item.keterangan,
      ]),
      [
        '',
        '',
        'RINGKASAN PENERIMAAN',
        `Pajak Kerbau: ${formatRupiah(params.pajakKerbau)}`,
        `Pajak Babi: ${formatRupiah(params.pajakBabi)}`,
        formatRupiah(params.totalPenerimaan),
        '',
        'TOTAL',
      ],
    ],
    styles: { fontSize: 8.5, cellPadding: 2.5 },
    headStyles: { fillColor: [10, 54, 120], textColor: 255, fontStyle: 'bold' },
    didParseCell(data) {
      if (data.row.index === params.items.length) {
        data.cell.styles.fontStyle = 'bold';
        data.cell.styles.fillColor = [226, 232, 240];
      }
    },
    columnStyles: {
      0: { halign: 'center', cellWidth: 12 },
      5: { halign: 'right' },
    },
  });

  addFooter(doc);
  doc.save(
    `Rekap_Kelurahan_${params.wilayahLabel.replace(/\s+/g, '_')}_${params.periodeLabel.replace(/\s+/g, '_')}.pdf`,
  );
}

export function exportPemasukanPestaPdf(params: {
  periodeLabel: string;
  kecamatanLabel: string;
  rows: Array<{
    namaPesta: string;
    kategoriLabel: string;
    tanggalAcara: string | null;
    penanggungJawab: string;
    lokasi: string;
    jumlahTransaksi: number;
    kerbauCount: number;
    babiCount: number;
    totalPenerimaan: number;
  }>;
  grandTotal: number;
}): void {
  const doc = new jsPDF({ orientation: 'landscape', unit: 'mm', format: 'a4' });
  const startY = addOfficialHeader(
    doc,
    'LAPORAN PEMASUKAN PAJAK PER PESTA',
    `Periode: ${params.periodeLabel} • Kecamatan: ${params.kecamatanLabel}`,
  );

  autoTable(doc, {
    startY,
    head: [
      [
        'No',
        'Nama Pesta',
        'Kategori',
        'Tanggal Acara',
        'Penanggungjawab',
        'Lokasi',
        'Jml Tx',
        'Kerbau',
        'Babi',
        'Total Penerimaan (Rp)',
      ],
    ],
    body: [
      ...params.rows.map((r, idx) => [
        String(idx + 1),
        r.namaPesta,
        r.kategoriLabel,
        formatTanggalId(r.tanggalAcara),
        r.penanggungJawab,
        r.lokasi,
        String(r.jumlahTransaksi),
        String(r.kerbauCount),
        String(r.babiCount),
        formatRupiah(r.totalPenerimaan),
      ]),
      [
        '',
        'TOTAL KESELURUHAN',
        '',
        '',
        '',
        '',
        String(params.rows.reduce((a, r) => a + r.jumlahTransaksi, 0)),
        String(params.rows.reduce((a, r) => a + r.kerbauCount, 0)),
        String(params.rows.reduce((a, r) => a + r.babiCount, 0)),
        formatRupiah(params.grandTotal),
      ],
    ],
    styles: { fontSize: 8.2, cellPadding: 2.3 },
    headStyles: { fillColor: [10, 54, 120], textColor: 255, fontStyle: 'bold' },
    didParseCell(data) {
      if (data.row.index === params.rows.length) {
        data.cell.styles.fontStyle = 'bold';
        data.cell.styles.fillColor = [226, 232, 240];
      }
    },
    columnStyles: {
      0: { halign: 'center', cellWidth: 10 },
      6: { halign: 'center', cellWidth: 16 },
      7: { halign: 'center', cellWidth: 16 },
      8: { halign: 'center', cellWidth: 16 },
      9: { halign: 'right' },
    },
  });

  addFooter(doc);
  doc.save(`Pemasukan_Pesta_${params.periodeLabel.replace(/\s+/g, '_')}.pdf`);
}
