# BIZTRACK — PANDUAN PENGGUNA
## Edisi Pengguna: Puan Hana

**Versi Dokumen:** 1.0  
**Tarikh Semakan:** 15 November 2026  
**Aplikasi:** BizTrack (`https://biz-track-eight.vercel.app/`)  
**Bahasa:** Bahasa Melayu (Malaysia)

---

## Isi Kandungan

1. [Pengenalan](#1-pengenalan)
2. [Cara Akses, Log Masuk & Log Keluar](#2-cara-akses-log-masuk--log-keluar)
3. [Navigasi Asas & Pemilih Cawangan](#3-navigasi-asas--pemilih-cawangan)
4. [Panduan Modul Utama BizTrack](#4-panduan-modul-utama-biztrack)
   - [A. Dashboard (Papan Pemuka)](#a-dashboard-papan-pemuka)
   - [B. Students (Pelajar)](#b-students-pelajar)
   - [C. Classes (Kelas)](#c-classes-kelas)
   - [D. Teachers (Guru) & Tugasan Pelbagai Cawangan](#d-teachers-guru--tugasan-pelbagai-cawangan)
   - [E. Branches (Cawangan)](#e-branches-cawangan)
   - [F. Payments (Pembayaran & Invois PDF)](#f-payments-pembayaran--invois-pdf)
   - [G. Expenses (Perbelanjaan & Penyelarasan Gaji)](#g-expenses-perbelanjaan--penyelarasan-gaji)
   - [H. Reports (Laporan Kewangan)](#h-reports-laporan-kewangan)
   - [I. Analytics (Analitik) — Makluman Had Semasa](#i-analytics-analitik--makluman-had-semasa)
   - [J. Data Imports (Import Data) — Makluman Had Semasa](#j-data-imports-import-data--makluman-had-semasa)
   - [K. Business Settings (Tetapan Perniagaan)](#k-business-settings-tetapan-perniagaan)
   - [L. My Profile (Profil Saya)](#l-my-profile-profil-saya)
5. [Aliran Kerja Harian Praktikal](#5-aliran-kerja-harian-praktikal)
6. [Penjelasan Penting Mengenai Hak Akses & Cawangan](#6-penjelasan-penting-mengenai-hak-akses--cawangan)
7. [Penyelesaian Masalah (Troubleshooting)](#7-penyelesaian-masalah-troubleshooting)
8. [Soalan Lazim (FAQ)](#8-soalan-lazim-faq)
9. [Glosari Istilah](#9-glosari-istilah)
10. [Sokongan & Hubungi Kami](#10-sokongan--hubungi-kami)

---

## 1. Pengenalan

### Apakah itu BizTrack?
**BizTrack** ialah sistem pengurusan pusat tuisyen dan perniagaan berasaskan web yang direka untuk membantu Puan Hana menguruskan operasi harian di semua cawangan (**Pauh Jaya** dan **Kelisa Emas**) dalam satu tempat.

### Apa yang BizTrack bantu uruskan?
- Rekod **Pelajar**, pendaftaran **Kelas**, dan pemindahan cawangan pelajar.
- Profil **Guru**, tugasan cawangan (**Pauh Jaya**, **Kelisa Emas**, kedua-duanya, atau belum ditugaskan), dan rekod gaji sulit (hanya untuk Puan Hana).
- Rekod **Pembayaran Yuran** pelajar serta lampiran **Invois PDF**.
- Rekod **Perbelanjaan** operasi dan penyelarasan perbelanjaan gaji.
- **Laporan Kewangan** bulanan dan tahunan mengikut cawangan.

### Keperluan Pelayar (Browser)
> [!IMPORTANT]
> **Syor Penggunaan Peranti:** Gunakan **komputer riba (Laptop) atau komputer meja (Desktop)** dengan pelayar moden (Google Chrome atau Microsoft Edge versi terkini). Paparan telefon pintar buat masa ini mempunyai had susun atur pada menu sisi.

---

## 2. Cara Akses, Log Masuk & Log Keluar

### Alamat Rasmi
Buka pelayar web dan layari:  
**https://biz-track-eight.vercel.app/**

![Halaman Log Masuk BizTrack](screenshots/01_login.png)

### Langkah Log Masuk
1. Masukkan **Alamat E-mel** akaun berdaftar Puan Hana.
2. Masukkan **Kata Laluan** (klik ikon mata di sebelah kanan untuk melihat atau menyembunyikan kata laluan).
3. Klik butang **Sign In**.
4. Sistem akan membawa Puan Hana terus ke **Dashboard**.

### Langkah Log Keluar
1. Klik pada nama/avatar Puan Hana di bahagian **kanan atas** skrin.
2. Pilih **Sign Out**.
3. Sentiasa log keluar jika menggunakan komputer kongsi.

---

## 3. Navigasi Asas & Pemilih Cawangan

- **Menu Sisi Kiri (Sidebar):** Mengandungi pautan pantas ke *Dashboard*, *Manage* (Teachers, Classes, Students), *Finance* (Payments, Expenses, Reports), dan *Administration* (Business Settings, Branch Management, Analytics, Data Imports).
  *(Nota: Menu **System Health** adalah khas untuk pembangun sistem sahaja dan tidak dipaparkan kepada pengguna operasi biasa.)*
- **Pemilih Cawangan Global (Branch Selector)** di bahagian atas skrin:
  - Pilih **All Branches** untuk melihat gabungan keseluruhan perniagaan.
  - Pilih **Pauh Jaya** atau **Kelisa Emas** untuk menapis paparan mengikut cawangan tertentu sahaja.

![Pemilih Cawangan di Bahagian Atas](screenshots/02_branch_selector.png)

---

## 4. Panduan Modul Utama BizTrack

### A. Dashboard (Papan Pemuka)
**Dashboard** memberikan gambaran ringkas kesihatan operasi dan kewangan bulan semasa:
- **Active Students:** Jumlah pelajar aktif (mengikut penapis cawangan yang dipilih).
- **Teachers:** Jumlah guru yang ditugaskan (jika *All Branches* dipilih, semua 21 profil guru dikira; jika cawangan dipilih, hanya guru cawangan tersebut dikira).
- **Active Classes:** Jumlah kelas berstatus aktif.
- **Monthly Revenue:** Jumlah kutipan bayaran berstatus **Paid** pada bulan semasa.
- **Outstanding Payments:** Jumlah bayaran berstatus **Pending** pada bulan semasa.
- **Graf Revenue Overview:** Perbandingan aliran 6 bulan **Income** vs **Expenses**.
- **This Month & Today's Focus:** Ringkasan untung bersih bulan semasa serta peringatan jika ada rekod gaji yang perlu diselaraskan (*Reconcile Expenses*).

![Paparan Dashboard BizTrack](screenshots/05_dashboard.png)

---

### B. Students (Pelajar)
Menguruskan semua rekod pelajar pusat tuisyen.

**Cara Menambah Pelajar Baharu:**
1. Buka menu **Students** → klik **Add Student**.
2. Isi **Name** (wajib), pilih **Branch** (jika *multi-branch*), masukkan **Phone**, **Email**, pilih **Class**, **Monthly Fee**, dan **Status** (`Active` / `Inactive`).
3. Klik **Save** / **Create**.

**Cara Memindahkan Pelajar ke Cawangan Lain (Puan Hana / Admin sahaja):**
1. Klik ikon **Transfer** pada baris pelajar.
2. Pilih cawangan baharu dan kelas baharu di cawangan tersebut, kemudian sahkan.

**Sejarah Pembayaran Pelajar:**
- Klik pada nombor invois atau ikon sejarah pada baris pelajar untuk melihat semua rekod bayaran dan membuka fail PDF invois.

*(Nota Semakan: Fungsi paparan dan carian pelajar telah disahkan secara langsung, manakala operasi tambah/edit/padam/pindah pelajar di persekitaran pengeluaran belum diuji dengan penulisan data sebenar semasa audit baca-sahaja.)*

---

### C. Classes (Kelas)
Menguruskan senarai kelas mengikut cawangan.

**Cara Mencipta atau Mengemas Kini Kelas:**
1. Buka **Classes** → klik **Add Class** (atau ikon **Edit** pada kelas sedia ada).
2. Pilih **Branch** (wajib jika berbilang cawangan), masukkan **Class Name** (wajib), pilih **Teacher** (senarai guru ditapis mengikut cawangan), masukkan **Monthly Fee**, **Max Capacity**, dan **Status** (`Active` / `Archived`).
3. Klik **Save**.

![Paparan Modul Classes BizTrack](screenshots/06_classes.png)
*(Nota Semakan: Paparan senarai kelas dan penapisan guru telah disahkan secara langsung, manakala operasi cipta/edit/padam kelas belum diuji dengan penulisan data sebenar di persekitaran pengeluaran semasa audit baca-sahaja.)*

---

### D. Teachers (Guru) & Tugasan Pelbagai Cawangan

> [!IMPORTANT]
> **Kuasa Khas Puan Hana:** Hanya akaun **Puan Hana** yang dibenarkan menambah guru, mengedit profil guru, melihat atau mengedit maklumat **gaji**, dan mengurus **tugasan cawangan guru**. Staf Cawangan hanya boleh melihat senarai nama & peranan guru di cawangan mereka sahaja.

#### Prinsip Penting: Satu Profil Guru untuk Pelbagai Cawangan
Seorang guru hanya mempunyai **SATU profil** dalam BizTrack walaupun mengajar di kedua-dua cawangan. Puan Hana **tidak perlu** mencipta dua rekod guru yang sama.

#### Contoh Bergambar 4 Senario Tugasan Cawangan Guru
Apabila Puan Hana klik **Add Teacher** atau **Edit** pada seorang guru (contoh: *Cikgu Auni*), bahagian **Branch Assignments** memaparkan kotak semak (*checkbox*):

| Senario | Pilihan Kotak Semak | Kesan Paparan Direktori |
|---|---|---|
| **1. Pauh Jaya Sahaja** | `[✓] Pauh Jaya` · `[ ] Kelisa Emas` | Guru muncul di penapis & staf **Pauh Jaya sahaja**. Tidak kelihatan oleh staf Kelisa Emas. |
| **2. Kelisa Emas Sahaja** | `[ ] Pauh Jaya` · `[✓] Kelisa Emas` | Guru muncul di penapis & staf **Kelisa Emas sahaja**. Tidak kelihatan oleh staf Pauh Jaya. |
| **3. Kedua-dua Cawangan** | `[✓] Pauh Jaya` · `[✓] Kelisa Emas` | Profil tunggal guru memaparkan lencana **Pauh Jaya** & **Kelisa Emas**, dan muncul di **kedua-dua** direktori cawangan tanpa rekod pendua. |
| **4. Tiada Cawangan (Sementara)** | `[ ] Pauh Jaya` · `[ ] Kelisa Emas` | Guru ditanda `—` (belum ditugaskan). Hanya Puan Hana dapat melihatnya; **tidak didedahkan** kepada mana-mana Staf Cawangan. |

> [!NOTE]
> Tugasan cawangan **hanya** mengawal keterlihatan guru mengikut cawangan. Pengiraan gaji, jenis gaji, jumlah gaji, dan rekod pembayaran gaji kekal diuruskan secara berasingan oleh Puan Hana.

![Paparan Staf Cawangan Apabila Tiada Guru Ditugaskan](screenshots/04_staff_empty_state.png)
*(Contoh paparan apabila tiada guru ditugaskan ke cawangan staf — Staf Cawangan melihat paparan neutral tanpa butang tambah/edit/gaji.)*

---

### E. Branches (Cawangan)
Hanya boleh diakses oleh **Puan Hana / Admin**.
1. Tab **Branches:** Lihat senarai cawangan, tambah cawangan baharu (**Add Branch**), atau kemas kini nama & status aktif (**Edit**). *(Nota: Cawangan boleh dinyahaktifkan, tetapi tiada fungsi padam cawangan di UI.)*
2. Tab **Staff Assignments:** Tetapkan cawangan untuk setiap pengguna berstatus **Staff** supaya akaun staf tersebut dikunci ke cawangan yang betul.

![Pengurusan Cawangan & Tugasan Staf](screenshots/03_branch_management.png)

---

### F. Payments (Pembayaran & Invois PDF)
1. Buka **Payments** → klik **Add Payment**.
2. Pilih **Student**, masukkan **Amount** (> 0), **Payment Date**, **Month/Year**, **Payment Method**, **Status** (`Paid`, `Pending`, atau `Cancelled`), dan **Reference Number**.
3. **(Pilihan) Lampirkan Invois PDF:** Muat naik fail `.pdf` (saiz maksimum **5 MB**). Fail disimpan secara peribadi dan hanya boleh dibuka melalui pautan selamat sementara (sah selama 5 minit).
4. Gunakan kotak carian atau penapis status (`All`, `Paid`, `Pending`, `Cancelled`) untuk menyemak rekod.

![Paparan Modul Payments BizTrack](screenshots/07_payments.png)
*(Nota Semakan: Paparan senarai pembayaran dan kawalan akses baca-sahaja telah disahkan, manakala proses simpan rekod bayaran dan muat naik invois PDF belum diuji dengan penulisan data sebenar di persekitaran pengeluaran semasa audit baca-sahaja.)*

---

### G. Expenses (Perbelanjaan & Penyelarasan Gaji)
1. Buka **Expenses** → klik **Add Expense**.
2. Pilih **Branch** (jika berbilang cawangan), **Category**, masukkan **Description**, **Amount**, dan **Date**.
3. **Kategori `Salary` & Penyelarasan (Puan Hana sahaja):**
   - Hanya Puan Hana dapat melihat kategori `Salary` dan perbelanjaan berkaitan gaji.
   - Jika terdapat amaran **Unresolved Salary Expenses**, klik **Reconcile** untuk menandakan sama ada ia berkait dengan rekod pembayaran guru (*linked duplicate* supaya tidak dikira dua kali) atau perbelanjaan gaji kendiri (*standalone*).

*(Nota Semakan: Pengasingan perbelanjaan gaji dan peraturan laporan telah disahkan melalui kod dan pengiraan pangkalan data, manakala cipta/edit/padam/selaras perbelanjaan baharu belum diuji dengan penulisan data sebenar di persekitaran pengeluaran semasa audit baca-sahaja.)*

---

### H. Reports (Laporan Kewangan)
1. Buka **Reports**.
2. Gunakan penapis di bahagian atas: **Year**, **Month**, **Class**, **Teacher**, **Payment Status** (lalai: `Paid`), serta **Pemilih Cawangan** di bar atas.
3. Semak kad KPI: **Total Income**, **Total Expenses** (disahkan), dan **Net Profit**.
4. Klik **Print Report** untuk mencetak atau menyimpan laporan ke PDF melalui dialog cetakan pelayar.

> [!WARNING]
> **Makluman Penapis Laporan:** Jika Puan Hana menapis mengikut **Class** atau **Teacher** tertentu, **Total Expenses** akan dipaparkan sebagai **RM 0.00** kerana perbelanjaan operasi tidak dipecahkan mengikut kelas atau guru individu. Selain itu, jika menapis **Payment Status = Pending**, jumlah bayaran tertunggak akan dipaparkan di bawah kad *Total Income*.

---

### I. Analytics (Analitik) — Makluman Had Semasa
> [!CAUTION]
> **Syor Penting:** Modul **Analytics** buat masa ini **tidak** mengambil kira penapis cawangan dan **tidak** memasukkan rekod pembayaran gaji guru (`staff_payments`) dalam pengiraan perbelanjaan. Oleh itu, gunakan **Dashboard** dan **Reports** sebagai sumber rasmi angka kewangan dan untung bersih.

---

### J. Data Imports (Import Data) — Makluman Had Semasa
> [!CAUTION]
> **Jangan Gunakan Import CSV Buat Masa Ini:** Wizard **Data Imports** buat masa ini hanya menghantar 5 baris pratonton sahaja dan tidak menyokong pemetaan pelajar (`customer_id`) secara penuh. Sila rekodkan pelajar dan pembayaran baharu secara terus melalui modul **Students** dan **Payments**.

---

### K. Business Settings (Tetapan Perniagaan)
1. Buka **Business Settings** (atau melalui menu profil → *Business Settings*).
2. Puan Hana boleh melaraskan **Business Template** (`Tuition Centre`, `Gym`, `Workshop`), **Default Currency** (`MYR`), **Brand Color**, dan modul yang diaktifkan.
3. Klik **Save** (halaman akan dimuat semula secara automatik untuk menerapkan perubahan).
*(Nota Semakan: Pilihan tetapan perniagaan disahkan melalui semakan kod; perubahan tetapan tidak ditulis ke persekitaran pengeluaran semasa audit baca-sahaja.)*

---

### L. My Profile (Profil Saya)
1. Klik nama Puan Hana di kanan atas → **My Profile**.
2. Kemas kini **Full Name**, **Phone Number**, **Job Title**, **Time Zone**, dan **Language**, lalu klik **Save Changes**.
3. Untuk menukar kata laluan, gunakan bahagian **Change Password** (minimum 6 aksara) dan klik **Update Password**.
*(Nota: Muat naik gambar profil belum diaktifkan buat masa ini.)*

---

## 5. Aliran Kerja Harian Praktikal

1. **Mulakan Hari di Dashboard:** Pilih **All Branches** untuk melihat prestasi keseluruhan, kemudian semak **Pauh Jaya** dan **Kelisa Emas** secara berasingan. Perhatikan kotak *Today's Focus* jika ada bayaran tertunggak atau gaji yang perlu diselaraskan.
2. **Daftar Pelajar Baharu:** Buka **Students** → **Add Student** → pilih cawangan & kelas → simpan.
3. **Tambah & Tugaskan Guru:** Buka **Teachers** → **Add Teacher** → isi butiran & gaji → tandakan cawangan mengajar di **Branch Assignments** → simpan.
4. **Rekod Bayaran Pelajar:** Buka **Payments** → **Add Payment** → pilih pelajar → muat naik invois PDF (jika ada) → tetapkan status `Paid` (atau `Pending` jika belum bayar).
5. **Rekod Perbelanjaan:** Buka **Expenses** → **Add Expense** → pilih cawangan & kategori → simpan.
6. **Semak Tunggakan:** Di **Dashboard** (kad *Outstanding Payments*) atau di **Payments** (tapis status **Pending**).
7. **Semak Laporan Bulanan:** Buka **Reports** → pilih Tahun & Bulan → pastikan Status = **Paid** → semak mengikut cawangan di Pemilih Cawangan atas → klik **Print Report**.

---

## 6. Penjelasan Penting Mengenai Hak Akses & Cawangan

- **Perbezaan Perniagaan (*Business*) dan Cawangan (*Branch*):** Perniagaan ialah organisasi induk (**PUSAT TUISYEN AKADEMIK MEGA**), manakala Cawangan ialah lokasi operasi di bawahnya (**Pauh Jaya** dan **Kelisa Emas**).
- **Perbezaan Puan Hana / Admin dan Staf Cawangan:**
  - **Puan Hana** mempunyai akses penuh merentas semua cawangan serta akses eksklusif kepada maklumat **gaji guru**, **perbelanjaan gaji**, dan **tugasan cawangan guru**.
  - **Staf Cawangan** dikunci pada satu cawangan sahaja (ikon kunci dipaparkan di pemilih cawangan atas).
- **Mengapa Sesetengah Guru Tidak Muncul di Direktori Cawangan?**
  - Hanya guru yang ditugaskan ke cawangan tersebut (sama ada cawangan itu sahaja atau kedua-dua cawangan) akan muncul kepada Staf Cawangan. Guru yang **belum ditugaskan** (`—`) tidak didedahkan kepada mana-mana Staf Cawangan.
- **Mengapa Maklumat Gaji Disekat?**
  - Polisi privasi gaji (Migrasi 08) menguatkuasakan sekatan di peringkat pangkalan data supaya hanya UID akaun Puan Hana sahaja yang boleh melihat jumlah gaji, jenis gaji, dan rekod pembayaran gaji.
- **Cara Mengelak Rekod Pendua:**
  - Sebelum menambah guru baharu, cari nama guru tersebut dalam senarai **Teachers**. Jika sudah wujud, klik **Edit** dan tandakan cawangan tambahan tanpa mencipta profil baharu.

---

## 7. Penyelesaian Masalah (Troubleshooting)

| Masalah | Punca Biasa & Langkah Penyelesaian |
|---|---|
| **Tidak dapat log masuk** | Semak e-mel dan kata laluan (gunakan ikon mata). Pastikan tiada ruang kosong di hujung e-mel. |
| **Lupa kata laluan** | Klik **Forgot Password?** di halaman log masuk, masukkan e-mel, dan ikut pautan dalam e-mel yang dihantar. |
| **Halaman tidak dimuatkan** | Segarkan semula (*refresh* `Ctrl+R` / `F5`) dan pastikan sambungan internet stabil. |
| **Guru tidak muncul di cawangan** | Buka **Teachers** sebagai Puan Hana, klik **Edit** pada guru tersebut, dan pastikan kotak semak cawangan berkenaan ditanda di **Branch Assignments**. |
| **Tidak boleh edit guru / tugasan cawangan** | Pastikan Puan Hana log masuk menggunakan akaun rasmi Puan Hana (bukan akaun staf cawangan). |
| **Bayaran tidak muncul dalam Laporan** | Semak penapis **Year**, **Month**, **Payment Status** (pastikan `Paid`), dan **Pemilih Cawangan** di bahagian atas skrin. |
| **Jumlah Analytics berbeza dengan Reports** | Modul *Analytics* belum menyokong penapis cawangan & payroll. Rujuk **Dashboard** dan **Reports** untuk angka rasmi. |
| **Sesi tamat (*Session expired*)** | Log masuk semula di `https://biz-track-eight.vercel.app/login`. |

> **Bila Perlu Menghubungi Sokongan:** Jika ralat merah kekal selepas muat semula halaman, atau jika berlaku percanggahan rekod kewangan, hubungi pentadbir sistem sebelum membuat pemadaman rekod.

---

## 8. Soalan Lazim (FAQ)

1. **Jika Cikgu Auni mengajar di Pauh Jaya dan Kelisa Emas, perlukah saya cipta dua akaun/profil untuk beliau?**  
   Tidak perlu. Cipta **satu** profil sahaja dan tandakan kedua-dua kotak semak **Pauh Jaya** dan **Kelisa Emas** di *Branch Assignments*.
2. **Adakah tugasan Pelbagai Cawangan mengubah pengiraan gaji guru?**  
   Tidak. Pengiraan gaji, jenis gaji, dan rekod pembayaran gaji kekal bebas seperti biasa.
3. **Bolehkah Staf Cawangan melihat gaji guru atau menukar tugasan cawangan?**  
   Tidak boleh. Kedua-duanya disekat sepenuhnya di peringkat pangkalan data.
4. **Mengapa Staf Kelisa Emas melihat "No teachers assigned" tanpa butang Tambah Guru?**  
   Ini adalah paparan normal apabila tiada guru ditugaskan ke Kelisa Emas lagi. Hanya Puan Hana boleh menugaskan guru ke cawangan tersebut.

---

## 9. Glosari Istilah

- **Dashboard:** Papan pemuka utama yang menunjukkan ringkasan KPI dan kewangan bulan semasa.
- **Business (Perniagaan):** Akaun organisasi utama (contoh: *Pusat Tuisyen Akademik Mega*).
- **Branch (Cawangan):** Lokasi operasi di bawah perniagaan (contoh: *Pauh Jaya*, *Kelisa Emas*).
- **Outstanding:** Bayaran yuran pelajar yang masih berstatus *Pending* (belum dibayar).
- **Net Profit (Untung Bersih):** Jumlah kutipan (*Paid*) ditolak jumlah perbelanjaan disahkan (termasuk gaji guru).
- **Assignment (Tugasan Cawangan):** Penetapan cawangan tempat seseorang guru mengajar.
- **Admin:** Pengguna pengurusan peringkat perniagaan.
- **Branch Staff (Staf Cawangan):** Pengguna operasi yang aksesnya dikunci kepada satu cawangan sahaja.
- **RLS (Row Level Security):** Kawalan keselamatan automatik di pangkalan data yang memastikan setiap pengguna hanya dapat melihat data yang dibenarkan sahaja.

---

## 10. Sokongan & Hubungi Kami

Jika Puan Hana memerlukan bantuan penggunaan BizTrack, menghadapi masalah teknikal atau ingin melaporkan sebarang isu, sila hubungi pihak Khai Space melalui saluran berikut:

- **Sokongan Aplikasi:** Khai Space
- **E-mel:** [hello@khaispace.com](mailto:hello@khaispace.com)
- **Telefon / WhatsApp:** 0187604289
