# Rancangan: Jurus Hantu (setiap gestur punya akibat) dan musik yang ikut bermain

Tanggal: 2026-12-01 · Status: disetujui (2026-12-01) · Melanjutkan: `2026-12-01-ronde-kilat-design.md`

## 1. Kenapa

Setelah Ronde Kilat dimainkan di iPhone, aksi pemain terasa **tidak menyenangkan dan tidak memuaskan**. Penyebabnya terlihat di kode: setiap perintah yang berhasil, apa pun gesturnya, mendapat reaksi yang persis sama (`motion.celebrate` + satu suara sorak + satu semburan partikel + kata acak). Senyum, gembungkan pipi, dan cium terasa sama. Tubuh pemain bergerak, tapi dunia di layar tidak menjawab gerakan itu, jadi rasanya seperti ujian, bukan permainan.

Pemain juga merasa **lagu saat bermain tidak masuk dan malah mengganggu**. Di kode, satu lagu (`backsound.mp3`, ±87 dtk) diulang tanpa henti dengan volume yang sama di Home, ronde, jeda, dan layar hasil. Lagu itu tidak berubah saat suasana berubah (hitung mundur, tempo makin cepat, nyawa tinggal satu, jumpscare) dan bertabrakan dengan suara yang penting untuk bermain: sorak, jingle, dan blip bicara hantu.

Satu-satunya pengecualian adalah **tinju**: hantu terpental ke arah pukulan, ada bunyi "duk", lalu hantu kembali. Pemain setuju momen itu terasa paling enak. Rancangan ini menjadikan setiap gestur seperti tinju: sebuah **jurus** yang mengenai hantu dan punya akibat yang khas dan langsung terlihat.

## 2. Gol, bukan-gol, anti-gol

**Gol**
- Setiap gestur yang berhasil langsung (≤ 1 frame) memicu akibat yang **bisa ditebak dari gesturnya** (tiup → terdorong, cium → tersipu).
- Keberhasilan terasa "nendang": jeda beku sesaat, getaran HP, suara, angka yang meletup.
- Kombo terasa memanas: nada makin tinggi, getaran makin kuat, ada penanda kombo.
- Kepribadian hantu tetap terasa (suara sorak dan gaya geraknya sendiri tetap jalan di bawah efek).
- Saat bermain, yang terdengar adalah permainannya sendiri: irama yang mengikuti waktu, kombo, dan nyawa, bukan lagu latar yang tidak peduli.

**Bukan-gol**
- Mengubah aturan ronde (jumlah perintah, nyawa, jebakan, waktu, bintang, XP). Tidak ada angka `RoundRules` yang berubah.
- Mengurangi atau mengganti daftar gestur.
- Model 3D baru, animasi rangka, atau mengubah material/warna model hantu.
- Mengguncang gambar kamera.
- Lagu baru untuk Home, atau musik berbeda per hantu.

**Anti-gol: gagal walau secara teknis jalan**
- Reaksi yang menghalangi permainan: hantu terlempar keluar layar terlalu lama, atau gestur perintah berikutnya tidak terbaca selama reaksi. Perintah berikutnya tetap berjalan seperti sekarang.
- Reaksi yang lebih lambat dari tempo: seluruh reaksi ≤ 0,45 dtk, termasuk jeda beku.
- Terlalu ramai di mata: guncangan layar yang bikin pusing (hanya HUD yang bergoyang, sedikit) dan partikel yang menutupi wajah pemain.
- Suara yang menjengkelkan bila didengar 25× per ronde.

## 3. Pendekatan yang dipertimbangkan

| | Isi | Untung | Rugi |
|---|---|---|---|
| **A. Jurus per gestur + respons umum** (dipilih) | 22 gestur → 10 jenis efek, masing-masing dengan gerak, partikel, suara, kata, dan getaran sendiri; ditambah jeda beku, nada kombo, angka meletup, chip pecah | Menyentuh akar masalah: setiap gerakan mengenai hantu | Pekerjaan sedang; butuh suara baru |
| B. Respons umum saja | Jeda beku, getaran, nada kombo, angka meletup | Paling cepat | Semua gestur tetap terasa sama, jadi akar masalah tidak tersentuh |
| C. Mode pertarungan | Bar nyawa hantu, gestur = serangan, jurus pamungkas | Paling "game" | Bertabrakan dengan tema berteman dan aturan jebakan; merombak yang baru jadi |

Pemain memilih **A** (2026-12-01).

## 4. Rancangan

