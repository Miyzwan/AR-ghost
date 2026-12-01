# Jurus Hantu + Musik Ronde: Rencana Implementasi

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Setiap gestur yang berhasil menjadi "jurus" dengan akibat khas ke hantu (10 efek + hmph), respons yang nendang (jeda beku, nada kombo, getaran, angka meletup, chip pecah, banner kombo, guncangan HUD), dan lagu Home diganti irama ronde yang mengikuti waktu, kombo, dan nyawa.

**Architecture:**
- Semua keputusan ada di tipe murni yang diuji:
  - `ReactionEffect`: data efek per gestur.
  - `GhostMotion.react`: fase `.reacting` dengan jeda beku dan perpindahan mulus dari pose sebelumnya.
  - `RoundRules.comboPitch` / `hapticIntensity`.
  - `PulseScheduler`: ketukan irama berbasis timestamp.
  - `MusicPolicy`: kapan lagu Home berbunyi.
- `GhostARModel` menerjemahkan `RoundEvent` menjadi `react`, partikel bergambar, suara, dan petunjuk HUD.
- SwiftUI membaca `RoundHUDState` untuk getaran, angka, chip, banner, dan guncangan.

**Tech Stack:** Swift 5 mode (MainActor default), SwiftUI, RealityKit (`ParticleEmitterComponent`, `TextureResource`), AVFoundation (`AVAudioPlayer.rate`, `setVolume(_:fadeDuration:)`), Swift Testing, ffmpeg (hanya untuk membuat `.wav`).

**Spec:** `docs/superpowers/specs/2026-12-01-jurus-hantu-design.md` (baca dulu; nomor § merujuk ke sana)

## Global Constraints

- Tidak ada angka `RoundRules` lama yang berubah: jumlah perintah, nyawa, jebakan, waktu, bintang, dan XP tetap.
- Setiap efek: durasi total (termasuk jeda beku) **≤ 0,45 dtk**. Jeda beku **0,07 dtk**.
- Pose efek netral di awal dan akhir (offset ≈ 0, skala ≈ 1, stretch ≈ 1, rotasi ≈ identitas).
- Efek `.punch` tidak memanggil gerak baru dan tidak memotong fase terlempar.
- Nada kombo: `1 + 0,05 × streak`, paling tinggi **1,35**. Intensitas getaran: `0,6 + 0,1 × (pengali − 1)`, paling tinggi **1,0**.
- Irama: jarak `0,3 + 0,3 × sisaWaktu` dtk; **0,6** dtk saat `moving` dan tutorial; ketukan tinggi saat pengali ≥ 3; volume dasar 0,7 (0,85 pada x5); detak jantung "dug-dug" berjarak 0,12 dtk saat nyawa 1.
- Irama dan lagu Home diatur pengaturan **Musik**; efek jurus diatur **Efek Suara**; getaran diatur **Getaran**.
- Volume: efek jurus 0,8, sorak hantu 0,6, irama 0,5–0,85.
- Jangan pakai `asyncAfter`/`Timer` untuk gerak atau irama; waktu = timestamp `CACurrentMediaTime()` yang dioper ke tipe murni. `Task.sleep` di `.task` SwiftUI boleh untuk getaran beruntun dan banner (pola yang sudah ada).
- Komentar kode dalam bahasa Indonesia. Teks pengguna dalam bahasa Inggris di kode, dan setiap string baru punya terjemahan `id` di `AR2/Localizable.xcstrings` (urutan kunci tidak peka huruf besar, `indent=2`, `separators=(',', ' : ')`).
- Jangan menulis ternary dua literal string yang bertipe `LocalizedStringResource`; pakai `if/else` (compiler mati dengan signal 9).
- Tes: `xcodebuild test -project AR2.xcodeproj -scheme AR2 -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' -derivedDataPath <scratchpad>/dd` (tambah `-only-testing:AR2Tests/<Suite>` untuk satu suite).

## Review Focus

