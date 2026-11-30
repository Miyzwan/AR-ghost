# Rancangan: Ronde Kilat (kampanye 10 hantu)

Tanggal: 2026-12-01 · Status: disetujui (2026-12-01), termasuk level pemain

## 1. Kenapa

Aplikasi sudah berjalan lancar di iPhone, tapi terasa kurang seru. Alur sekarang adalah "minta gestur → lakukan → hantu bersorak" sebanyak 3 langkah per hantu: tidak bisa gagal, tidak ada tekanan waktu, tidak ada kejutan, dan sekali tamat tidak ada alasan untuk main lagi.

Tujuannya: game yang **bikin nagih**, yaitu putaran *coba → gagal dengan lucu/kaget → "sekali lagi!" → sedikit lebih jago*.

## 2. Gol, bukan-gol, anti-gol

**Gol**
- Satu ronde terasa tegang dan cepat (sekitar 45–120 detik), dan ingin langsung diulang.
- Gagal itu lucu atau mengagetkan, bukan menyebalkan.
- Ada alasan untuk kembali: rekor skor, bintang per hantu, hantu yang terbuka satu per satu.
- Kalah pun tetap terasa maju: setiap ronde memberi XP untuk level pemain, dan level membuka hadiah kosmetik.
- Momen yang bisa dibagikan: foto wajah kaget saat jumpscare.
- Kepribadian 10 hantu tetap terasa (kalimat, suara, gaya gerak).

**Bukan-gol (v1)**
- Klip video (v1 cukup foto).
- Papan skor online / Game Center, tantangan harian, mode multipemain oper-HP.
- Model 3D baru.
- Hantu bereaksi ke gestur yang salah (rencana fase 2).

**Anti-gol: gagal walau secara teknis jalan**
- Gestur yang sudah dilakukan tapi tidak terhitung. Ini mematikan rasa nagih. Lebih baik deteksi terlalu longgar daripada terlalu ketat.
- Waktu kosong: menunggu animasi lama di antara perintah.
- Terlalu seram untuk anak tanpa cara mematikannya.
- Merusak kestabilan AR yang sekarang sudah lancar.

## 3. Pendekatan

| | Pendekatan | Untung | Rugi |
|---|---|---|---|
| A | Ganti total: hanya ronde kilat | Paling sederhana | Kepribadian dan benang cerita hantu hilang |
| B | Dua mode berdampingan (Cerita + Tantangan) | Tidak ada yang hilang | Pemain bingung memilih; dua alur di `GhostARModel` yang sudah ~1.000 baris |
| **C** | **Cerita jadi bingkai kampanye: tiap hantu = satu level ronde kilat** | Satu alur yang tetap berkarakter; semua data cerita, suara, dan gaya terpakai | Mode cerita lama (3 langkah santai) hilang |

**Dipilih: C** (keputusan Claude, karena pengguna menyerahkan "bagaimananya"). Cerita lama tidak dipertahankan sebagai mode terpisah karena justru itu yang terasa kurang seru.

## 4. Alur pemain, dari awal sampai akhir

Ada dua jenis "level" yang berbeda:
- **Level tahap (1–10):** setiap hantu adalah satu tahap. Inilah yang dipilih sebelum main.
- **Level pemain (Lv 1–30):** naik lewat XP dari setiap ronde. Ini tidak dipilih; ini ukuran kemajuanmu (§5b).

**Home = layar pilih level.** Carousel hantu yang sudah ada menjadi pemilih tahap:

```
┌──────────────────────────┐
│ Lv 4 ▓▓▓▓▓░░  Penakut  🎒 │  ← level pemain, bar XP, gelar, tombol Koleksi
│                          │
│      LEVEL 3 · BOO       │
│   ‹    [ 👻 hantu 3D ]  › │  ← geser atau ketuk panah
│      ★★☆   rekor 4.820    │
│                          │
│       [   MAIN   ]       │
│   ● ● ◉ ○ ○ ○ ○ ○ ○ ○    │
└──────────────────────────┘
Tahap terkunci: siluet gelap + 🔒 + "Butuh ★ di Boo atau Lv 5"
```