### 4.1 Sepuluh jenis efek (`ReactionEffect`)

Setiap `GhostGesture` dipetakan ke tepat satu efek. Gestur yang dipakai untuk memetakan adalah gestur yang benar-benar diminta (di mode dunia, ini gestur tangan pengganti dari `worldFallback`).

| Efek | Gestur | Gerak hantu (≤ 0,45 dtk) | Partikel | Kata | Getaran |
|---|---|---|---|---|---|
| **Tiup** | cheekPuff, wave | Terdorong menjauh ke samping sambil berputar, memanjang, lalu melayang balik | Garis angin putih, mengikuti arah dorongan | "Fwoosh!" | ringan |
| **Sayang** | smile, kiss | Membesar sedikit, bergoyang malu ke kiri-kanan | Hati ❤️ naik ke atas | "Aww!" | lembut ×2 |
| **Kaget** | mouthOpen, eyebrowRaise, tongueOut | Melompat mundur, menciut, gemetar cepat | Tetes keringat 💦 memercik | "Eek!" | sedang |
| **Pusing** | shakeHead, tiltHead, hideFace | Berputar di tempat 2× sambil oleng | Bintang ⭐ berputar di atas kepala | "Woozy!" | ringan ×3 |
| **Bonk** | nod, fist | Gepeng dari atas (stretch 0,5) lalu memantul tinggi | Bintang kecil memercik ke samping | "Bonk!" | berat |
| **Geli** | point, pinch, touchGhost | Terpental kecil, menggeliat cepat | Titik-titik tawa | "Hihi!" | ringan ×2 |
| **Gaya** | wink, peace, thumbsUp, clap | Pose: salto kecil + putar, lalu "ting" | Kilau ✨ | "Nice!" | sedang |
| **Tos** | openPalm | Melompat ke arah kamera, menempel sesaat, memantul balik | Cincin kejut melebar | "High five!" | berat |
| **Pukul** | punch | Gerak `knock` yang ada (terlempar ke arah pukulan) | Ledakan aura (seperti sekarang) | "Pow!" | berat (seperti sekarang) |
| **Beku** | holdStill | Membeku kaku, bergetar sedikit, lalu "pecah" bebas | Kristal es ❄️ | "Brrr!" | sedang |

Catatan:
- Gerak efek **menggantikan** `style.celebration` untuk keberhasilan di ronde. Gaya gerak khas hantu (`MotionStyle.pose`) tetap berjalan di bawahnya, dan suara sorak khas hantu tetap diputar, jadi kepribadian tetap ada.
- **Jebakan yang dilewati** (`trapPassed`) memakai efek kecil sendiri: hantu menghentak kesal ("Hmph!", partikel asap kecil). **Meleset** tetap memakai `nudge` + "Gotcha!"/"Too slow!" seperti sekarang.
- Tutorial memakai efek yang sama (`advanced` → efek gestur langkah itu).
- Sudah ada titik masuknya: `apply(.success)` di `GhostARModel` tahu gestur yang diminta (`expectedGesture`).
- **Pukul tidak memanggil gerak baru.** Pukulan sudah membuat hantu terlempar (`motion.punch`) sebelum `.success` tiba. Efek `.punch` hanya menambah kata, partikel, dan nada kombo, dan tidak boleh memotong fase terlempar.
- **Arah tiup**: menjauh dari wajah pemain di layar. Bila hantu tepat di depan wajah, arahnya bergantian kiri dan kanan.

### 4.2 Respons umum