1. **Keberhasilan beruntun yang cepat**: efek baru memotong efek yang sedang jalan. Hantu tidak boleh melompat posisi; efek baru mulai dari pose terakhir. (Tugas 2: `reactInterruptsReactionWithoutSnap`)
2. **Berhasil saat hantu masih terpental setelah tinju**: efek non-tinju memotong pentalan tanpa melompat. Keberhasilan tinju sendiri tidak memotong pentalan. (Tugas 2: `reactFromKnockBackStartsAtKnockedPosition`, `punchEffectNeverInterruptsKnockBack`)
3. **Frame tersendat atau aplikasi kembali dari latar belakang**: irama tidak boleh memuntahkan banyak ketukan sekaligus. (Tugas 3: `longFrameGapDoesNotBurstBeats`)
4. **Musik dimatikan di tengah ronde, atau Pengaturan dibuka dari layar AR**: irama langsung diam, dan lagu Home tidak boleh berbunyi selama layar AR terbuka. (Tugas 4: `MusicPolicyTests`; Tugas 5 memeriksa pengaturan Musik di setiap ketukan)
5. **Mode dunia**: efek diambil dari gestur yang benar-benar diminta (gestur tangan pengganti), bukan gestur wajah aslinya. (Tugas 1: `worldModeUsesResolvedGestureReaction`)

---

### Tugas 1: `ReactionEffect` (data efek per gestur)

**Files:**
- Create: `AR2/AR/ReactionEffect.swift`
- Modify: `AR2/Localizable.xcstrings` (11 kata + terjemahan `id`)
- Test: `AR2Tests/ReactionEffectTests.swift`

**Interfaces:**
- Produces:
  - `enum ReactionEffect: CaseIterable, Equatable { case blow, love, scare, dizzy, bonk, tickle, pose, highFive, punch, freeze, hmph }`
  - `static let hitStop: TimeInterval = 0.07`
  - `var duration: TimeInterval` (total, termasuk jeda beku; `.punch` = 0)
  - `func pose(_ progress: Float, direction: Float, calm: Bool) -> (pose: StylePose, stretch: Float)`. `progress` 0…1 setelah jeda beku. `direction` ±1 (dipakai `blow`, `scare`, `tickle`). `calm` = Reduce Motion, sudut putar ×0,3.
  - `var word: LocalizedStringResource`
  - `var sound: String?` (`fx_<nama>`; `.punch` → `nil` karena `punch.mp3` sudah diputar)
  - `var haptic: ReactionHaptic`, dengan `struct ReactionHaptic: Equatable { enum Weight { case light, medium, heavy }; let weight: Weight; let taps: Int }`
  - `var particle: ReactionParticle?`, dengan `struct ReactionParticle: Equatable { enum Spread { case rise, sideways, ring, orbit, burst }; let symbol: String?; let color: SIMD3<Float>; let spread: Spread; let count: Int }`. `.punch` → `nil` (memakai semburan aura yang sudah ada).
  - `extension GhostGesture { var reaction: ReactionEffect }`
  - `static func blowDirection(ghostX: CGFloat?, faceX: CGFloat?, width: CGFloat, previous: Float) -> Float`

**Isi tabel** (§4.1, plus hmph):

| Efek | Gestur | Kata (en / id) | Suara | Getaran | Partikel |
|---|---|---|---|---|---|
| blow | cheekPuff, wave | Fwoosh! / Fuuh! | fx_blow | light ×1 | 💨 sideways 24 |
| love | smile, kiss | Aww! / Aww! | fx_love | light ×2 | ❤️ rise 18 |
| scare | mouthOpen, eyebrowRaise, tongueOut | Eek! / Iih! | fx_scare | medium ×1 | 💦 burst 20 |
| dizzy | shakeHead, tiltHead, hideFace | Woozy! / Pusiiing! | fx_dizzy | light ×3 | ⭐ orbit 12 |
| bonk | nod, fist | Bonk! / Duk! | fx_bonk | heavy ×1 | 💥 sideways 16 |
| tickle | point, pinch, touchGhost | Hihi! / Hihi! | fx_tickle | light ×2 | 💫 burst 16 |
| pose | wink, peace, thumbsUp, clap | Nice! / Keren! | fx_pose | medium ×1 | ✨ burst 24 |
| highFive | openPalm | High five! / Tos! | fx_highfive | heavy ×1 | `nil` symbol, ring 60 |
| punch | punch | Pow! / Bak! | `nil` | (none, taps 0) | `nil` |
| freeze | holdStill | Brrr! / Brrr! | fx_freeze | medium ×1 | ❄️ burst 20 |
| hmph | (jebakan dilewati) | Hmph! / Hmph! | fx_hmph | light ×1 | ☁️ rise 10 |