```
Buka app → Home (pilih level/hantu yang terbuka) → "MAIN"
  → portal → AR: hantu bangkit (1,2 dtk) → kalimat pembuka di gelembung
  → [tutorial, hanya sekali] → hitung mundur 3-2-1
  → RONDE: perintah demi perintah … pindah tempat tiap beberapa perintah …
      ├─ 3 kali meleset → JUMPSCARE → foto wajah kaget → layar hasil (kalah)
      └─ 25 perintah selesai → pesta penutup → foto → layar hasil (menang)
  → layar hasil: skor, rekor, bintang, bar XP terisi (+ "LEVEL UP!" & hadiah), foto + bagikan
      ├─ "Lagi!" → langsung hitung mundur lagi (kamera tidak dimulai ulang)
      ├─ "Coba <hantu baru>" (bila baru terbuka)
      └─ "Hantu lain" → Home
```

### 4.1 Satu perintah

Chip perintah besar di bawah layar (ikon + teks + cincin waktu), **bukan** di gelembung yang ikut hantu: teks yang bergerak sulit dibaca dengan cepat. Gelembung hanya dipakai untuk kalimat pembuka dan penutup.

```
┌──────────────────────────┐
│ ♥♥♡   1.240   x3 🔥   ⏸  │
│                          │
│      👻 (di bahu kiri)    │
│                          │
│  👑 Hantu bilang:         │
│  ╭──────────────────╮    │
│  │ 😉 KEDIPKAN MATA  │◔   │  ← cincin waktu
│  ╰──────────────────╯    │
└──────────────────────────┘
```

- **Perintah biasa** (dengan 👑 "Hantu bilang:"): lakukan sebelum waktu habis → sukses. Waktu habis → meleset (♥ −1).
- **Perintah jebakan** (tanpa "Hantu bilang", chip berwarna lain, tanpa mahkota): **jangan** lakukan. Bertahan sampai waktunya habis → lolos (+poin). Kalau dilakukan → meleset, dan hantu menertawakanmu.
- Gestur yang salah **tidak** dihukum. Hanya gestur yang diminta yang dideteksi, sama seperti sekarang, supaya tidak ada salah baca yang terasa curang.

### 4.2 Sukses dan reaksi

Saat sukses: suara cheer hantu, ledakan partikel kecil, kata cheer muncul sebentar, dan hantu "pop" selama 0,35 dtk. Perintah berikutnya muncul tepat setelah pop selesai. Waktu antar-perintah target ≤ 0,5 dtk.

### 4.2b Meleset

Saat meleset: ♥ pecah dengan animasi, getaran haptic, `sfx_nudge` bernada rendah, hantu menggeleng (atau tertawa kalau jebakan), lalu pengali kembali ke x1. Perintah berikutnya muncul setelah 0,6 dtk. Saat ♥ tinggal 1, vinyet merah di tepi layar berdenyut supaya rasa tegang naik.

### 4.2c Kalimat pembuka

Fase intro berlangsung 2,5 dtk: kalimat pembuka muncul di gelembung, lalu hitung mundur dimulai. Saat "Lagi!", intro dilewati dan langsung ke hitung mundur.

### 4.3 Pindah tempat

Tiap *N* perintah hantu melesat ke titik tubuh lain dengan animasi cepat (menyusut 0,25 dtk + membesar 0,25 dtk). Selama pindah tidak ada perintah dan timer berhenti.

### 4.4 Akhir ronde

- **Kalah (♥ habis):** hantu melesat ke depan wajah, membesar, bergetar, dengan suara keras dan haptic kuat (jumpscare). Foto diambil saat puncak kaget, lalu layar hasil muncul.
- **Menang (25 perintah):** loncatan kemenangan, kembang api, jingle khas hantu, dan bonus +1.000. Foto diambil, lalu layar hasil muncul.