1. **Jeda beku (hit-stop).** Saat gestur terhitung, hantu ditahan 0,07 dtk dalam pose "terkena" (memipih, stretch 0,8), lalu efek berjalan. Ini bagian dari durasi efek, dihitung di `GhostMotion` dari timestamp, tanpa timer.
2. **Reaksi selalu terjadi.** Sekarang `celebrate` ditolak bila hantu tidak `.idle`, jadi keberhasilan cepat beruntun kadang tanpa reaksi. Efek baru **memotong** fase apa pun yang `acceptsGestures` (idle, celebrating/reacting, nudging, fase terlempar) dan mulai dari awal. Fase `shrinking/hidden/growing/lunging` tidak dipotong.
3. **Nada kombo.** Suara sorak hantu dan suara efek diputar dengan `rate` = `1 + 0,05 × streak`, paling tinggi 1,35 (`AVAudioPlayer.enableRate`, nada ikut naik). Streak putus → kembali 1,0.
4. **Getaran.** Pemicu `.success` diganti getaran per efek (tabel di atas) lewat `sensoryFeedback(.impact(weight:intensity:))`. Intensitas naik dengan pengali kombo: `0,6 + 0,1 × (multiplier − 1)`, paling tinggi 1,0. Tetap menghormati pengaturan getaran.
5. **Angka meletup dari hantu.** "+poin" muncul di posisi hantu di layar (`screenLayout.ghost`), naik dan memudar dalam 0,6 dtk. Skor di bar atas tetap bertambah seperti sekarang. Jika posisi hantu tidak diketahui, angka muncul di bawah skor seperti sekarang.
6. **Chip pecah.** Saat berhasil, chip perintah membesar 1,15×, berkedip putih, lalu hilang (0,2 dtk) sebelum chip berikutnya masuk. Saat jebakan dilewati, chip hijau lendir "meleleh" turun.
7. **Penanda kombo.** Saat pengali naik (x2…x5), teks besar "COMBO x3!" muncul sebentar di tengah atas (0,7 dtk), dan semburan partikel aura berikutnya 1,5× lebih banyak.
8. **Guncangan HUD.** Bonk, Tos, dan Pukul menggoyang lapisan HUD (bukan kamera) ±6 pt selama 0,15 dtk. Mati bila Reduce Motion aktif.

Reduce Motion: jeda beku, putaran, dan guncangan HUD dikecilkan; partikel dan suara tetap.

### 4.3 Partikel bergambar

Partikel efek memakai gambar kecil (hati, bintang, tetes, kristal, kilau, garis angin) yang **digambar dari kode** saat pertama dibutuhkan: emoji atau SF Symbol dirender ke `CGImage`, lalu dijadikan `TextureResource` untuk `ParticleEmitterComponent.mainEmitter.image`, dan di-cache per efek. Tidak ada aset gambar baru. Arah dan sebaran partikel per efek (naik untuk hati, ke samping untuk angin, melingkar untuk bintang pusing).

### 4.4 Suara

Butuh sekitar 11 efek suara pendek baru (tiup, sayang, kaget, pusing, bonk, geli, gaya, tos, beku, hmph, combo). Keputusanku: **disintesis sendiri** dengan skrip ffmpeg yang di-commit (`scripts/make-sfx.sh`), ditulis ke `AR2/Sounds/fx_*.wav`, lalu dinormalisasi puncaknya seperti suara lain. Tidak perlu unduhan dan tidak ada masalah lisensi. Kalau di HP terdengar murahan, file bisa diganti paket Kenney (CC0) dengan nama yang sama tanpa mengubah kode. Suara pukul tetap `punch.mp3`.

Volume efek 0,8 dan suara sorak hantu 0,6, supaya tidak saling menimpa. Keduanya diputar bersamaan.

### 4.5 Musik: lagu di Home, irama di dalam ronde

| Keadaan | Yang terdengar |
|---|---|
| Home, onboarding, pengaturan | `backsound.mp3` seperti sekarang |
| Masuk layar AR | Lagu memudar ke 0 dalam 1 dtk lalu dijeda (`setVolume(0, fadeDuration:)`) |
| Intro dan hitung mundur | Sunyi + `sfx_tick` hitung mundur yang sudah ada |
| Perintah berjalan (`command`, `reacting`, `moving`) | **Irama ronde** (di bawah) |
| Jeda (menu, wajah hilang, butuh telapak) | Irama berhenti; sunyi |
| Jumpscare, menang, layar hasil | Irama berhenti; hanya jumpscare/jingle/pesta |
| Keluar dari AR | Lagu Home kembali, memudar dari 0 ke volume penuh dalam 1 dtk |

**Irama ronde** adalah ketukan pendek yang dijadwalkan dari loop frame berdasarkan timestamp (`nextBeatAt`), tanpa timer:
- **Ketukan dasar** (dentum rendah lembut). Jarak antar-ketukan = `0,3 + 0,3 × sisaWaktu` dtk (sisaWaktu 0…1 dari perintah saat ini): 0,6 dtk saat perintah baru muncul, makin rapat sampai 0,3 dtk saat waktunya hampir habis. Saat `moving` (hantu pindah), jaraknya tetap 0,6 dtk.
- **Lapisan kombo.** Pengali ≥ x3 menambah ketukan tinggi (seperti hi-hat) di tengah setiap jarak. Pada x5, ketukan dasar sedikit lebih keras (volume 0,7 → 0,85).
- **Nyawa tinggal satu.** Ketukan dasar diganti detak jantung "dug-dug" (dua ketukan berjarak 0,12 dtk), dengan jarak yang sama. Ini bersamaan dengan vinyet merah yang sudah ada.
- **Tutorial**: memakai ketukan dasar dengan jarak tetap 0,6 dtk (tutorial tidak punya batas waktu).
- Irama dan lagu Home sama-sama diatur oleh pengaturan **Musik**. Bila Musik mati, irama juga mati; efek suara tetap mengikuti pengaturan **Efek Suara**.
- Volume irama 0,5–0,85, di bawah suara efek jurus, supaya efek tetap paling menonjol.
- Suara ketukan (`fx_beat`, `fx_beat_hi`, `fx_heart`) disintesis oleh skrip yang sama (4.4).