- [ ] **Step 1: Write the failing tests** in `ReactionEffectTests`:
  - `everyGestureHasAReaction`: `GhostGesture.allCases` → `reaction` sesuai tabel. Cek minimal `.punch → .punch`, `.holdStill → .freeze`, `.openPalm → .highFive`, `.cheekPuff → .blow`, `.kiss → .love`. Tidak ada gestur yang dipetakan ke `.hmph`.
  - `durationsFitTheTempo`: setiap efek selain `.punch` memenuhi `duration > hitStop && duration <= 0.45`; `.punch.duration == 0`.
  - `posesStartAndEndNeutral`: untuk setiap efek, `direction` ∈ {1, −1}, `calm` ∈ {false, true}, dan progress ∈ {0, 1}:
    - `simd_length(pose.offset) < 0.001`
    - `abs(pose.scale - 1) < 0.001`
    - `abs(stretch - 1) < 0.001`
    - `simd_length(pose.rotation.act([1,0,0]) - [1,0,0]) < 0.01`
  - `posesActuallyMove`: setiap efek selain `.punch` punya titik progress (cek 0,25 / 0,5 / 0,75) dengan offset, skala, stretch, atau rotasi yang berbeda dari netral. Tujuannya: tidak ada efek yang diam.
  - `calmReducesRotation`: untuk `.dizzy` di progress 0,5, sudut rotasi `calm: true` < sudut `calm: false`.
  - `wordsAreShort`: `String(localized: effect.word).count <= 12`.
  - `worldModeUsesResolvedGestureReaction`: `GhostGesture.smile.resolved(faceCamera: false).reaction == .pose` (smile → thumbsUp) dan `GhostGesture.cheekPuff.resolved(faceCamera: false).reaction == .blow` (→ wave).
  - `blowDirectionPointsAwayFromFace`:
    - `blowDirection(ghostX: 300, faceX: 200, width: 400, previous: 1) == 1`
    - `blowDirection(ghostX: 100, faceX: 200, width: 400, previous: 1) == -1`
    - hantu dalam 10% lebar dari wajah (`ghostX: 210, faceX: 200`) → `-previous`
    - `ghostX` atau `faceX` `nil` → `-previous`
- [ ] **Step 2: Run** `-only-testing:AR2Tests/ReactionEffectTests`. Expected: FAIL to compile, `ReactionEffect` belum ada.
- [ ] **Step 3: Implement** `ReactionEffect.swift`.
  - Kurva gerak per efek mengikuti §4.1. Bentuknya bebas selama memenuhi tes.
  - Kalikan amplitudo dengan `sin(p·π)` atau peluruhan supaya netral di ujung.
  - Rotasi penuh harus tepat kelipatan 2π di p = 1.
  - `euler(...)` di `MotionStyle+Pose.swift` bersifat `private`; buat helper `private` sendiri di `ReactionEffect.swift`.
  - Tambahkan 11 kata ke `Localizable.xcstrings` dengan terjemahan `id` dari tabel.
