# Manual Pengguna BizTrack (Sistem Pengurusan Multi-Cawangan)
## Panduan Lengkap Operasi Pusat Tuisyen (Versi 1.0)
**Pelanggan:** PUSAT TUISYEN AKADEMIK MEGA  
**Cawangan Operasi:** Cawangan Pauh Jaya & Cawangan Kelisa Emas  
**URL Sistem (Produksi):** [https://biz-track-eight.vercel.app/](https://biz-track-eight.vercel.app/)  
**Penyedia Sokongan Sistem:** Khai Space (`hello@khaispace.com`)  
**Tarikh Kemas Kini:** November 2026 | **Versi Dokumen:** 1.0 (Customer Polish Release)

---

## 1. Pengenalan Kepada BizTrack

Selamat datang ke **Sistem Pengurusan BizTrack** bagi **PUSAT TUISYEN AKADEMIK MEGA**.

BizTrack ialah platform berasaskan awan (*cloud-based management system*) moden yang direka khas untuk menyelaraskan urusan operasi harian pusat tuisyen. Melalui peningkatan sistem terbaharu, BizTrack kini menyokong **Pengurusan Multi-Cawangan (*Multi-Branch Management*)**, membolehkan pihak pengurusan mengendalikan pelbagai premis fizikal di bawah satu bumbung perniagaan yang bersepadu.

### Objektif & Manfaat Sistem Multi-Cawangan

1. **Pengasingan Data yang Selamat (*Branch Data Isolation*)**:
   Staf di cawangan setempat hanya melihat, mendaftar, dan menguruskan rekod pelajar serta kelas di cawangan mereka sahaja. Ini memastikan kerahsiaan maklumat peribadi dan ketepatan operasi harian.
2. **Fleksibiliti Kawalan Pentadbir (*Centralized Admin Oversight*)**:
   Pihak pentadbir (Puan Hana) mempunyai keupayaan untuk memantau prestasi keseluruhan pusat tuisyen secara serentak (*All Branches*) atau menyaring data mengikut cawangan tertentu (*Pauh Jaya* atau *Kelisa Emas*) dengan satu klik.
3. **Penyelarasan Rekod Kewangan & Yuran**:
   Kutipan yuran direkodkan secara tepat mengikut cawangan asal tanpa mengganggu rekod perakaunan lampau, walaupun pelajar berpindah cawangan pada masa hadapan.
4. **Penyimpanan Digital Invois & Resit Rasmi**:
   Setiap transaksi yuran boleh dilampirkan bersama salinan dokumen PDF resit bayaran yang selamat dan boleh diakses pada bila-bila masa.

---

## 2. Panduan Pantas (Quick Start Guide)

Bahagian ini menyediakan panduan ringkas 7-langkah bagi membantu pengguna memulakan tugasan harian dengan pantas.

### A. Panduan Pantas Untuk Staf Cawangan (*Staff Quick Start*)

1. **Buka Sistem BizTrack**: Layari URL rasmi [https://biz-track-eight.vercel.app/](https://biz-track-eight.vercel.app/) menggunakan pelayar Chrome atau Edge.
2. **Log Masuk**: Masukkan alamat emel cawangan anda (`akademikmega.pauhjaya@gmail.com` atau `akademikmega.kelisaemas@gmail.com`) dan kata laluan.
3. **Sahkan Cawangan Anda**: Periksa penunjuk cawangan di bahagian atas skrin (*Topbar*). Pastikan cawangan anda dipaparkan dengan betul berserta ikon mangga kunci (*Lock*).
4. **Urus Rekod Pelajar**: Buka menu **Students** untuk menyemak senarai pelajar berdaftar, mencari pelajar, atau mendaftarkan pelajar baharu cawangan anda.
5. **Urus Maklumat Kelas**: Buka menu **Classes** untuk meneliti senarai kelas aktif, had kapasiti bilik darjah, dan guru bertugas.
6. **Rekod & Semak Bayaran Yuran**: Buka menu **Payments** untuk merekodkan yuran yang diterima, menyemak resit invois PDF, atau memantau bayaran tertunggak.
7. **Log Keluar (*Sign Out*)**: Setelah selesai bertugas di kaunter, klik kad profil di sudut kiri bawah bar sisi dan klik **Sign Out** untuk menamatkan sesi dengan selamat.

---

### B. Panduan Pantas Untuk Pentadbir (*Admin Quick Start — Puan Hana*)

1. **Log Masuk Pentadbir**: Buka halaman log masuk dan gunakan akaun pentadbir Puan Hana.
2. **Pilih Paparan Cawangan**: Gunakan menu lepaspancar di bar atas untuk memilih cawangan yang ingin dipantau (**All Branches**, **Pauh Jaya**, atau **Kelisa Emas**).
3. **Tinjau Papan Pemuka (*Dashboard*)**: Semak ringkasan kutipan yuran bulanan (*Collection*), tunggakan (*Outstanding*), bilangan pelajar, serta perbelanjaan bisnes.
4. **Pantau Pelajar & Kelas Rentas Cawangan**: Semak rekod pelajar dan jadual kelas bagi mana-mana cawangan fizikal dengan mudah.
5. **Semak Lejar Kewangan & Invois**: Teliti rekod bayaran yuran bulanan dan buka dokumen resit PDF yang dimuat naik oleh staf cawangan.
6. **Urus Cawangan & Penugasan Staf**: Sekiranya terdapat pertukaran premis atau pertukaran staf, buka menu **Branches** untuk mengemas kini maklumat cawangan fizikal dan penugasan staf (*Staff Assignments*).
7. **Log Keluar (*Sign Out*)**: Klik kad profil di sudut kiri bawah bar sisi dan pilih **Sign Out** setelah urusan pentadbiran selesai.

---

## 3. Mengakses Sistem BizTrack

### A. Alamat URL Sistem
Sistem BizTrack boleh diakses melalui sebarang pelayar web moden (seperti Google Chrome, Microsoft Edge, Mozilla Firefox, atau Safari) pada komputer riba, komputer meja, mahupun telefon pintar melalui pautan:

> **URL Rasmi Produksi:** [https://biz-track-eight.vercel.app/](https://biz-track-eight.vercel.app/)

![Borang Log Masuk BizTrack](./images/login_password_hidden.png)
*Rajah 3.1: Paparan Halaman Log Masuk BizTrack dengan fungsi Papar/Sembunyi Kata Laluan.*

---

### B. Langkah Log Masuk (Login)
1. Buka pelayar web dan layari `https://biz-track-eight.vercel.app/login`.
2. Masukkan alamat emel rasmi akaun anda pada kotak **Email Address**.
3. Masukkan kata laluan pada kotak **Password**.
4. **Ciri Papar / Sembunyi Kata Laluan (*Show/Hide Password*)**:
   - Secara lalai, kata laluan bertopeng (*masked* `••••••••`).
   - Klik **ikon mata (*Eye*)** di sebelah kanan kotak kata laluan untuk melihat teks yang ditaip bagi mengelakkan kesilapan ejaan.
   - Klik semula **ikon mata palang (*EyeOff*)** untuk menyembunyikannya semula.
5. Klik butang **Sign In** untuk memasuki sistem.

![Kata Laluan Dipaparkan](./images/login_password_revealed.png)
*Rajah 3.2: Butang toggle membolehkan semakan kata laluan dibuat secara selamat.*

---

### C. Langkah Log Keluar (Logout)
1. Pada bar navigasi sebelah kiri, perhatikan bahagian bawah menu.
2. Klik pada kad profil anda (**My Profile**).
3. Klik butang **Sign Out** untuk menamatkan sesi dengan selamat.
4. Sentiasa pastikan anda log keluar sekiranya menggunakan komputer perkongsian di kaunter cawangan.

---

### D. Panduan Penetapan Semula Kata Laluan (*Forgot Password*)
Sekiranya anda terlupa kata laluan akaun:
1. Pada halaman log masuk, klik pautan **Forgot password?**.
2. Masukkan alamat emel akaun yang berdaftar.
3. Klik butang **Send Reset Link**.
4. Buka peti masuk emel anda, klik pautan keselamatan yang dihantar oleh sistem, dan tetapkan kata laluan baharu anda.

---

## 4. Memahami Peranan Pengguna & Hak Akses

Sistem BizTrack menguatkuasakan kawalan keselamatan berasaskan peranan (*Role-Based Access Control - RBAC*). Setiap pengguna mempunyai skop tanggungjawab dan sempadan capaian data yang jelas:

```
┌────────────────────────────────────────────────────────┐
│                   PERANAN PENGGUNA                     │
├──────────────────────────┬─────────────────────────────┤
│   ADMIN (Puan Hana)      │    STAFF (Cawangan)         │
│   • Semua Cawangan       │    • Terkunci pada cawangan │
│   • Pengurusan Staf      │    • Operasi Pelajar/Kelas  │
│   • Tetapan Bisnes       │    • Rekod Bayaran Tempatan │
└──────────────────────────┴─────────────────────────────┘
```

### A. Peranan Admin — Puan Hana
- **Capaian Luas**: Mempunyai akses kepada cawangan **Pauh Jaya**, cawangan **Kelisa Emas**, serta mod agregat **All Branches**.
- **Penukar Cawangan (*Branch Switcher*)**: Bebas menukar pandangan cawangan pada bila-bila masa melalui menu lepaspancar di bar atas.
- **Pengurusan Cawangan & Staf**: Boleh menguruskan nama cawangan dan menetapkan staf bertugas di halaman pentadbiran cawangan.
- **Pengurusan Pentadbiran Bisnes**: Mempunyai capaian kepada modul pentadbiran utama iaitu **Branches** (pengurusan cawangan & agihan staf) dan **Settings** (tetapan bisnes). Modul tambahan peringkat bisnes seperti **Analytics** (analisis agregat bisnes) dan **Data Imports** (import fail CSV induk) turut boleh diakses melalui bar sisi pentadbiran, namun operasi harian cawangan difokuskan sepenuhnya melalui modul *Dashboard*, *Students*, *Classes*, *Payments*, dan *Branches*.

### B. Peranan Staff — Staf Pauh Jaya & Staf Kelisa Emas
- **Terkunci Pada Cawangan (*Branch Locked*)**: 
  - Akaun `akademikmega.pauhjaya@gmail.com` dikunci secara automatik pada cawangan **Pauh Jaya**.
  - Akaun `akademikmega.kelisaemas@gmail.com` dikunci secara automatik pada cawangan **Kelisa Emas**.
- **Penunjuk Cawangan Statik**: Penunjuk cawangan di bar atas memaparkan nama cawangan berserta **ikon mangga kunci (*Lock*)**. Staf tidak boleh menukar cawangan.
- **Pengasingan Menyeluruh**: Staf langsung tidak dapat melihat, menyunting, mahupun mencari data pelajar, kelas, atau bayaran cawangan lain.
- **Sekatan Pentadbiran**: Staf tidak mempunyai akses kepada tetapan bisnes, penambahan cawangan, mahupun pelantikan peranan staf lain.

---

## 5. Papan Pemuka (Dashboard) & Analisis Kewangan

Papan Pemuka (*Dashboard*) memberikan ringkasan pantas mengenai status operasi dan prestasi pusat tuisyen dalam satu paparan visual yang kemas.

![Papan Pemuka BizTrack](./images/e2e_07_dashboard.png)
*Rajah 5.1: Antara muka Papan Pemuka BizTrack dengan ringkasan prestasi bulanan.*

### Memahami Angka Cawangan vs. Angka Keseluruhan Bisnes

Sistem BizTrack mengasingkan metrik kepada dua kategori penting:

| Kad Metrik Papan Pemuka | Sifat Data | Penerangan Operasi |
| :--- | :--- | :--- |
| **Total Students** | Mengikut Cawangan | Memaparkan bilangan pelajar aktif yang berdaftar di cawangan yang sedang dipilih (atau jumlah keseluruhan jika mod *All Branches* dipilih oleh Admin). |
| **Total Classes** | Mengikut Cawangan | Menunjukkan jumlah kelas aktif yang dijalankan di premis cawangan tersebut. |
| **Monthly Collection** | Mengikut Cawangan | Jumlah kutipan bayaran yuran pelajar (berstatus `Paid` — bayaran telah diterima dan disahkan) di cawangan berkaitan bagi bulan semasa. |
| **Outstanding Payment** | Mengikut Cawangan | Jumlah yuran pelajar yang belum diterima atau sedang menunggu pengesahan (berstatus `Pending`) bagi cawangan berkaitan. |
| **Monthly Expenses** | **Keseluruhan Bisnes (*Business-Wide*)** | Perbelanjaan operasi (seperti sewa, utiliti, elaun guru, dan pemasaran) diuruskan di peringkat akaun bisnes induk dan dipaparkan secara konsisten. |
| **Net Profit** | **Keseluruhan Bisnes (*Business-Wide*)** | Untung bersih bisnes dikira berdasarkan jumlah kutipan tolak perbelanjaan operasi bisnes. |

---

## 6. Pengurusan Cawangan (Khusus Admin)

Halaman ini hanya boleh diakses oleh pengguna bertaraf **Admin** (Puan Hana).

![Pengurusan Cawangan](./images/creator_branch_management.png)
*Rajah 6.1: Senarai cawangan fizikal yang aktif di bawah Pusat Tuisyen Akademik Mega.*

### A. Memilih & Bertukar Cawangan di Bar Atas (*Topbar*)
1. Pada bahagian atas skrin di sebelah kanan logo bisnes, klik pada butang pilihan cawangan (contoh: **All Branches** atau **Pauh Jaya**).
2. Pilih cawangan yang ingin disemak.
3. Seluruh paparan sistem (pelajar, kelas, dan kutipan bayaran) akan diselaraskan serta-merta mengikut cawangan yang dipilih.

![Penapis Cawangan Bar Atas](./images/branch_selector_open.png)
*Rajah 6.2: Menu lepaspancar bagi pemilihan cawangan aktif.*

### B. Menetapkan Staf ke Cawangan Fizikal
1. Buka menu **Branches** pada bar sisi kiri.
2. Klik tab **Staff Assignments**.
3. Senarai nama staf dan emel berdaftar akan dipaparkan.
4. Pilih cawangan fizikal yang bersesuaian pada menu lepaspancar bagi setiap staf.
5. Perubahan ini disimpan secara automatik dan berkuat kuasa serta-merta pada akaun staf berkenaan.

![Agihan Cawangan Staf](./images/staff_assignments.png)
*Rajah 6.3: Antara muka penetapan staf ke cawangan fizikal Pauh Jaya atau Kelisa Emas.*

---

<div class="page-break"></div>

## 7. Pengurusan Pelajar (Students Management)

Modul **Students** membolehkan pendaftaran maklumat peribadi pelajar, penetapan yuran, dan pengagihan ke kelas yang bersesuaian.

![Senarai Pelajar Cawangan Pauh Jaya](./images/students_pauh_jaya.png)
*Rajah 7.1: Senarai rekod pelajar aktif di cawangan Pauh Jaya.*

### A. Melihat Rekod Pelajar
- Apabila berada di cawangan Pauh Jaya, hanya pelajar Pauh Jaya yang dipaparkan.
- Gunakan kotak carian (**Search**) untuk mencari pelajar mengikut nama penuh.

### B. Menambah Pelajar Baharu
1. Klik butang biru **+ Add Student** di bahagian atas kanan.
2. Lengkapkan borang pendaftaran:
   - **Student Name**: Nama penuh pelajar.
   - **Phone**: Nombor telefon ibu bapa atau penjaga.
   - **Email**: Emel penjaga atau pelajar.
   - **Branch**: Cawangan tempat pelajar mendaftar. (Bagi akaun Staf, cawangan dipilih secara automatik mengikut cawangan staf).
   - **Monthly Fee (RM)**: Kadar yuran bulanan pelajar.
   - **Assign Class**: Pilih kelas yang bersesuaian. (Sistem hanya memaparkan kelas yang berada di cawangan yang sama).
   - **Status**: Pilih `Active` bagi pelajar semasa.
3. Klik butang **Save Student**.

> [!IMPORTANT]
> **Kawalan Integriti Rentas Cawangan (*Cross-Branch Guard*)**:
> Pelajar cawangan Pauh Jaya TIDAK BOLEH dimasukkan ke dalam kelas cawangan Kelisa Emas. Sistem BizTrack menapis senarai kelas secara automatik demi mengelakkan kekeliruan jadual.

---

<div class="page-break"></div>

## 8. Pengurusan Kelas (Classes Management)

Modul **Classes** digunakan untuk menyusun jadual subjek, menetapkan guru bertugas, dan mengawal kapasiti enrolmen bilik darjah.

![Senarai Kelas BizTrack](./images/e2e_05_classes.png)
*Rajah 8.1: Jadual pengurusan kelas cawangan beserta bilangan pelajar dan kadar yuran.*

### A. Menambah Kelas Baharu
1. Navigasi ke menu **Classes** pada bar sisi kiri.
2. Klik butang **+ Add Class**.
3. Isi butiran kelas:
   - **Class Name**: Contohnya *Matematik Tingkatan 4 SPM*.
   - **Branch**: Pilih premis cawangan fizikal tempat kelas diadakan.
   - **Teacher**: Pilih nama guru / tutor yang mengajar.
   - **Monthly Fee (RM)**: Yuran standard bagi kelas ini.
   - **Max Students**: Had kapasiti maksimum bilik kelas (contoh: 20 orang).
   - **Description**: Maklumat tambahan mengenai waktu atau sukatan.
4. Klik **Save Class**.

---

## 9. Pertukaran Pelajar Antara Cawangan (Student Transfer)

BizTrack menyediakan aliran kerja khusus sekiranya pelajar berpindah premis cawangan (contohnya pelajar dari Pauh Jaya berpindah ke Kelisa Emas atas urusan pertukaran alamat keluarga).

![Pelajar Sebelum Pindah](./images/step2_testB_pauh_after_transfer.png)
*Rajah 9.1: Tindakan pemindahan cawangan pelajar melalui butang Transfer.*

### A. Bila Pemindahan Perlu Dilakukan?
Lakukan pemindahan hanya apabila pelajar bertukar pusat tuisyen secara rasmi ke premis cawangan fizikal yang lain. Jangan memadam rekod pelajar lama semata-mata untuk mendaftarkannya semula di cawangan baharu!

### B. Langkah Memindahkan Pelajar
1. Pada halaman **Students**, cari nama pelajar yang ingin dipindahkan.
2. Pada ruangan tindakan (*Actions*), klik **ikon dua anak panah (*Transfer*)**.
3. Kotak dialog pemindahan akan dibuka:
   - **Target Branch**: Pilih cawangan destinasi (contoh: *Kelisa Emas*).
   - **Target Class**: Pilih kelas baharu di cawangan destinasi, atau pilih `None (Assign later)` jika kelas belum ditentukan.
4. Klik butang **Transfer Student**.
5. Sistem akan memindahkan pelajar serta-merta. Pelajar kini akan muncul dalam senarai pelajar cawangan baharu.

![Pelajar Berjaya Dipindahkan](./images/step2_testB_transferred_kelisa.png)
*Rajah 9.2: Rekod pelajar kini berdaftar dengan selamat di cawangan destinasi.*

### C. Apa Yang Berlaku Kepada Kelas & Rekod Bayaran Lampau?
- **Penyelarasan Kelas**: Sekiranya anda memilih `None`, kelas lama pelajar di cawangan asal akan dikosongkan secara selamat bagi mengelakkan percanggahan data.
- **Kekekalan Rekod Bayaran Lampau (*Accounting Audit Trail*)**: 
  Semua rekod yuran yang telah dibayar oleh pelajar semasa di cawangan asal **KEKAL** tercatat di bawah cawangan asal tersebut. Pemindahan pelajar tidak akan memindahkan rekod kutipan wang yang telah masuk ke akaun bank cawangan asal pada bulan-bulan terdahulu.

---

## 10. Pengurusan Bayaran & Invois PDF (Payments)

Modul **Payments** merupakan pusat lejar bagi merekodkan penerimaan yuran pelajar, memantau tunggakan, serta menyimpan bukti bayaran digital.

![Pengurusan Bayaran BizTrack](./images/e2e_06_payments.png)
*Rajah 10.1: Lejar rekod bayaran yuran berserta pautan dokumen invois rasmi.*

### A. Merekod Bayaran Baharu
1. Klik menu **Payments** pada bar sisi kiri.
2. Klik butang **+ Record Payment**.
3. Lengkapkan maklumat transaksi:
   - **Student**: Pilih nama pelajar. (Pilihan pelajar ditapis secara automatik mengikut cawangan yang sedang dibuka).
   - **Month & Year**: Bulan dan tahun yuran berkaitan (contoh: *November 2026*).
   - **Amount (RM)**: Jumlah wang yang diterima.
   - **Payment Date**: Tarikh transaksi dibuat.
   - **Payment Method**: Pilih antara *Cash (Tunai)*, *Bank Transfer (Pindahan Bank)*, atau *Card (Kad)*.
   - **Status**: Status penerimaan bayaran yuran:
     - **Paid**: Bayaran telah diterima dan disahkan (*payment has been received and confirmed*).
     - **Pending**: Bayaran belum diterima atau sedang menunggu pengesahan transaksi (*payment has not yet been received or is awaiting confirmation*). Jangan tandakan Pending sekiranya bayaran telah disahkan terima.
   - **Reference Number**: No. rujukan transaksi bank / no. resit manual.

---

### B. Memuat Naik Fail Invois / Resit PDF
BizTrack menyokong lampiran dokumen PDF rasmi bagi setiap transaksi:
1. Pada borang bayaran, perhatikan bahagian **Attach Invoice (PDF)**.
2. Klik **Browse / Choose File** dan pilih fail resit dari peranti anda.
3. **Syarat Fail**:
   - Format wajib: **Fail PDF sahaja** (`.pdf`).
   - Saiz maksimum fail: **5 Megabytes (MB)**.
4. Klik **Save Payment**. Sistem akan memuat naik dan menyimpan fail secara selamat ke dalam storan peribadi (*secure storage*).

---

### C. Melihat, Mengganti & Memadam Invois
- **Melihat Invois**: Klik butang atau ikon fail PDF pada senarai bayaran. Dokumen akan dipaparkan dalam tab pelayar baharu melalui pautan selamat.
- **Mengganti Invois**: Buka rekod bayaran melalui butang *Edit*, klik *Replace Invoice*, pilih fail PDF baharu, dan simpan.
- **Memadam Invois**: Klik butang buang (*Remove*) pada fail lampiran sekiranya fail yang dimuat naik adalah salah.

---

## 11. Perbelanjaan Operasi Bisnes (Expenses)

Modul **Expenses** membolehkan perekodan kos-kos pengurusan harian seperti sewa premis, bil elektrik/air/internet, pembelian modul pelajaran, dan pembayaran elaun tenaga pengajar.

1. Buka menu **Expenses** pada bar sisi.
2. Klik **+ Add Expense**.
3. Masukkan tarikh, kategori belanja (*Rental, Utilities, Internet, Marketing, Salary, Equipment, Others*), butiran deskripsi, dan jumlah (RM).
4. Klik **Save Expense**.

> [!NOTE]
> Perbelanjaan diuruskan di peringkat bisnes induk (**PUSAT TUISYEN AKADEMIK MEGA**) untuk memudahkan penyediaan penyata untung rugi akhir tahun oleh pihak akauntan.

---

## 12. Masalah Lazim & Langkah Penyelesaian (Troubleshooting)

| Isu / Masalah | Punca Kebiasaan | Tindakan Penyelesaian |
| :--- | :--- | :--- |
| **Tidak boleh log masuk (*Invalid login credentials*)** | Emel atau kata laluan salah dieja. | 1. Semak ejaan emel dan huruf besar/kecil pada kata laluan.<br>2. Gunakan ikon mata (*Show Password*) untuk memastikan tiada kesilapan ruang kosong.<br>3. Gunakan pautan *Forgot password?* jika terlupa. |
| **Pelajar tidak muncul dalam senarai** | Cawangan yang dipilih salah. | 1. Semak penapis cawangan di bar atas (*Topbar*).<br>2. Jika anda Admin, pastikan anda telah memilih cawangan yang betul (contohnya pelajar didaftarkan di Kelisa Emas tetapi anda sedang melihat Pauh Jaya). |
| **Tidak boleh pilih kelas semasa daftar pelajar** | Kelas berada di cawangan yang berbeza. | Sistem menyekat pendaftaran pelajar ke kelas cawangan lain. Sila daftarkan kelas baharu bagi cawangan tersebut atau sahkan cawangan pelajar. |
| **Gagal memuat naik fail invois/resit** | Format fail salah atau saiz melebihi had. | Pastikan fail berformat `.pdf` dan saiz fail adalah di bawah 5MB. Tukar format imej `.jpg/.png` kepada PDF terlebih dahulu. |
| **Cawangan staf salah ditetapkan** | Penetapan belum dibuat oleh Admin. | Minta Puan Hana (Admin) membuka menu *Branches -> Staff Assignments* dan menyemak cawangan fizikal yang diberikan kepada akaun staf anda. |
| **Halaman tidak memuatkan data (*Loading berterusan*)** | Gangguan sambungan internet. | Tekan butang segar semula (*Refresh / Ctrl+F5*) pada pelayar web anda. |

---

## 13. Amalan Terbaik Operasi Pusat Tuisyen

1. **Sentiasa Periksa Penunjuk Cawangan**:
   Sebelum memasukkan sebarang data pelajar atau kutipan yuran, biasakan diri menyemak nama cawangan yang tertera di bar atas.
2. **Kemasukan Maklumat Lengkap & Tepat**:
   Pastikan nombor telefon penjaga ditaip dengan betul untuk memudahkan pihak cawangan menghubungi mereka bagi urusan kecemasan atau peringatan yuran.
3. **Lampirkan Resit Digital**:
   Amalkan memuat naik slip transaksi PDF bagi setiap bayaran pindahan bank untuk memudahkan urusan audit bulanan.
4. **Keselamatan Akaun Bersama**:
   Jangan berkongsi kata laluan akaun. Sekiranya menggunakan komputer kaunter pendaftaran bersama staf lain, pastikan anda log keluar sebaik sahaja selesai bertugas.
5. **Jangan Padam Rekod Tanpa Kebenaran**:
   Elakkan daripada memadam pelajar lama yang telah berhenti belajar. Sebaliknya, tukar status pelajar kepada `Inactive` supaya sejarah rekod yuran mereka kekal tersimpan.

---

## 14. Saluran Bantuan & Sokongan Rasmi (Khai Space)

Sekiranya anda menghadapi sebarang ralat teknikal, masalah akses akaun, atau memerlukan khidmat bantuan operasi sistem, pasukan sokongan **Khai Space** sedia membantu:

### Maklumat Khidmat Sokongan Rasmi:
- **Penyedia Perkhidmatan & Sokongan Sistem:** Khai Space
- **E-mel Rasmi Meja Bantuan:** `hello@khaispace.com`
- **Pentadbir Sistem Utama:** Khairul Tajudin (Khai)
- **Pentadbir Pusat Tuisyen (Pelanggan):** Puan Hana

---

### Bila Anda Boleh Menghubungi `hello@khaispace.com`?
Pasukan Akademik Mega boleh mengemelkan pertanyaan kepada kami untuk perkara berikut:
1. **Masalah Teknikal (*Technical Problems*)**: Gangguan pemuatan halaman, kegagalan pangkalan data, atau ralat storan invois.
2. **Isu Log Masuk & Capaian Akaun (*Login & Access Issues*)**: Tidak dapat mengakses akaun, masalah pengesahan emel, atau penetapan cawangan staf.
3. **Tingkah Laku Sistem Tidak Dijangka (*Unexpected Behaviour*)**: Pengiraan angka papan pemuka yang tidak seimbang atau rekod tidak dikemaskini.
4. **Laporan Pepijat / Ralat (*Bug Reports*)**: Mesej ralat merah atau kegagalan fungsi semasa menyimpan borang.
5. **Cadangan Penambahbaikan (*Enhancement Requests*)**: Maklum balas ciri baharu yang ingin ditambah bagi memudahkan operasi tuisyen.

---

### Maklumat Yang Perlu Disediakan Semasa Menghantar E-mel:
Bagi mempercepatkan tindakan penyelesaian, sila sertakan butiran berikut:
1. **Alamat Emel Akaun** yang digunakan semasa ralat berlaku.
2. **Cawangan Yang Terlibat** (*Pauh Jaya* atau *Kelisa Emas*).
3. **Halaman atau Ciri Yang Terjejas** (contoh: *Payments*, *Students*, *Classes*).
4. **Langkah-langkah Ringkas** yang diambil sebelum isu berlaku.
5. **Tangkapan Skrin (*Screenshot*)** mesej ralat atau paparan skrin yang bermasalah.

> [!CAUTION]
> **PERINGATAN KESELAMATAN KATA LALUAN:**  
> Pihak Khai Space mahupun pentadbir sistem **TIDAK AKAN SEKALI-KALI** meminta kata laluan akaun, kod pengesahan (OTP), pautan penetapan kata laluan, atau data peribadi sulit pelajar melalui emel. **Jangan sesekali menghantar kata laluan anda dalam sebarang e-mel sokongan.**

---
*Manual Pengguna Rasmi BizTrack — Hak Cipta Terpelihara Pusat Tuisyen Akademik Mega & Khai Space 2026.*