## 5. Aturan permainan (konstanta, semua bisa disetel)

**Waktu per perintah**
- `waktu(n) = max(lantai, awal_hantu × 0,95^n) × faktor_gestur`, dengan `n` = nomor perintah (mulai 0).
- `lantai` = 1,6 dtk.
- `faktor_gestur`:
  - **1,0:** smile, mouthOpen, eyebrowRaise, cheekPuff, tongueOut, kiss, wink, tiltHead, openPalm, fist, peace, point, thumbsUp, pinch, punch
  - **1,5:** nod, shakeHead, wave, touchGhost, hideFace, clap
  - **holdStill:** waktu = durasi diam (1,5 dtk di ronde) + 2,0 dtk

**Nyawa:** 3. Tidak ada cara menambah nyawa di v1.

**Hitungan menuju menang:** setiap perintah yang sudah selesai dihitung, baik sukses, meleset, jebakan lolos, maupun jebakan gagal. Ronde menang setelah perintah ke-25 selesai dengan ♥ > 0.

**Jebakan**
- Tidak ada jebakan di 5 perintah pertama.
- Peluangnya naik linear dari 10% ke `jebakan_maks_hantu` pada perintah ke-15.
- Tidak boleh dua jebakan berturut-turut.
- Jendela jebakan tetap 1,6 dtk.
- Tidak pernah dipakai untuk `holdStill` (diam = tidak melakukan apa-apa, jadi kontradiktif) atau `hideFace`.

**Skor**
- Sukses: `(100 + bonus_cepat) × pengali`, dengan `bonus_cepat = 100 × sisa_waktu / waktu_perintah`, dibulatkan ke bawah.
- Jebakan lolos: `50 × pengali`.
- `pengali = min(1 + beruntun / 4, 5)` (pembagian bulat). `beruntun` naik setiap sukses atau jebakan lolos, dan kembali 0 saat meleset.
- Menang: +1.000.

**Bintang:** ★ 1.500 · ★★ 4.000 · ★★★ 8.000 (sama untuk semua hantu di v1; disetel setelah uji main).

**Membuka tahap berikutnya.** Tahap *k* (k ≥ 2) terbuka bila salah satu terpenuhi:
- tahap *k−1* punya ≥ 1★, **atau**
- level pemain ≥ `2k − 1` (tahap 2 di Lv 3, tahap 3 di Lv 5, …, tahap 10 di Lv 19).

Jalur level ini adalah jalan keluar bagi pemain yang mentok.

**Profil 10 hantu.** Gestur khas = gestur dari cerita lama. 50% perintah diambil dari gestur khas, sisanya dari kumpulan umum.

| # | Hantu | Awal (dtk) | Jebakan maks | Pindah tiap | Gestur khas | Rasa |
|---|---|---|---|---|---|---|
| 1 | Mister Q | 5,0 | 15% | 4 | smile, nod, openPalm | hantu tutorial, ramah |
| 2 | Mister Q True Form | 3,8 | 20% | 3 | shakeHead, punch, cheekPuff | pemarah, banyak tinju |
| 3 | Boo Buddy | 4,5 | 15% | 4 | touchGhost, tiltHead, kiss | manja, minta disentuh |
| 4 | Wavy | 4,2 | 20% | 3 | wave, peace, wink | ceria, banyak tangan |
| 5 | Mochi | 4,5 | 15% | 4 | holdStill, pinch, tongueOut | sering minta "diam!" |
| 6 | Nori | 4,0 | 20% | 2 → 1 | hideFace, fist, eyebrowRaise | licin, pindah terus |
| 7 | Little Witch | 3,8 | 20% | 3 | point, mouthOpen, thumbsUp | kacau-balau |
| 8 | Sir Reaper | 4,0 | 35% | 3 | nod, holdStill, point | penipu sopan, jebakan terbanyak |
| 9 | Captain Boo | 3,6 | 25% | 3 | mouthOpen, wink, fist | cepat, berisik |
| 10 | Pixel | 3,2 | 25% | 2 | pinch, thumbsUp, punch | tercepat, bos akhir |