- [ ] **Step 4: Run** suite yang sama. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add ghost reaction effects per gesture`

### Tugas 2: `GhostMotion.react` (fase `.reacting`)

**Files:**
- Modify: `AR2/AR/GhostMotion.swift`
- Test: `AR2Tests/GhostMotionTests.swift`

**Interfaces:**
- Consumes: `ReactionEffect.duration`, `.hitStop`, `.pose(_:direction:calm:)` (Tugas 1)
- Produces:
  - `Phase.reacting`, dengan `acceptsGestures == true`
  - `var reduceMotion = false` (Reduce Motion: diteruskan sebagai `calm`, dan jeda beku menjadi 0,035)
  - `@discardableResult mutating func react(_ effect: ReactionEffect, direction: Float = 1, at now: TimeInterval) -> Bool`:
    - Menerima dari `.idle`, `.celebrating`, `.nudging`, `.reacting`, `.knockedAway`, `.knockedPause`, `.returning`.
    - Menolak `.punch` (selalu `false`, fase tidak berubah), dan menolak `.waiting/.rising/.shrinking/.hidden/.growing/.lunging`.

**Pendekatan:**
- `update(at:)` menyimpan `lastOffset` (posisi pose terakhir dikurangi `drift`).
- `react` menyimpan `reactionFrom = lastOffset`, efek, dan arahnya.
- Pose `.reacting`:
  - Selama jeda beku: posisi `drift + reactionFrom`, stretch 0,8, rotasi `sway`, skala `styleScale`. Pose ini konstan.
  - Setelah jeda beku: `p = (elapsed − hitStop) / (duration − hitStop)`, lalu `position = drift + reactionFrom × (1 − easeOut(p)) + effect.offset × layout.height`, dengan rotasi, skala, dan stretch dari efek.
- `nextStep`: `.reacting → (.idle, effect.duration)`. `punchReadyAt` tidak diubah.
- `celebrate(at:)` tetap ada untuk finale dan Home.

- [ ] **Step 1: Write the failing tests:**
  - `reactEntersReactingAndReturnsToIdle`: dari idle, `react(.love)` → `true`, fase `.reacting`, `acceptsGestures`. Pada `t + ReactionEffect.love.duration + 0.01` fase `.idle` dan posisi ≈ 0.
  - `hitStopHoldsThePose`: pose di `t + 0.01` == pose di `t + 0.06` (posisi, skala, stretch); stretch == 0,8.
  - `reactInterruptsReactionWithoutSnap`: `react(.bonk)`, update ke `t + 0.2` simpan posisi P. Lalu `react(.love, at: t + 0.2)` dan update di `t + 0.2` → posisi ≈ P (selisih < 0.001), fase `.reacting`.
  - `reactFromKnockBackStartsAtKnockedPosition`: dari idle, `punch(direction: [1,0,0])`, update ke titik `knockedPause` dan simpan posisi K. Lalu `react(.pose)` + update di waktu yang sama → posisi ≈ K. Setelah durasi efek, posisi ≈ 0.
  - `punchEffectNeverInterruptsKnockBack`: saat `.knockedAway`, `react(.punch)` → `false`, fase tetap `.knockedAway`.
  - `reactRefusedWhileHiddenOrLunging`: setelah `beginRelocation` dan update sampai `.hidden` → `react(.love) == false`; juga saat `.lunging`.
  - `reduceMotionShortensHitStop`: `reduceMotion = true` → pose di `t + 0.05` sudah berbeda dari pose di `t + 0.01`.
  - Perbarui `allSatisfy`/daftar `acceptsGestures` di tes lama bila menghitung jumlah fase.
- [ ] **Step 2: Run** `-only-testing:AR2Tests/GhostMotionTests`. Expected: FAIL to compile (`react`/`.reacting` belum ada).
- [ ] **Step 3: Implement** sesuai pendekatan di atas, dengan `switch` lengkap untuk `.reacting` di `update` dan `nextStep`.
- [ ] **Step 4: Run** suite yang sama. Expected: PASS semua, termasuk tes lama.
- [ ] **Step 5: Commit** `feat: let the ghost react to each move with hit-stop`

### Tugas 3: Nada kombo, intensitas getaran, dan `PulseScheduler`

**Files:**
- Modify: `AR2/Game/RoundRules.swift`
- Create: `AR2/Game/RoundPulse.swift`
- Test: `AR2Tests/RoundRulesTests.swift`, `AR2Tests/RoundPulseTests.swift`

**Interfaces:**
- Produces:
  - `RoundRules.comboPitch(streak: Int) -> Float`
  - `RoundRules.hapticIntensity(multiplier: Int) -> Double`
  - `struct PulseBeat: Equatable { enum Kind: Equatable { case base, high, heart }; let kind: Kind; let volume: Float; let at: TimeInterval }`, dengan `var sound: String` (`fx_beat`, `fx_beat_hi`, `fx_heart`)
  - `enum RoundPulse`:
    - `static func interval(timeFraction: Double?) -> TimeInterval`: `nil` → 0,6; selain itu `0,3 + 0,3 × clamp(0…1)`
    - `static func isAudible(_ phase: RoundEngine.Phase) -> Bool`: true hanya untuk `.command`, `.reacting`, `.moving`
  - `struct PulseScheduler { mutating func due(at now: TimeInterval, audible: Bool, timeFraction: Double?, multiplier: Int, hearts: Int) -> [PulseBeat] }`:
    - Mengembalikan ketukan dengan `at <= now`, urut waktu.
    - Saat `audible` false, antrean dikosongkan dan direset; ketukan pertama berbunyi begitu `audible` kembali true.
    - Satu "bar" dimulai di `nextBarAt` dan berisi:
      - `base` (volume 0,7, atau 0,85 bila pengali ≥ 5), atau dua `heart` (0,75) di `+0` dan `+0,12` bila nyawa = 1;
      - `high` (0,5) di `+interval/2` bila pengali ≥ 3.
    - Bar berikutnya di `nextBarAt + interval`, dengan interval dihitung saat bar dibuat.
    - Bila `nextBarAt < now − interval`, `nextBarAt` disetel ke `now` (tidak menyusul bar yang terlewat).

- [ ] **Step 1: Write the failing tests:**
  - `RoundRulesTests`:
    - `comboPitchRisesAndCaps`: streak 0 → 1,0; 3 → 1,15; 7 → 1,35; 20 → 1,35.
    - `hapticIntensityFollowsMultiplier`: 1 → 0,6; 3 → 0,8; 5 → 1,0; 9 → 1,0.
  - `RoundPulseTests`:
    - `intervalShrinksAsTimeRunsOut`: 1 → 0,6; 0 → 0,3; 0,5 → 0,45; `nil` → 0,6; 1,7 → 0,6; −0,2 → 0,3.
    - `audibleOnlyWhilePlaying`: `.command(...)`, `.reacting(until:)`, `.moving` → true; `.intro`, `.countdown`, `.paused`, `.over(.won)` → false.
    - `firstBeatIsImmediateThenSpaced`: `due(at: 10, audible: true, timeFraction: 1, multiplier: 1, hearts: 3)` → satu `base` di 10. `due(at: 10.5, …)` → kosong. `due(at: 10.6, …)` → satu `base`.
    - `comboAddsOffBeat`: pengali 3, timeFraction 1 → `due(at: 10)` = [base]; `due(at: 10.3)` = [high 0,5].
    - `maxComboBaseIsLouder`: pengali 5 → volume base 0,85.
    - `lastHeartPlaysHeartbeat`: nyawa 1 → `due(at: 10)` = [heart]; `due(at: 10.12)` = [heart]; tidak ada `base`.
    - `silenceResetsTheBar`: setelah ketukan di 10, `due(at: 10.2, audible: false)` → kosong; `due(at: 10.3, audible: true)` → [base] di 10,3.
    - `longFrameGapDoesNotBurstBeats`: ketukan di 10, lalu `due(at: 13, …)` → paling banyak 1 `base`.
- [ ] **Step 2: Run** `-only-testing:AR2Tests/RoundRulesTests -only-testing:AR2Tests/RoundPulseTests`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** sesuai Interfaces. `PulseScheduler` menyimpan `nextBarAt: TimeInterval?` dan `pending: [PulseBeat]`.
- [ ] **Step 4: Run** perintah yang sama. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add combo pitch, haptic intensity and round pulse`

