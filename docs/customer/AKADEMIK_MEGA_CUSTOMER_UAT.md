# Borang Pengesahan & Ujian Penerimaan Pengguna (Customer UAT Checklist)
## Sistem Pengurusan Multi-Cawangan BizTrack (Versi 1.0)
**Pelanggan:** PUSAT TUISYEN AKADEMIK MEGA  
**URL Sistem (Produksi):** [https://biz-track-eight.vercel.app/](https://biz-track-eight.vercel.app/)  
**Saluran Bantuan & Sokongan Rasmi:** `hello@khaispace.com` (Khai Space)  
**Tarikh Dokumen:** November 2026 | **Versi Dokumen:** 1.0 (Customer Polish Release)

---

## 1. Pengenalan UAT (User Acceptance Testing)

Dokumen ini disediakan khas untuk pasukan pengurusan dan operasi **PUSAT TUISYEN AKADEMIK MEGA** bagi melaksanakan Ujian Penerimaan Pengguna (*User Acceptance Testing - UAT*) ke atas **Sistem Pengurusan Multi-Cawangan BizTrack**.

Ujian ini bertujuan mengesahkan bahawa sistem berfungsi dengan stabil, selamat, dan memenuhi keperluan operasi harian di cawangan **Pauh Jaya** dan **Kelisa Emas**.

### Sasaran Penguji & Peranan Akaun

| Peranan (*Role*) | Pengguna Sasaran | Cawangan Ditetapkan | Skop Akses Utama |
| :--- | :--- | :--- | :--- |
| **Admin** | Puan Hana | Semua Cawangan (*Pauh Jaya & Kelisa Emas*) | Pentadbiran penuh, penukaran cawangan, semakan operasi & kewangan. |
| **Staff** | Staf Pauh Jaya (`akademikmega.pauhjaya@gmail.com`) | **Pauh Jaya** (Terkunci) | Pengurusan rekod pelajar, kelas, dan bayaran di Cawangan Pauh Jaya sahaja. |
| **Staff** | Staf Kelisa Emas (`akademikmega.kelisaemas@gmail.com`) | **Kelisa Emas** (Terkunci) | Pengurusan rekod pelajar, kelas, dan bayaran di Cawangan Kelisa Emas sahaja. |

---

## 2. Garis Panduan Keselamatan Data Produksi (*Production Data Safety*)

Sistem ini beroperasi secara langsung pada persekitaran **Produksi Sebenar**. Demi menjaga integriti perakaunan dan rekod pelanggan sedia ada, semua penguji **WAJIB** mematuhi peraturan keselamatan berikut:

> [!IMPORTANT]
> ### 7 PERATURAN KESELAMATAN DATA PRODUKSI:
> 1. **DILARANG SAMA SEKALI MEMADAM REKOD SEBENAR**: Jangan memadam rekod pelajar, kelas, atau bayaran pelanggan sedia ada untuk tujuan pengujian.
> 2. **DILARANG MEREKOD TRANSAKSI KEWANGAN PALSU**: Jangan mencipta rekod bayaran palsu semata-mata untuk menguji sistem kerana ia akan menjejaskan laporan kewangan dan kutipan rasmi pusat tuisyen.
> 3. **JANGAN TANDAKAN BAYARAN PALSU SEBAGAI `PAID`**: Status `Paid` hanya untuk bayaran yang telah diterima dan disahkan. Sebarang ujian bayaran hanya boleh dibuat menggunakan rekod ujian berstatus `Pending` (belum diterima atau menunggu pengesahan) atau dengan kelulusan pentadbir.
> 4. **JANGAN PINDAHKAN PELAJAR SEBENAR**: Jangan memindahkan pelajar sebenar antara cawangan semata-mata untuk menguji fungsi pemindahan (*transfer*).
> 5. **GUNAKAN REKOD UJIAN KHAS YANG DILULUSKAN**: Gunakan rekod ujian khas yang telah dipersetujui dan dinamakan dengan awalan **"UAT Test - [Nama]"** (contoh: *UAT Test - Pelajar A*).
> 6. **TIADA UJIAN TINDAKAN MEMUSNAH (*DESTRUCTIVE ACTIONS*)**: Jangan menguji fungsi pemadaman pada data operasi harian.
> 7. **DAPATKAN KELULUSAN PENTADBIR TERLEBIH DAHULU**: Sebarang ujian yang melibatkan penciptaan data, transaksi bayaran, atau pemindahan cawangan **WAJIB** mendapat kelulusan daripada Khai atau Puan Hana.

Item ujian yang berpotensi mengubah data produksi ditandakan dengan label amaran:  
**`[MEMERLUKAN KELULUSAN PENTADBIR / ADMINISTRATOR APPROVAL REQUIRED]`**

---

## 3. Struktur Pengujian (2 Kategori Pengujian)

Senarai semak ini dibahagikan kepada dua kategori utama:
- **Kategori A: Ujian Operasi Pelanggan Bebas (*Customer Operational UAT*)** — Ujian rutin harian yang selamat dan boleh dilaksanakan secara bebas oleh staf kaunter cawangan dan pentadbir.
- **Kategori B: Pengesahan Pentadbir / Ujian Terkawal (*Controlled / Administrator Verification*)** — Ujian fungsi keselamatan, integriti rentas cawangan, dan transaksi yang memerlukan penyeliaan atau kelulusan pentadbir.

**Pilihan Status Ujian:**
- **PASS**: Beroperasi dengan betul seperti yang dijangka.
- **FAIL**: Terdapat ralat, paparan tidak tepat, atau sistem terhalang.
- **NOT TESTED**: Belum diuji.

---

## KATEGORI A: Ujian Operasi Pelanggan Bebas (Customer Operational UAT)

*Ujian ini selamat dijalankan oleh staf cawangan dan pentadbir tanpa risiko menjejaskan data produksi.*

### A1. Log Masuk, Semakan Peranan & Kebolehgunaan (Login, Roles & Usability)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-LOG-01** | Log masuk Admin | Buka `https://biz-track-eight.vercel.app/login`, masukkan emel Puan Hana dan kata laluan. Tekan *Sign In*. | Log masuk berjaya. Pengguna dibawa ke Papan Pemuka (*Dashboard*) dengan nama bisnes *PUSAT TUISYEN AKADEMIK MEGA*. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-LOG-02** | Log masuk Staf Pauh Jaya | Buka halaman log masuk, masukkan emel `akademikmega.pauhjaya@gmail.com` dan kata laluan rasmi. Tekan *Sign In*. | Log masuk berjaya. Sistem membuka ruang kerja Pauh Jaya tanpa sebarang ralat akses. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-LOG-03** | Log masuk Staf Kelisa Emas | Buka halaman log masuk, masukkan emel `akademikmega.kelisaemas@gmail.com` dan kata laluan rasmi. Tekan *Sign In*. | Log masuk berjaya. Sistem membuka ruang kerja Kelisa Emas tanpa sebarang ralat akses. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-LOG-04** | Butang Papar/Sembunyi Kata Laluan (*Show/Hide Password*) | Pada borang log masuk, taip kata laluan. Klik ikon mata (*Eye*). Klik semula ikon mata palang (*EyeOff*). | Klik pertama memaparkan teks kata laluan secara jelas. Klik kedua menutup semula kata laluan bertopeng (`••••••••`). | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-LOG-05** | Log Keluar & Log Masuk Semula | Buka menu profil di bar sisi kiri bawah (*My Profile*), klik butang *Sign Out*. Kemudian log masuk semula. | Sesi ditamatkan dengan bersih. Tiada ralat cache semasa pengguna log masuk kembali. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-LOG-06** | Pengesahan Peranan Akaun | Periksa kad identiti pengguna di sudut bawah bar sisi kiri (*My Profile*). | Peranan pengguna dipaparkan dengan tepat (*Admin* bagi Puan Hana, *Staff* bagi akaun cawangan). | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-USB-01** | Kebolehgunaan Paparan Komputer / Desktop | Buka sistem menggunakan komputer riba atau desktop (Chrome / Edge). Semak menu dan susun atur borang. | Paparan kemas, teks mudah dibaca, jadual tidak melimpah, dan navigasi bar sisi stabil. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-USB-02** | Kebolehgunaan Telefon Pintar / Tablet | Buka sistem melalui pelayar telefon pintar atau mod peranti mudah alih. | Antara muka mesra peranti mudah alih (*mobile responsive*), butang selesa ditekan, dan borang mudah diisi. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

### A2. Pengurusan Pelajar & Kelas Cawangan (Student & Class Exploration)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-STU-01** | Paparan Senarai Pelajar Cawangan | Sebagai Staf, buka menu **Students**. (Bagi Admin, pilih cawangan di bar atas). | Hanya senarai pelajar yang berdaftar di cawangan tersebut dipaparkan. Tiada data cawangan lain bercampur. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-STU-02** | Carian Pelajar (*Search Bar*) | Taip sebahagian nama pelajar pada kotak carian di halaman *Students*. | Senarai pelajar ditapis secara langsung (*real-time*) mengikut nama yang ditaip. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-STU-03** | Tambah Pelajar Ujian Khas | Klik butang **+ Add Student**. Masukkan Nama: `UAT Test Pelajar [Nama Anda]`, nombor telefon, yuran, dan pilih kelas cawangan. Klik *Save*. | Pelajar ujian berjaya didaftarkan dan dipaparkan dalam senarai cawangan berkaitan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-STU-04** | Kemas Kini Maklumat Pelajar Ujian | Klik ikon pensel (**Edit**) pada rekod pelajar ujian yang baharu didaftarkan tadi. Ubah nombor telefon, klik *Save*. | Maklumat nombor telefon berjaya dikemaskini tanpa menjejaskan cawangan pelajar. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-CLS-01** | Semak Senarai Kelas Cawangan | Buka menu **Classes**. Perhatikan senarai kelas yang disenaraikan. | Senarai memaparkan hanya kelas cawangan semasa beserta bilangan enrolmen pelajar dan guru bertugas. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-CLS-03** | Pengesahan Sekatan Kelas Rentas Cawangan | Semasa mendaftar pelajar di cawangan Pauh Jaya, semak senarai pilihan kelas (*Class dropdown*). | Hanya kelas cawangan Pauh Jaya tersenarai. Kelas milik cawangan Kelisa Emas langsung tidak dipaparkan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

### A3. Semakan Sejarah Bayaran, Invois Sedia Ada & Papan Pemuka (View Payments & Dashboard)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-PAY-03** | Buka & Lihat Invois PDF Sedia Ada | Pada menu **Payments**, cari rekod bayaran yang mempunyai ikon fail dokumen PDF. Klik ikon dokumen tersebut. | Pautan dokumen berjangka masa selamat dibuka dalam tab baharu pelayar dan fail PDF dapat dibaca dengan jelas. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-01** | Angka Bilangan Pelajar Papan Pemuka | Semak kad metrik *Total Students* di Papan Pemuka. Bandingkan dengan senarai pelajar cawangan. | Bilangan pelajar aktif sepadan dengan rekod pelajar sebenar bagi cawangan tersebut. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-02** | Angka Bilangan Kelas Papan Pemuka | Semak kad metrik *Total Classes* di Papan Pemuka bagi cawangan berkaitan. | Bilangan kelas aktif sepadan dengan senarai kelas di cawangan berkenaan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-03** | Kutipan Bulanan Cawangan (*Monthly Collection*) | Semak angka *Monthly Collection* di Papan Pemuka bagi cawangan semasa. | Mengira jumlah bayaran yuran pelajar (berstatus `Paid` — bayaran telah diterima dan disahkan) untuk cawangan berkenaan pada bulan semasa. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-04** | Yuran Tertunggak Cawangan (*Outstanding Payment*) | Semak angka *Outstanding Payment* di Papan Pemuka bagi cawangan semasa. | Mengira jumlah yuran yang belum diterima atau sedang menunggu pengesahan transaksi (berstatus `Pending`) untuk cawangan berkenaan pada bulan semasa. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

## KATEGORI B: Pengesahan Pentadbir / Ujian Terkawal (Controlled / Administrator Verification)

> [!CAUTION]
> **PERHATIAN PENTADBIR:**  
> Ujian di bawah melibatkan kawalan akses peringkat tinggi, sekatan kebenaran, pemindahan cawangan pelajar, atau mutasi rekod kewangan. Ujian ini **HANYA** boleh dilaksanakan oleh **Puan Hana (Admin)** atau dengan bimbingan terus daripada **Khai**.

### B1. Kawalan Akses & Pengasingan Cawangan Peringkat Pentadbir (Branch Isolation Controls)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-BRN-01** | Penukar Cawangan Admin | Log masuk sebagai Puan Hana. Klik penukar cawangan di bar atas (*Topbar*). Tukar antara *All Branches*, *Pauh Jaya*, dan *Kelisa Emas*. | Admin bebas bertukar pilihan. Paparan data pelajar, kelas, dan kutipan diselaraskan secara langsung mengikut cawangan yang dipilih. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-BRN-02** | Pengesahan Kunci Cawangan Staf Pauh Jaya | Log masuk sebagai Staf Pauh Jaya. Perhatikan penunjuk cawangan di bar atas. Cuba klik penunjuk tersebut. | Terpapar **Pauh Jaya** beserta ikon mangga kunci (*Lock*). Penunjuk tidak boleh diklik dan tiada menu lepaspancar dibuka. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-BRN-03** | Pengesahan Kunci Cawangan Staf Kelisa Emas | Log masuk sebagai Staf Kelisa Emas. Perhatikan penunjuk cawangan di bar atas. Cuba klik penunjuk tersebut. | Terpapar **Kelisa Emas** beserta ikon mangga kunci (*Lock*). Penunjuk tidak boleh diklik dan tiada menu lepaspancar dibuka. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-BRN-04** | Sekatan Menu Pentadbiran Bagi Staf | Log masuk sebagai Staf cawangan. Periksa senarai menu di bar sisi kiri (*Sidebar*). | Menu pentadbiran (**Branches**, **Settings**, serta modul pentadbiran bisnes **Analytics** dan **Data Imports**) disorokkan sepenuhnya daripada paparan staf. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-BRN-05** | Sekatan Akses URL Langsung Staf | Semasa log masuk sebagai Staf, taip URL `https://biz-track-eight.vercel.app/branches` secara terus di bar alamat pelayar. | Halaman memaparkan amaran sekatan kebenaran (*Access Restricted: Only Creators and Administrators can view and manage branch configurations*). | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

### B2. Pengurusan Kelas & Pemindahan Pelajar (Classes & Student Transfer)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-CLS-02** | Tambah Kelas Baharu Cawangan<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Sebagai Admin, buka menu **Classes**, klik **+ Add Class**. Masukkan Nama: `UAT Kelas Ujian`, Guru, Had Kapasiti, Yuran, dan Cawangan. Klik *Save*. | Kelas baharu berjaya disimpan di bawah cawangan yang ditentukan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-TRF-01** | Pemindahan Pelajar: Pauh Jaya ke Kelisa Emas<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Pada rekod pelajar ujian (contoh: *UAT Test Pelajar*), klik butang dua anak panah (**Transfer**). Pilih destinasi **Kelisa Emas**, klik *Transfer Student*. | Pelajar berjaya dipindahkan. Pelajar tidak lagi kelihatan di Pauh Jaya dan kini berdaftar di bawah Kelisa Emas. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-TRF-02** | Pengesahan Kelas Asal Dikosongkan Selepas Pindah | Periksa butiran kelas pelajar ujian yang baru dipindahkan (jika tiada kelas baharu dipilih semasa pemindahan). | Kelas lama di Pauh Jaya dikosongkan secara selamat (*unassigned / null*) bagi mengelakkan percanggahan jadual antara cawangan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-TRF-03** | Pemindahan Semula Pelajar ke Cawangan Asal<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Lakukan langkah pemindahan semula bagi pelajar ujian tersebut dari Kelisa Emas kembali ke Pauh Jaya. | Pelajar berjaya dikembalikan ke senarai cawangan Pauh Jaya tanpa ralat pangkalan data. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-TRF-04** | Pengekalan Sejarah Bayaran Lampau Selepas Pindah | Semak lejar rekod bayaran lampau bagi pelajar yang dipindahkan tadi. | Sejarah transaksi yuran yang dibayar sebelum pemindahan **KEKAL** didaftarkan di bawah cawangan asal. Integriti audit kewangan terpelihara. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

### B3. Merekod Transaksi Bayaran & Pengurusan Invois PDF (Payments & Invoice Mutations)

| No. Ujian | Ciri / Fungsi | Arahan Pengujian | Hasil Yang Dijangka (*Expected Result*) | Status | Hasil Sebenar & Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **UAT-PAY-01** | Rekod Bayaran Ujian Terkawal<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Buka **Payments**, klik **+ Record Payment**. Pilih pelajar ujian *UAT Test*, masukkan jumlah minimum (contoh: RM1.00), tarikh, kaedah bayaran, status `Pending` (belum diterima / menunggu pengesahan). Simpan rekod. | Rekod bayaran ujian berjaya disimpan dan cawangan direkodkan secara automatik mengikut cawangan pelajar. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-PAY-02** | Muat Naik Invois PDF Ujian<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Sunting rekod bayaran ujian tadi, lampirkan fail PDF resit ujian (saiz bawah 5MB). Klik *Save*. | Fail PDF berjaya dimuat naik ke storan selamat (*Supabase Storage*) dan ikon dokumen PDF muncul pada rekod bayaran. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-PAY-04** | Ganti / Padam Invois PDF Ujian<br>`[MEMERLUKAN KELULUSAN PENTADBIR]` | Buka rekod bayaran ujian, pilih fail PDF lain (*Replace*) atau klik butang buang (*Remove*). Simpan rekod. | Fail lama digantikan atau dipadam dari storan dengan selamat tanpa menjejaskan maklumat jumlah bayaran. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-PAY-05** | Pengesahan Sekatan Format Bukan PDF | Cuba lampirkan fail yang bukan PDF (contohnya `.txt`, `.docx`, atau imej mentah) pada borang bayaran. | Sistem menolak fail serta-merta dan memaparkan mesej bahawa hanya fail berformat PDF yang sah dibenarkan. | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-05** | Integriti Perbelanjaan Menyeluruh Bisnes (*Business-Wide Expenses*) | Tukar penapis bar atas antara *Pauh Jaya* dan *Kelisa Emas*. Perhatikan kad *Monthly Expenses* di Papan Pemuka. | Angka perbelanjaan kekal sama kerana kos pengurusan operasi direkodkan pada peringkat bisnes induk (*Business-Wide*). | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |
| **UAT-DSH-06** | Integriti Untung Bersih Bisnes (*Business-Wide Net Profit*) | Semak angka *Net Profit* di Papan Pemuka bagi kedua-dua cawangan. | Pengiraan untung bersih menepati formula kewangan bisnes keseluruhan (Kutipan Keseluruhan tolak Perbelanjaan Bisnes). | [ &nbsp; ] PASS<br>[ &nbsp; ] FAIL<br>[ &nbsp; ] NOT TESTED | |

---

## 4. Log Maklum Balas, Ralat & Permintaan Penambahbaikan

Sekiranya penguji menemui sebarang isu teknikal atau mempunyai cadangan penambahbaikan, sila catatkan pada ruangan di bawah:

| No. Isu | Halaman / Ciri Terlibat | Keterangan Ralat / Cadangan | Kategori (*Ralat / Pepijat / Cadangan*) | Tindakan Susulan (*Khai Space*) |
| :---: | :--- | :--- | :---: | :--- |
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |

*Nota: Pelanggan boleh mengemelkan maklum balas atau log isu bersama tangkapan skrin terus ke `hello@khaispace.com` untuk tindakan lanjut.*

---

## 5. Borang Perakuan Penerimaan Pengguna (Customer Sign-Off)

Dengan menandatangani bahagian ini, pihak pengurusan dan penguji mengesahkan bahawa pengujian telah dilaksanakan mengikut skop yang ditetapkan dan sistem beroperasi dengan memuaskan bagi kegunaan cawangan masing-masing.

### Penguji 1: Pentadbir Pusat (Admin)
- **Nama Penguji:** Puan Hana
- **Peranan Akaun:** Admin
- **Cawangan:** Semua Cawangan (Pauh Jaya & Kelisa Emas)
- **Keputusan Pengesahan:**  
  [ &nbsp; ] **Accepted** (Diterima Sepenuhnya)  
  [ &nbsp; ] **Accepted with Issues** (Diterima Bersyarat — Rujuk Log Maklum Balas)  
  [ &nbsp; ] **Rejected** (Ditolak)  
  [ &nbsp; ] **Not Tested** (Belum Diuji)  
- **Tandatangan:** ___________________________  
- **Tarikh:** ___________________________

---

### Penguji 2: Staf Operasi Cawangan Pauh Jaya
- **Nama Penguji:** ___________________________
- **Peranan Akaun:** Staff (Pauh Jaya)
- **Emel Akaun:** `akademikmega.pauhjaya@gmail.com`
- **Keputusan Pengesahan:**  
  [ &nbsp; ] **Accepted** (Diterima Sepenuhnya)  
  [ &nbsp; ] **Accepted with Issues** (Diterima Bersyarat — Rujuk Log Maklum Balas)  
  [ &nbsp; ] **Rejected** (Ditolak)  
  [ &nbsp; ] **Not Tested** (Belum Diuji)  
- **Tandatangan:** ___________________________  
- **Tarikh:** ___________________________

---

### Penguji 3: Staf Operasi Cawangan Kelisa Emas
- **Nama Penguji:** ___________________________
- **Peranan Akaun:** Staff (Kelisa Emas)
- **Emel Akaun:** `akademikmega.kelisaemas@gmail.com`
- **Keputusan Pengesahan:**  
  [ &nbsp; ] **Accepted** (Diterima Sepenuhnya)  
  [ &nbsp; ] **Accepted with Issues** (Diterima Bersyarat — Rujuk Log Maklum Balas)  
  [ &nbsp; ] **Rejected** (Ditolak)  
  [ &nbsp; ] **Not Tested** (Belum Diuji)  
- **Tandatangan:** ___________________________  
- **Tarikh:** ___________________________

---
*Dokumen ini merupakan kit dokumentasi rasmi Sistem Multi-Cawangan BizTrack untuk Pusat Tuisyen Akademik Mega yang diselenggara oleh Khai Space (`hello@khaispace.com`).*