"Pindah tiap" berkurang 1 setelah perintah ke-12 (minimal 1).

**Kumpulan umum.** Semua gestur yang valid untuk mode saat ini, kecuali `hideFace` dan `holdStill`, ditambah `clap` (gestur baru, lihat §7.2). Di mode dunia, gestur wajah diganti lewat `GhostGesture.resolved(faceCamera:)` yang sudah ada.

## 5b. Level pemain

**XP per ronde** (diberikan hanya saat ronde berakhir, kalah atau menang):

```
XP = 50 (ikut main) + skor / 10 + 100 per bintang baru + 50 bila rekor baru
```

Contoh: ronde kalah dengan skor 800 → 130 XP. Ronde menang dengan skor 5.000, dua bintang baru, dan rekor baru → 800 XP.

**Kurva level:** naik dari Lv *L* ke *L+1* butuh `300 + 150 × (L − 1)` XP. Lv 30 adalah batas di v1; setelah itu XP tetap terkumpul, tapi bar tampil penuh dengan tulisan "MAKS".

Perkiraan: Lv 3 tercapai setelah ±6 ronde kalah, jadi jalur keluar dari tahap 1 cepat, dan tahap 10 lewat jalur level (Lv 19) butuh banyak sesi.

**Hadiah:** setiap kenaikan level memberi **satu** hadiah kosmetik. Semuanya digambar lewat kode, tanpa aset 3D baru:

| Jenis | Jumlah | Contoh | Dipakai di |
|---|---|---|---|
| Gelar | 10 | Penakut Pemula → Pengusir Hantu → Raja Kuburan | di bawah level di Home dan di foto |
| Bingkai foto | 10 | bingkai labu, bingkai kuburan, bingkai piksel | `PhotoComposer` |
| Warna aura | 9 | hijau lendir, ungu malam, emas | warna partikel ledakan dan asap hantu (bawaan: `Ghost.glow`) |

Total 29 hadiah untuk Lv 2–30. Urutan selang-seling (gelar → bingkai → aura → …) supaya tiap level terasa berbeda. Daftar dan nama persisnya keputusan Claude dan bisa diganti.

**Momen naik level** di layar hasil: bar XP terisi beranimasi, lalu "LEVEL UP!" muncul dengan kartu hadiah, jingle, dan haptic. Beberapa kenaikan level beruntun ditampilkan satu per satu.

**Koleksi (🎒)** adalah sheet dari Home dengan tiga baris pilihan: gelar, bingkai, dan aura. Hadiah yang belum didapat ditampilkan terkunci dengan "Lv N". Hadiah baru otomatis langsung dipakai.

## 6. Semua kasus yang bisa terjadi

### 6.1 Deteksi gestur