### Tugas 4: Suara baru, nada di `SoundManager`, dan `MusicPolicy`

**Files:**
- Create: `scripts/make-sfx.sh`, `AR2/Sounds/fx_*.wav` (14 file), `AR2/Audio/MusicPolicy.swift`
- Modify: `AR2/Audio/SoundManager.swift`, `AR2/Views/GhostARView.swift` (onAppear/onDisappear)
- Test: `AR2Tests/MusicPolicyTests.swift`

**Interfaces:**
- Consumes: `PulseBeat` (Tugas 3)
- Produces:
  - File (nama tepat): `fx_blow`, `fx_love`, `fx_scare`, `fx_dizzy`, `fx_bonk`, `fx_tickle`, `fx_pose`, `fx_highfive`, `fx_freeze`, `fx_hmph`, `fx_combo`, `fx_beat`, `fx_beat_hi`, `fx_heart`
  - `nonisolated enum MusicPolicy { static func shouldPlay(enabled: Bool, appActive: Bool, suppressed: Bool) -> Bool }`
  - `SoundManager.play(sound name: String, volume: Float = 1, rate: Float = 1)`. Player `.wav` dibuat dengan `enableRate = true` sebelum `prepareToPlay`; `rate` di-clamp 0,5…2.
  - `SoundManager.playPulse(_ beat: PulseBeat)`: berbunyi hanya bila pengaturan **Musik** menyala (bukan Efek Suara).
  - `SoundManager.setMusicSuppressed(_ suppressed: Bool)`:
    - `true`: `setVolume(0, fadeDuration: 1)`, lalu jeda setelah 1 dtk lewat `Task.sleep`, tapi hanya jika masih ditekan.
    - `false`: volume diset 0, lalu putar dan `setVolume(1, fadeDuration: 1)` bila `MusicPolicy` mengizinkan.
    - `updateMusicPlayback()` memakai `MusicPolicy`.

