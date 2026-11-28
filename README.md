# Toko Saya — Aplikasi Kasir Offline (Flutter + SQLite)

## Cara menjalankan
1. Buat project Flutter baru (supaya folder android/ios ikut terbuat):
   ```
   flutter create toko_saya
   ```
2. Salin isi zip ini ke dalam folder `toko_saya`, **timpa** `pubspec.yaml` dan folder `lib/`.
3. Jalankan:
   ```
   flutter pub get
   flutter run
   ```

## Navigasi bawah
Dashboard · Pengeluaran · **Penjualan (tengah, tombol besar)** · Produk · Pengaturan

## Fitur
- Dashboard: penjualan hari ini & bulan ini, pengeluaran hari ini & bulan ini,
  laba bersih bulan ini, grafik 7 hari, stok menipis, transaksi terakhir.
- Penjualan: tab Kasir (pilih produk, atur jumlah, uang diterima + kembalian) dan tab Riwayat (hapus = stok kembali).
- Pengeluaran: per bulan, kategori, tambah/ubah/hapus.
- Produk: harga jual, harga modal, stok, pencarian.
- Akun: nama toko, mode gelap, batas stok menipis, hapus semua data.

Laba bersih = Σ((harga jual − harga modal) × qty) − pengeluaran bulan ini.
Isi harga modal di Produk agar laba akurat.

## Struktur
lib/
 ├─ main.dart
 ├─ db/database_helper.dart   (SQLite)
 ├─ models/models.dart
 ├─ utils/                    (format, state, dialog)
 └─ screens/                  (home_shell, dashboard, sales, expenses, products, account)

## Menjalankan di Web (Chrome) / Windows / Linux
Android & iOS langsung jalan. Untuk **Web** jalankan sekali setelah `flutter pub get`:
```
dart run sqflite_common_ffi_web:setup
```
Perintah itu menyalin `sqlite3.wasm` dan `sqflite_sw.js` ke folder `web/`.
Lalu `flutter run -d chrome`. Data web tersimpan di IndexedDB browser (hilang jika data situs dibersihkan).
Untuk **Windows/Linux** tidak perlu setup tambahan (Linux butuh libsqlite3 terpasang).

## Perhitungan HPP (Produk → tambah/ubah → Bahan & HPP)
Tiap bahan: harga beli, jumlah dibeli (g/kg/ml/l/pcs/lusin), jumlah dipakai.
Biaya bahan = harga beli × (dipakai ÷ dibeli); satuan sejenis dikonversi otomatis (kg↔g, l↔ml).
HPP per porsi = total biaya bahan ÷ hasil resep. Ada saran harga jual berdasarkan markup.
HPP tersimpan sebagai harga modal produk, jadi laba di dashboard ikut akurat.
Database otomatis dimigrasi ke versi 2 (data lama aman).

## Laporan & Backup (menu Pengaturan)
- **Laporan**: periode hari ini / 7 hari / bulan ini / bulan lalu / pilih tanggal.
  Menampilkan penjualan, HPP, laba kotor, pengeluaran, laba bersih, penjualan per hari,
  produk terlaris, dan pengeluaran per kategori. Tombol ekspor di pojok kanan atas membagikan 3 file CSV
  (ringkasan, penjualan per item, pengeluaran) yang bisa dibuka di Excel / Google Sheets.
- **Ekspor data**: semua data dibagikan sebagai file `backup_toko_saya_*.json`
  (simpan ke Drive / WhatsApp / Files).
- **Impor data**: pilih file backup, lalu semua data saat ini diganti dengan isi backup.