| Kasus | Penanganan |
|---|---|
| Gestur sudah ditahan saat perintah muncul (mis. masih senyum dari perintah sebelumnya) | **Aturan awal-baru:** progres baru dihitung setelah detektor melihat setidaknya satu frame *tidak cocok* sejak perintah muncul. Untuk angguk/geleng/lambai, penghitung balik-arah direset saat perintah muncul. |
| Dua perintah berurutan saling "menyiratkan" (openPalm → wave, fist → punch, mouthOpen ↔ tongueOut, kiss ↔ cheekPuff) | Dilarang berurutan oleh pembuat perintah (tabel pasangan terlarang, diuji). Gestur yang sama juga tidak boleh berurutan. |
| Vision hanya ~12 fps, jadi gestur tangan telat terbaca | `faktor_gestur` dan `lantai` 1,6 dtk; `HoldTimer` sudah memaafkan celah singkat. Disetel di uji perangkat. |
| Perintah `touchGhost` saat hantu di luar layar | Pembuat perintah hanya memberi `touchGhost` bila titik hantu di layar ada di dalam batas tampilan; kalau tidak, ambil ulang. |
| Perintah `punch` | Sukses memicu animasi terlempar versi cepat (lihat §7.3), bukan 3 dtk seperti sekarang. |
| Tepuk tangan | Di dalam ronde tepuk **tidak** lagi mengganti hantu. Tepuk hanya berarti sesuatu saat menjadi perintah `clap`. Hantu dipilih di Home. |
| Jebakan dan detektor | Untuk jebakan, `expected` = gestur jebakan. Selesai = meleset, tidak selesai sampai waktu habis = lolos. |

### 6.2 Pelacakan dan jeda

| Kasus | Penanganan |
|---|---|
| Wajah hilang dari kamera (mode wajah) > 0,25 dtk | Timer berhenti, muncul "Mana wajahmu? 👀". Setelah wajah terlacak lagi ≥ 0,5 dtk, perintah yang sama **dimulai ulang dengan waktu penuh**. |
| Perintah `hideFace` (menutup wajah = wajah hilang) | Kehilangan wajah **diabaikan** selama perintah `hideFace` dan 1 dtk setelahnya. |
| Bidang hilang (mode dunia) | Sama seperti wajah hilang, dengan teks "Arahkan ke lantai lagi". |
| Hantu pindah ke telapak tapi tangan tidak terlihat | Perintah pertama di titik itu baru dimulai setelah telapak terlihat, atau setelah 2 dtk (memakai posisi perkiraan). Petunjuk "Angkat telapak tanganmu ✋". |
| Hantu di bahu yang terpotong layar | Pakai fallback perkiraan dari posisi wajah yang sudah ada. |
| Aplikasi ke latar belakang, telepon masuk, ARSession terputus | Ronde dijeda otomatis dengan menu jeda (Lanjut / Ulang / Keluar). "Lanjut" memberi hitung mundur 3-2-1, lalu perintah dimulai ulang dengan waktu penuh. |
| Tombol ⏸, sheet Pengaturan, atau sheet foto dibuka | Ronde dijeda. |
| Keluar di tengah ronde | Skor tidak disimpan. Tidak ada konfirmasi (ronde pendek). |
| Pemain menekan "Lagi!" berkali-kali | Reset mesin ronde bersifat idempoten. Tombol nonaktif sampai hitung mundur dimulai. |

### 6.3 Waktu

- Semua timer berbasis timestamp `CACurrentMediaTime()` di dalam mesin murni, tanpa `asyncAfter` (sesuai aturan proyek).
- Jeda disimpan sebagai offset: waktu yang lewat selama jeda tidak dihitung.

### 6.4 Progres dan data lama

| Kasus | Penanganan |
|---|---|
| Penyimpanan | `@AppStorage(AppSettings.ghostRecords)`: JSON `[ghostID: {best, stars}]`. Disimpan hanya di akhir ronde (kalah atau menang). |
| Hantu terbuka | Hantu #1 selalu terbuka. Tahap berikutnya terbuka lewat ★ di tahap sebelumnya **atau** level pemain (§5). |
| XP dan level | `@AppStorage(AppSettings.playerXP)` (Int, total XP). Level dihitung dari total XP, bukan disimpan. Kosmetik yang dipakai disimpan di `AppSettings.equippedTitle`, `equippedFrame`, dan `equippedAura`. |
| Keluar di tengah ronde | Tidak ada XP. |
| Pengguna lama | Mendapat XP awal 150 per cerita yang sudah tamat. |
| Level turun | Tidak pernah: XP hanya bertambah. |
| Pengguna lama yang sudah menamatkan cerita | Hantu di `completedStories` lama dianggap terbuka, dan hantu sesudahnya juga ikut terbuka. `completedStories` hanya dibaca untuk migrasi. |
| `selectedGhost` lama menunjuk hantu terkunci | Home tetap menampilkannya dalam keadaan terkunci; tombol panggil diganti "Terkunci: dapatkan 1★ di <hantu sebelumnya>". |
| Rekor baru | Lencana "Rekor baru!" di layar hasil. |