- [ ] **Step 1: Write the failing test** `MusicPolicyTests.musicPlaysOnlyWhenEnabledActiveAndNotSuppressed`. Hanya `(true, true, false)` → true; tujuh kombinasi lain → false.
- [ ] **Step 2: Run** `-only-testing:AR2Tests/MusicPolicyTests`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** `MusicPolicy` dan perubahan `SoundManager`. Di `GhostARView`: `.onAppear { SoundManager.shared.setMusicSuppressed(true) }`, `.onDisappear { SoundManager.shared.setMusicSuppressed(false) }`.
- [ ] **Step 4: Write `scripts/make-sfx.sh`** (bash, `set -euo pipefail`, ffmpeg `-f lavfi`):
  - Keluaran 44,1 kHz mono PCM 16-bit ke `AR2/Sounds/`, puncak dinormalisasi ke −1 dBFS (dua lintasan: `volumedetect` lalu `volume`).
  - Panjang: efek ≤ 0,5 dtk; `fx_beat`/`fx_beat_hi`/`fx_heart` ≤ 0,15 dtk; `fx_combo` ≤ 0,6 dtk.
  - Karakter: tiup = derau tersaring yang menyapu; sayang = dua nada naik lembut; kaget = sapuan naik cepat; pusing = nada bergoyang turun; bonk = sinus jatuh + "boing"; geli = tiga blip tinggi; gaya = "ting" berkilau; tos = tepukan derau pendek; beku = kerlip tinggi; hmph = dengus derau rendah; combo = arpeggio naik; beat = dentum rendah ~60 Hz; beat_hi = derau tinggi sangat pendek; heart = dentum lebih rendah dan teredam.
  - Resep tepatnya diserahkan ke pembangun (§5).
  - Jalankan skripnya.
- [ ] **Step 5: Verify**: `for f in AR2/Sounds/fx_*.wav; do afinfo "$f" | grep -E "duration"; done`. Expected: 14 file, durasi sesuai batas di atas.
- [ ] **Step 6: Run** `MusicPolicyTests` dan build penuh. Expected: PASS dan BUILD SUCCEEDED.
- [ ] **Step 7: Commit** `feat: add move sounds, pitched playback and quiet Home music in AR`

### Tugas 5: Menyambungkan jurus dan irama di `GhostARModel`

**Files:**
- Create: `AR2/AR/ReactionParticles.swift`
- Modify: `AR2/AR/GhostARModel.swift`, `AR2/AR/RoundHUDState.swift`, `AR2/Localizable.xcstrings` (hapus kunci "Not fooled!" bila tidak dipakai lagi)

**Interfaces:**
- Consumes: Tugas 1–4.
- Produces (untuk Tugas 6):
  - `RoundHUDState.reactionCount: Int`: naik setiap kali efek dimainkan (sukses, jebakan dilewati, tutorial maju).
  - `RoundHUDState.lastReaction: ReactionEffect?`
  - `RoundHUDState.hapticIntensity: Double`
  - `RoundHUDState.comboUpCount: Int`: naik saat pengali naik.
  - `ReactionParticles.texture(for symbol: String) -> TextureResource?`: emoji dirender 64×64 lewat `UIGraphicsImageRenderer`, lalu `TextureResource(image:options: .init(semantic: .color))`, di-cache per simbol. `nil` dan log bila gagal.