### 4.6 Struktur kode

- `AR2/AR/ReactionEffect.swift` (baru, murni): `enum ReactionEffect` (10 kasus + `.hmph`), `GhostGesture.reaction`, `pose(progress:)` → `(StylePose, stretch)`, `duration`, `word: LocalizedStringResource`, `sound: String`, `haptic` (bobot + jumlah ketukan), `particle` (gambar, warna, arah).
- `GhostMotion`: fase baru `.reacting` menggantikan pemakaian `.celebrating` di ronde. `react(_:direction:at:) -> Bool` memotong fase yang menerima gestur. Hit-stop ada di awal fase. `acceptsGestures` bernilai true untuk `.reacting`. `celebrate` tetap ada untuk finale dan Home.
- `RoundRules`: `comboPitch(streak:)` dan `hapticIntensity(multiplier:)`.
- `AR2/Game/RoundPulse.swift` (baru, murni): `RoundPulse.next(after:timeFraction:multiplier:hearts:phase:)` → ketukan berikutnya (waktu, jenis: dasar/tinggi/jantung, volume) atau `nil` saat harus sunyi.
- `SoundManager.play(sound:volume:rate:)`; `setMusicSuppressed(_:)` untuk memudarkan lagu Home saat masuk AR dan mengembalikannya saat keluar (tetap menghormati pengaturan Musik dan latar belakang aplikasi).
- `GhostARModel`: `apply(.success/.trapPassed)` dan tutorial memakai `react`, mengganti partikel, kata, suara, dan getaran. `RoundHUDState` mendapat `lastReaction` (efek + pemicu) untuk getaran, guncangan, dan angka meletup.
- `RoundHUDView`/`GhostARView`: angka meletup dari hantu, chip pecah atau meleleh, penanda kombo, guncangan HUD.

### 4.7 Tes

- Setiap `GhostGesture` punya efek; `punch` → `.punch`, `holdStill` → `.freeze`.
- Setiap efek: durasi ≤ 0,45 dtk, pose di progress 0 dan 1 netral (offset ≈ 0, skala ≈ 1, stretch ≈ 1), jadi tidak ada lompatan saat masuk atau keluar.
- `react` memotong `.reacting`, `.celebrating`, `.nudging`, dan fase terlempar; ditolak saat `.hidden/.shrinking/.growing/.lunging`.
- Hit-stop: pose tetap sama selama 0,07 dtk pertama.
- `comboPitch` dan `hapticIntensity`: nilai di batas bawah dan atas.
- Kata setiap efek ≤ 12 karakter dan punya terjemahan `id`.
- `RoundPulse`: jarak 0,6 dtk saat sisaWaktu 1 dan 0,3 dtk saat 0; ketukan tinggi hanya pada pengali ≥ 3; detak jantung saat nyawa 1; `nil` saat intro, hitung mundur, jeda, dan selesai.
- Lagu Home: `setMusicSuppressed(true)` menjeda lagu walau Musik menyala; `false` memutarnya lagi hanya jika Musik menyala dan aplikasi aktif.

## 5. Yang diserahkan ke pembangun

- Kurva gerak tiap efek, selama memenuhi tabel dan batas durasi.
- Warna dan jumlah partikel tiap efek.
- Resep sintesis ffmpeg tiap suara, termasuk ketukan irama.

## 6. Yang harus dicek di HP

- Apakah setiap efek terbaca jelas di mode wajah dan mode dunia, termasuk saat hantu di telapak.
- Apakah suara sintesis cukup enak didengar berulang kali.
- Apakah jeda beku 0,07 dtk terasa, atau perlu 0,05–0,1.
- Apakah irama terasa menegangkan tanpa melelahkan selama ronde 45–120 dtk, dan apakah sorak dan efek jurus tetap terdengar jelas di atasnya.