### 6.5 Mode dunia (iPhone tanpa Face ID)

- Gestur wajah diganti `worldFallback` (sudah ada).
- Titik-titik hantu berada di bidang (sudah ada).
- Jumpscare: hantu melesat ke arah kamera.
- Foto menangkap hantu, bukan wajah.
- Peringatan "wajah hilang" diganti peringatan "bidang hilang".

### 6.6 Pengaturan, aksesibilitas, suara

- **Toggle baru "Jumpscare"** (default nyala). Saat mati, ronde yang kalah diakhiri dengan hantu tertawa lalu menghilang dalam asap, tanpa melesat atau suara keras.
- Suara dan haptic mengikuti setelan yang sudah ada. Saat suara mati, cincin waktu tetap jadi penanda.
- **Tutorial bisa diulang** dari Pengaturan.

### 6.7 Tutorial (sekali, di Mister Q)

1. Tiga perintah latihan tanpa batas waktu, dijelaskan lewat gelembung: "Lakukan yang hantu bilang!"
2. Satu jebakan latihan: "Kalau tidak ada 'Hantu bilang', JANGAN lakukan!" Kalau tertipu, hantu tertawa dan menjelaskan, tanpa kehilangan ♥.
3. Hitung mundur, lalu ronde sungguhan.

Disimpan di flag `AppSettings.hasSeenRoundTutorial`. Onboarding layar penuh yang sudah ada tetap ada; teksnya diperbarui agar menjelaskan aturan baru.

## 7. Bagaimana (struktur kode)

Mengikuti pola yang sudah ada: logika murni dan teruji di tipe terpisah; `GhostARModel` tetap satu-satunya yang menyentuh ARKit/RealityKit.

### 7.1 Tipe murni baru

- **`RoundEngine`** (pengganti `StoryProgress`): mesin keadaan berbasis timestamp dengan fase `intro → countdown → command ⇄ reacting → moving → … → over(.lost/.won)`, plus `paused`.
  - Input: `update(at:)`, `gestureCompleted(at:)`, `pause(at:)`, `resume(at:)`, `arrived(at:)`.
  - Event keluar: `success(points)`, `miss(reason)`, `trapPassed(points)`, `relocate(to:)`, `lost`, `won`.
  - Menyimpan skor, ♥, beruntun, dan nomor perintah.
- **`CommandDeck`**: menghasilkan perintah berikutnya (gestur, jebakan atau bukan, durasi) dari profil hantu, mode, titik hantu, dan perintah sebelumnya. RNG ber-seed (mis. SplitMix64) agar bisa diuji dan diulang.
- **`GhostChallenge`**: profil per hantu (tabel §5), ditambahkan ke `Ghost`.
- **`GhostRecords`**: Codable `best`/`stars`, logika buka-kunci (★ atau level), dan migrasi dari `completedStories`.
- **`PlayerProgress`**: rumus XP per ronde, kurva level, level dari total XP, sisa XP menuju level berikutnya, daftar hadiah per level, dan hasil "naik level apa saja + hadiah apa" untuk satu ronde.
- **`Cosmetics`**: definisi gelar, bingkai, dan aura (id, nama yang dilokalkan, level buka, parameter gambar/warna).

### 7.2 Perubahan tipe yang ada