**Langkah-langkah di model:**
- `.commandStarted(command)`: simpan `commandGesture = command.gesture`.
- Di `handleGestureCompleted`, ambil `expectedGesture` sebelum memanggil tutorial, lalu teruskan ke `handleTutorial(_:gesture:motion:now:)`.
- `.success(points)`:
  - `effect = commandGesture?.reaction ?? .pose`.
  - Bila `effect != .punch`: `motion.react(effect, direction: blowDirection, at: now)`, dengan `blowDirection` dari `ReactionEffect.blowDirection(ghostX:faceX:width:previous:)` memakai `screenLayout` (simpan `previous`).
  - Partikel efek (`spawnReaction`). Untuk `.punch` dan `highFive`, pakai `spawnBurst` / partikel tanpa gambar.
  - Suara efek di 0,8 dan sorak hantu di 0,6, keduanya dengan `rate = RoundRules.comboPitch(streak: round?.streak ?? 0)`.
  - `cheer = effect.word`.
  - `hud.lastReaction = effect`, `hud.reactionCount += 1`, `hud.hapticIntensity = RoundRules.hapticIntensity(multiplier: round?.multiplier ?? 1)`.
  - Pertahankan `hud.successCount`/`lastPoints` seperti sekarang.
- **Kombo naik**: bandingkan pengali sebelum dan sesudah event. Bila naik: `hud.comboUpCount += 1`, putar `fx_combo`, dan semburan aura berikutnya ×1,5 (parameter `scale` pada `spawnBurst`).
- `.trapPassed`: `react(.hmph)`, partikel dan suara hmph, `cheer = ReactionEffect.hmph.word`, dan pembaruan `hud` yang sama.
- Tutorial `.advanced`: efek dari gestur langkah itu (sama seperti sukses, tanpa kombo).
- `.miss`: tidak berubah.
- **Partikel** `spawnReaction(_:now:)` meniru `spawnBurst`:
  - `mainEmitter.image = texture`, warna tetap (bukan evolving ke putih bila ada gambar), ukuran ~0,02 × sizeFactor.
  - Spread: `rise` = akselerasi +Y tanpa gravitasi; `sideways` = arah ±X mengikuti `direction`; `ring` = `emitterShape = .torus` atau lingkaran, kecepatan radial; `orbit` = lahir di atas kepala, kecepatan kecil, umur 0,8; `burst` = bola seperti sekarang.
  - Memakai slot `burst` yang sama.
- **Irama**: properti `pulse = PulseScheduler()`. Di `updateRound`, setelah engine diperbarui:
  - `audible`:
    - `round`: `RoundPulse.isAudible(engine.phase)`;
    - `tutorial`: `true`;
    - lalu `&& hud.pauseReason == nil && roundSummary == nil && !isEndingRound`.
  - `timeFraction`: `engine.timeRemaining(at:)` hanya saat `.command`, selain itu `nil`.
  - Setiap ketukan dari `pulse.due(...)` → `SoundManager.shared.playPulse(_:)`.
  - Reset `pulse` di `clearRoundState`.
- `motion.reduceMotion = UIAccessibility.isReduceMotionEnabled` saat `GhostMotion` dibuat.
- Tambahkan 14 nama `fx_*` ke `sharedSounds` untuk di-preload.

- [ ] **Step 1: Implement** semua di atas. Pakai if/else untuk kata, bukan ternary.
- [ ] **Step 2: Run** build penuh dan seluruh tes. Expected: BUILD SUCCEEDED, semua tes PASS.
- [ ] **Step 3: Verify** dengan grep bahwa `motion.celebrate(` tidak lagi dipanggil dari `.success`, `.trapPassed`, atau tutorial `.advanced` (hanya finale). Expected: hanya panggilan finale yang tersisa.
- [ ] **Step 4: Commit** `feat: play ghost reactions, particles and round pulse in AR`

### Tugas 6: HUD yang nendang

**Files:**
- Modify: `AR2/Views/GhostARView.swift`, `AR2/Views/RoundHUDView.swift`, `AR2/Views/StoryOverlayView.swift` (`CheerLayer`/`CheerPopView`), `AR2/Localizable.xcstrings` ("COMBO x%lld!" → id "KOMBO x%lld!")

**Interfaces:**
- Consumes: `hud.reactionCount`, `lastReaction`, `hapticIntensity`, `comboUpCount`, `lastPoints`, `successCount`, dan `model.screenLayout` (Tugas 5).
- Produces: `struct ComboBanner: View { let multiplier: Int }` di `RoundHUDView.swift`. `RoundStatusBar(hud:showsPointsPop:)`.