- **`GhostGesture`**: tambah `.clap` (ikon, teks perintah, terjemahan). Deteksinya memakai logika tepuk yang sudah ada di `HandGestureDetector`.
- **`FaceGestureDetector` / `HandGestureDetector`**: aturan awal-baru (§6.1). `holdStill` di ronde memakai 1,5 dtk.
- **`GhostMotion`**: parameter `Tempo` (`.story` untuk nilai sekarang, `.arcade`):
  - bangkit 1,2 dtk; pop 0,35 dtk;
  - terlempar 0,3 + jeda 0,2 + kembali 0,4 dtk;
  - menyusut/membesar 0,25 dtk.
  - Fase baru **`.lunging`** untuk jumpscare: melesat 0,25 dtk, tahan dan bergetar 0,6 dtk, lalu hilang.
- **`GhostStory`**: tetap ada. `steps[0].line` jadi kalimat pembuka, `finale` jadi kalimat menang, dan gestur langkah jadi gestur khas. Tes katalog cerita disesuaikan.
- **`StoryProgress`**: dihapus beserta tesnya, setelah `RoundEngine` mengambil alih.

### 7.3 `GhostARModel`

- Mengganti `story` dengan `RoundEngine` dan `CommandDeck`.
- Meneruskan gestur selesai ke mesin.
- Menerjemahkan event mesin menjadi animasi, suara, dan partikel.
- Hook jeda: wajah/bidang hilang, `scenePhase`, interupsi sesi.
- Menghapus tepuk-ganti-hantu di dalam AR.
- Jumpscare: memicu `.lunging` dan mengambil `snapshot()` sekitar 0,35 dtk setelah mulai melesat.
- Properti teramati baru untuk HUD: skor, ♥, pengali, perintah aktif, sisa waktu (0…1), jebakan atau bukan, status jeda, hasil ronde.
- Sisa waktu diperbarui paling sering 30× per detik, sama seperti `screenLayout`, dan hanya saat nilainya berubah, supaya SwiftUI tidak menggambar ulang di setiap frame.
- Hantu terakhir (Pixel) tidak membuka apa-apa. Layar hasilnya menampilkan "Semua hantu terbuka!" saat pertama kali mendapat ★.

### 7.4 Tampilan

- **`RoundHUDView`**: ♥, skor, pengali, ⏸, chip perintah dengan cincin waktu dan mahkota "Hantu bilang".
- **`CountdownView`**, **`PauseMenuView`**, **`RoundResultView`** (foto memakai `PhotoComposer` yang sudah ada, ditambah teks skor dan nama hantu, plus `ShareLink`).
- **`StoryOverlayView`**: dirampingkan; hanya gelembung pembuka/penutup dan tutorial.
- **Home = pilih level**: label "LEVEL n · <hantu>", gembok dan siluet gelap untuk tahap terkunci (dengan syarat bukanya), ★ dan rekor di bawah nama, "x/30 ★" menggantikan "x of 10 stories complete", lencana level pemain + bar XP + gelar di atas, dan tombol Koleksi.
- **`CollectionView`** (sheet Koleksi) dan **`LevelUpView`** (kartu hadiah di layar hasil).
- `PhotoComposer` menerima bingkai dan gelar; `spawnBurst`/`spawnSmoke` memakai warna aura bila ada.
- **Pengaturan**: toggle Jumpscare, tombol ulangi tutorial.
- Semua teks baru dalam bahasa Inggris di kode, dengan terjemahan `id` di `Localizable.xcstrings`.

### 7.5 Suara

v1 memakai suara yang ada:
- cheer hantu untuk sukses,
- `sfx_tick` untuk hitung mundur,
- `sfx_nudge` dengan nada lebih rendah untuk meleset,
- jingle untuk menang,
- `sfx_appear` keras + haptic `.heavy` untuk jumpscare (sementara).

Suara jumpscare dan tawa jebakan yang lebih baik butuh aset CC0 baru. Mengunduhnya perlu izinmu dulu (lihat §9).

### 7.6 Alat bantu DEBUG