**Perubahan:**
1. **Getaran per efek.**
   - Ganti `.sensoryFeedback(trigger: hud.successCount)` dengan `.task(id: hud.reactionCount)`.
   - Bila getaran menyala dan `lastReaction` ada: `haptic.taps` kali `UIImpactFeedbackGenerator(style:)` (light/medium/heavy) dengan `.impactOccurred(intensity: hud.hapticIntensity)`, berjarak 0,08 dtk.
   - Getaran tinju (`punchCount`) tetap.
2. **Angka meletup dari hantu.**
   - `CheerLayer` menerima `points: Int?` dan menampilkan "+\(points)" di bawah kata. Angka naik 24 pt dan memudar dalam 0,6 dtk.
   - `points` berisi `hud.lastPoints` untuk sukses dan jebakan dilewati, dan `nil` untuk meleset.
   - `RoundStatusBar` hanya menampilkan "+poin" di bawah skor bila `model.screenLayout == nil`.
3. **Chip pecah atau meleleh.** Transisi hapus `CommandChip` mengikuti `hud.lastReaction` saat chip hilang:
   - efek biasa → membesar 1,15× + kedip putih + hilang (0,2 dtk);
   - `.hmph` → turun 30 pt sambil memudar (meleleh);
   - meleset atau lainnya → memudar biasa.
   - Masuknya chip tetap seperti sekarang.
4. **Banner kombo.** `.task(id: hud.comboUpCount)` menampilkan `ComboBanner(multiplier: hud.multiplier)` selama 0,7 dtk, di tengah atas di bawah bar status. Teksnya "COMBO x\(n)!", huruf besar, warna aksen, muncul dengan pegas.
5. **Guncangan HUD.**
   - Saat `reactionCount` berubah dan `lastReaction` ∈ {bonk, highFive, punch}: lapisan HUD (bar status, chip, kartu) bergeser ±6 pt selama 0,15 dtk lewat `keyframeAnimator`.
   - Kamera dan `ARViewContainer` tidak ikut bergeser.
   - Tidak ada guncangan bila `reduceMotion`.

- [ ] **Step 1: Implement** perubahan 1–5.
- [ ] **Step 2: Run** build penuh dan seluruh tes. Expected: BUILD SUCCEEDED, semua tes PASS.
- [ ] **Step 3: Verify** kunci baru di xcstrings punya `id`. Jalankan skrip Python kecil yang memeriksa bahwa setiap kunci yang ditambahkan Tugas 1 dan 6 punya `localizations.id`. Expected: tidak ada yang hilang.
- [ ] **Step 4: Commit** `feat: punchier HUD with per-move haptics, popping points and combo banner`

### Tugas 7: Dokumentasi dan suite penuh

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Update `CLAUDE.md`:**
  - Paragraf **Juice**: efek per gestur lewat `ReactionEffect` dan `GhostMotion.react`, yang menggantikan `celebrate` di ronde.
  - Partikel bergambar dari emoji (`ReactionParticles`).
  - Nada kombo lewat `AVAudioPlayer.rate`.
  - Irama ronde lewat `PulseScheduler`, dan lagu Home dipudarkan di AR lewat `MusicPolicy`.
  - Suara `fx_*` dibuat oleh `scripts/make-sfx.sh` (dapat diganti file Kenney dengan nama yang sama).
- [ ] **Step 2: Run** seluruh tes. Expected: `** TEST SUCCEEDED **`, 0 gagal.
- [ ] **Step 3: Commit** `docs: describe ghost reactions and round pulse`

### Titik cek perangkat (pengguna, di iPhone)

1. Mainkan Mister Q dengan `-debug.roundSeed 42`:
   - Apakah setiap efek terbaca jelas dan terasa berbeda?
   - Apakah jeda beku terasa?
   - Apakah angka meletup di dekat hantu?
2. Buat kombo sampai x3 dan x5: nada naik, ketukan tinggi muncul, banner kombo tampil, dan getaran menguat.
3. Sisakan satu nyawa: detak jantung dan vinyet merah.
4. Musik: lagu Home memudar saat masuk AR dan kembali saat keluar. Matikan Musik di Pengaturan saat ronde berjalan: irama diam.
5. Mode dunia (`-debug.forceWorldMode YES`): efek tetap jelas di lantai.
6. Hasilnya menentukan penyetelan: jeda beku (0,05–0,1), volume irama, dan suara yang perlu diganti paket Kenney.