- Overlay menampilkan waktu reaksi tiap perintah dan sisa waktu.
- Launch argument `-debug.roundSeed <n>` untuk urutan perintah yang bisa diulang.
- Launch argument `-debug.noMiss YES` supaya bisa menguji sampai perintah ke-25.

## 8. Pengujian

**Unit test (Swift Testing, simulator)**
- `RoundEngine`: skor dan pengali, ♥ dan kalah, menang di perintah ke-25, jebakan lolos/gagal, waktu habis, jeda membekukan waktu, resume memulai ulang perintah, kurva waktu turun dan berhenti di lantai, jadwal pindah tempat.
- `CommandDeck`: deterministik untuk seed yang sama; tidak ada gestur kembar atau pasangan terlarang berurutan; tidak ada jebakan di 5 perintah pertama dan tidak ada dua jebakan berurutan; jebakan tidak pernah `holdStill`/`hideFace`; gestur selalu valid untuk mode; `touchGhost` hanya bila hantu di layar; ~50% gestur khas dalam 1.000 tarikan.
- `GhostRecords`: buka-kunci berantai, migrasi dari `completedStories`, rekor hanya naik.
- `PlayerProgress`: XP per ronde sesuai rumus, level dari XP di setiap batas, Lv 30 sebagai batas, beberapa level naik dalam satu ronde, tepat satu hadiah untuk setiap Lv 2–30 tanpa id ganda, jalur buka-kunci lewat level.
- Detektor: aturan awal-baru (gestur yang sudah ditahan tidak langsung selesai).
- `GhostMotion` `.arcade` dan `.lunging` kembali ke fase yang benar.

**Uji di perangkat (oleh kamu, di iPhone)**, karena simulator tidak bisa AR:
1. Setelah detektor dan tempo selesai: coba semua gestur dengan overlay DEBUG dan catat yang telat atau sering gagal.
2. Setelah ronde utuh: main 3–5 ronde per hantu awal; setel waktu awal, lantai, dan ambang bintang.
3. Akhir: jumpscare, foto, jeda, mode dunia (`-debug.forceWorldMode YES`), dan pengguna lama (migrasi).

## 9. Yang masih terbuka

- **Aset suara baru** (jumpscare, tawa jebakan, kombo): perlu persetujuanmu untuk mengunduh paket CC0, atau kamu yang menyediakan. Tanpa itu v1 tetap jalan dengan suara yang ada.
- **Angka-angka di §5** adalah tebakan awal. Nilai finalnya ditentukan dari uji main di iPhone-mu.

## 10. Keputusan yang diambil Claude (silakan koreksi)

1. Pendekatan C: cerita jadi bingkai kampanye; mode cerita lama hilang.
2. Ronde berakhir di 25 perintah (menang) atau 3 meleset (kalah).
3. Gestur salah tidak dihukum (hanya waktu habis dan jebakan).
4. Chip perintah tetap di bawah layar, bukan gelembung yang ikut hantu.
5. Foto, bukan video, di v1.
6. Tepuk tidak lagi mengganti hantu di AR; hantu dipilih di Home.
7. Toggle Jumpscare (default nyala).
8. Wajah hilang menjeda dan memulai ulang perintah dengan waktu penuh.
9. Keluar di tengah ronde tidak menyimpan skor.
10. Meleset memberi jeda 0,6 dtk, dan vinyet merah berdenyut saat ♥ tinggal 1.
11. Kalimat pembuka 2,5 dtk, dilewati saat "Lagi!".
12. Level pemain Lv 1–30. XP diberikan juga saat kalah. Level membuka tahap sebagai jalan keluar (Lv 2k−1). Tiap level memberi satu kosmetik (gelar, bingkai, atau aura).
13. Home menjadi layar pilih level. Tidak ada layar peta level terpisah.
14. Pengguna lama mendapat 150 XP per cerita yang sudah tamat.
