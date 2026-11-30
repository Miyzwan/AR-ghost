# Ronde Kilat + Level Pemain: Rencana Implementasi

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mengganti alur cerita 3 langkah dengan ronde kilat. Tiap hantu menjadi satu level dengan perintah gestur bertempo, jebakan "Ghost says", 3 nyawa, jumpscare, bintang, dan level pemain dengan hadiah kosmetik.

**Architecture:**
- Semua aturan permainan ada di tipe murni berbasis timestamp di `AR2/Game/` dan diuji dengan Swift Testing:
  - `RoundEngine`, `CommandDeck`, `TrackingGate`, `TutorialScript`,
  - `PlayerProgress`, `CosmeticCatalog`, `ProgressRules`.
- `GhostARModel` tetap satu-satunya yang menyentuh ARKit/RealityKit. Ia meneruskan gestur ke mesin dan menerjemahkan `RoundEvent` menjadi animasi (`GhostMotion` dengan `Tempo.arcade`), suara, dan partikel.
- SwiftUI membaca satu struct `RoundHUDState`.

**Tech Stack:** Swift 5 mode (MainActor default), SwiftUI, RealityKit/ARKit, Vision, Swift Testing, `Localizable.xcstrings`.

**Spec:** `docs/superpowers/specs/2026-12-01-ronde-kilat-design.md` (baca dulu; nomor § di bawah merujuk ke sana)

## Global Constraints

- Deployment target iOS 26.2; tanpa dependensi paket; file baru di `AR2/` atau `AR2Tests/` otomatis masuk target (termasuk subfolder baru `AR2/Game/`).
- Semua tipe implisit `@MainActor`; kode yang jalan di antrean Vision harus `nonisolated` (tidak ada di rencana ini selain yang sudah ada).
- Komentar kode dalam **bahasa Indonesia**. Teks untuk pengguna ditulis dalam **bahasa Inggris** di kode, dan **setiap string baru wajib punya terjemahan `id`** di `AR2/Localizable.xcstrings`.
- Jangan pernah memakai `asyncAfter`/`Timer` untuk animasi atau aturan permainan. Semua waktu memakai timestamp `CACurrentMediaTime()` yang dioper ke tipe murni.
- Kalimat di gelembung ≤ 72 karakter, dan tidak boleh menyebut nama gestur. Chip perintah (`GhostGesture.instruction`) yang menyebutnya.
- Simulator tidak bisa AR. Perilaku AR hanya diverifikasi di iPhone pengguna (titik cek perangkat).
- Perintah uji, ditulis `$TEST` di bawah:
  `xcodebuild test -project AR2.xcodeproj -scheme AR2 -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'`
  Lulus = baris `** TEST SUCCEEDED **`.
- Perintah build, ditulis `$BUILD` di bawah:
  `xcodebuild -project AR2.xcodeproj -scheme AR2 -destination 'generic/platform=iOS Simulator' build`
  Lulus = `** BUILD SUCCEEDED **`.
- Kerjakan di branch baru `feature/ronde-kilat` yang dibuat dari `appstore-readiness`. Commit per tugas hanya bila pengguna sudah mengizinkan commit untuk sesi eksekusi ini.

## Review Focus

1. **Wajah hilang karena perintah "tutup wajah"** tidak boleh menjeda ronde, termasuk 1 dtk setelahnya. Diuji di Task 5 (`hideFaceNeverPauses`, `graceAfterHideFace`).
2. **Jeda saat hantu sedang bereaksi atau pindah,** lalu dilanjutkan: waktu bergeser, tidak ada perintah yang hilang atau terlewat. Diuji di Task 4 (`pauseDuringReactingShiftsTime`).
3. **Perintah ke-25 meleset dengan ♥ terakhir** harus kalah, bukan menang. Diuji di Task 4 (`lastCommandMissOnLastHeartLoses`).
4. **Gestur yang masih ditahan saat perintah baru muncul,** atau pasangan gestur yang saling menyiratkan, tidak boleh langsung selesai. Diuji di Task 3 (`neverRepeatsOrFollowsAnImpliedGesture`) dan Task 9 (`smileAlreadyHeldNeedsRelease`, `fistAlreadyHeldNeedsRelease`, `clapNeedsHandsApartFirst`).
5. **Migrasi pengguna lama berjalan dua kali** saat aplikasi dibuka ulang, sehingga XP berlipat. Diuji di Task 8 (`migrationRunsOnce`).

---

## Peta file

| File | Status | Tanggung jawab |
|---|---|---|
| `AR2/Game/RoundRules.swift` | baru | Konstanta §5, `GhostGesture.timeFactor/isTrappable`, pasangan terlarang, pengali, bintang |
| `AR2/Model/GhostChallenge.swift` | baru | Profil per hantu (tabel §5) |
| `AR2/Game/CommandDeck.swift` | baru | `Command`, `CommandSource`, `SeededGenerator`, `CommandDeck`, `SpotPicker` |
| `AR2/Game/RoundEngine.swift` | baru | Mesin keadaan ronde |
| `AR2/Game/TrackingGate.swift` | baru | Kapan jeda/lanjut karena wajah/bidang hilang |
| `AR2/Game/TutorialScript.swift` | baru | Tutorial 3 latihan + 1 jebakan |
| `AR2/Game/PlayerProgress.swift` | baru | XP, kurva level |
| `AR2/Game/Cosmetics.swift` | baru | 30 kosmetik (1 bawaan + 29 hadiah) |
| `AR2/Game/ProgressRules.swift` | baru | `GhostRecord`, `SavedProgress`, buka-kunci, `finishRound`, migrasi |
| `AR2/AR/GhostARModel+Round.swift` | baru | Logika ronde di model (extension) |
| `AR2/Views/RoundHUDView.swift` | baru | ♥, skor, pengali, ⏸, chip perintah, hitung mundur, menu jeda |
| `AR2/Views/RoundResultView.swift` | baru | Layar hasil + `LevelUpView` |
| `AR2/Views/CollectionView.swift` | baru | Sheet Koleksi |
| `AR2/Model/GhostStory.swift` | ubah | `.clap` di `GhostGesture` |
| `AR2/Model/Ghost.swift` | ubah | Field `challenge` + 10 nilai |
| `AR2/AR/FaceGestureDetector.swift`, `AR2/AR/HandGestureDetector.swift` | ubah | Aturan awal-baru, `stillDuration` bisa disetel |
| `AR2/AR/GhostMotion.swift` | ubah | `Tempo`, `.lunging` |
| `AR2/AR/GhostARModel.swift` | ubah | Ganti `StoryProgress` → ronde |
| `AR2/Audio/SoundManager.swift` | ubah | `play(sound:volume:pitch:)` |
| `AR2/Support/AppSettings.swift` | ubah | Kunci baru |
| `AR2/Views/GhostARView.swift`, `StoryOverlayView.swift`, `HomeView.swift`, `SettingsView.swift`, `OnboardingView.swift`, `PhotoPreviewView.swift` | ubah | UI |
| `AR2/AR/StoryProgress.swift`, `AR2Tests/StoryProgressTests.swift` | hapus | Digantikan `RoundEngine` |

---

### Task 1: Aturan dasar dan gestur `.clap`

**Files:**
- Create: `AR2/Game/RoundRules.swift`
- Modify: `AR2/Model/GhostStory.swift` (enum `GhostGesture`: tambah `case clap` di baris "Tangan", lalu lengkapi setiap `switch` yang wajib: `symbol` → `"hands.clap.fill"`, `instruction` → `"Clap your hands"` + terjemahan id `"Tepuk tangan"`)
- Test: `AR2Tests/RoundRulesTests.swift`

**Interfaces:**
- Produces:
  - `enum RoundRules` dengan konstanta:
    - `hearts = 3`, `commandsToWin = 25`, `decay = 0.95`
    - `floorTime = 1.6`, `trapWindow = 1.6`
    - `trapFreeCommands = 5`, `trapRampEnd = 15`, `trapStartRate = 0.10`
    - `holdStillDuration = 1.5`, `holdStillSlack = 2.0`
    - `reactDuration = 0.35`, `missDuration = 0.6`, `introDuration = 2.5`, `countdownDuration = 3.0`
    - `winBonus = 1000`, `basePoints = 100`, `speedBonus = 100`, `trapPoints = 50`
    - `maxMultiplier = 5`, `streakPerMultiplier = 4`
    - `starThresholds = [1500, 4000, 8000]`
    - `relocateSpeedupAfter = 12`, `signatureShare = 0.5`
  - `static func isForbidden(_ previous: GhostGesture, then next: GhostGesture) -> Bool`
  - `static func multiplier(streak: Int) -> Int`
  - `static func stars(for score: Int) -> Int`
  - `extension GhostGesture { var timeFactor: Double; var isTrappable: Bool }`

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct RoundRulesTests {
    @Test func timeFactorsFollowTheSpec() {
        #expect(GhostGesture.smile.timeFactor == 1.0)
        #expect(GhostGesture.punch.timeFactor == 1.0)
        for slow in [GhostGesture.nod, .shakeHead, .wave, .touchGhost, .hideFace, .clap] {
            #expect(slow.timeFactor == 1.5, "\(slow)")
        }
    }

    @Test func holdStillAndHideFaceAreNeverTraps() {
        #expect(!GhostGesture.holdStill.isTrappable)
        #expect(!GhostGesture.hideFace.isTrappable)
        #expect(GhostGesture.smile.isTrappable)
    }

    @Test func impliedPairsAreForbiddenBothWays() {
        let pairs: [(GhostGesture, GhostGesture)] = [(.openPalm, .wave), (.fist, .punch), (.mouthOpen, .tongueOut), (.kiss, .cheekPuff)]
        for (a, b) in pairs {
            #expect(RoundRules.isForbidden(a, then: b))
            #expect(RoundRules.isForbidden(b, then: a))
        }
        #expect(RoundRules.isForbidden(.smile, then: .smile))
        #expect(!RoundRules.isForbidden(.smile, then: .wink))
    }

    @Test func multiplierGrowsEveryFourAndCapsAtFive() {
        #expect(RoundRules.multiplier(streak: 0) == 1)
        #expect(RoundRules.multiplier(streak: 3) == 1)
        #expect(RoundRules.multiplier(streak: 4) == 2)
        #expect(RoundRules.multiplier(streak: 16) == 5)
        #expect(RoundRules.multiplier(streak: 40) == 5)
    }

    @Test func starsFromScore() {
        #expect(RoundRules.stars(for: 1499) == 0)
        #expect(RoundRules.stars(for: 1500) == 1)
        #expect(RoundRules.stars(for: 4000) == 2)
        #expect(RoundRules.stars(for: 8000) == 3)
    }
}
```

- [ ] **Step 2:** Jalankan `$TEST -only-testing:AR2Tests/RoundRulesTests`. Expected: gagal kompilasi ("cannot find 'RoundRules'").
- [ ] **Step 3:** Implementasikan `RoundRules`, `timeFactor` (1,5 untuk nod/shakeHead/wave/touchGhost/hideFace/clap; holdStill 1,0 karena durasinya dihitung khusus; sisanya 1,0), dan `isTrappable` (`false` untuk holdStill dan hideFace). Tambahkan `.clap` ke `GhostGesture`: `requiresFace` false, `worldFallback` self.
- [ ] **Step 4:** Jalankan `$TEST`. Expected: semua tes lulus, termasuk `GhostStoryCatalogTests`.
- [ ] **Step 5:** Commit: `feat: add round rules and clap gesture`.

---

### Task 2: Profil tantangan per hantu

**Files:**
- Create: `AR2/Model/GhostChallenge.swift`
- Modify: `AR2/Model/Ghost.swift`: tambah `let challenge: GhostChallenge` ke `Ghost` dan isi 10 entri katalog sesuai tabel di bawah. Tambah `var signatureGestures: [GhostGesture] { story.steps.map(\.gesture) }`.
- Test: `AR2Tests/GhostChallengeTests.swift`

**Interfaces:**
- Consumes: `RoundRules` (Task 1)
- Produces:
  - `struct GhostChallenge: Equatable { let startTime: TimeInterval; let maxTrapRate: Double; let relocateEvery: Int }`
  - `func commandTime(at index: Int) -> TimeInterval`, yaitu `max(floorTime, startTime × decay^index)`
  - `func trapRate(at index: Int) -> Double`:
    - 0 bila `index < 5`;
    - linear dari `min(0.10, maxTrapRate)` di indeks 5 ke `maxTrapRate` di indeks 15;
    - tetap `maxTrapRate` setelah itu.
  - `func relocationInterval(afterCompleted count: Int) -> Int`: `relocateEvery` bila `count ≤ 12`, lalu `max(1, relocateEvery − 1)`.

Nilai, berurutan sesuai katalog (startTime, maxTrapRate, relocateEvery):

| Hantu | Nilai |
|---|---|
| Cute | 5.0, 0.15, 4 |
| Scary | 3.8, 0.20, 3 |
| Boo | 4.5, 0.15, 4 |
| Wavy | 4.2, 0.20, 3 |
| Mochi | 4.5, 0.15, 4 |
| Nori | 4.0, 0.20, 2 |
| Witch | 3.8, 0.20, 3 |
| Reaper | 4.0, 0.35, 3 |
| Captain | 3.6, 0.25, 3 |
| Pixel | 3.2, 0.25, 2 |

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct GhostChallengeTests {
    private let misterQ = GhostCatalog.all[0].challenge

    @Test func commandTimeShrinksToTheFloor() {
        #expect(misterQ.commandTime(at: 0) == 5.0)
        #expect(abs(misterQ.commandTime(at: 1) - 4.75) < 0.0001)
        #expect(misterQ.commandTime(at: 200) == RoundRules.floorTime)
    }

    @Test func trapRateRampsFromCommandFive() {
        #expect(misterQ.trapRate(at: 4) == 0)
        #expect(abs(misterQ.trapRate(at: 5) - 0.10) < 0.0001)
        #expect(abs(misterQ.trapRate(at: 10) - 0.125) < 0.0001)
        #expect(abs(misterQ.trapRate(at: 30) - 0.15) < 0.0001)
        let noTraps = GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 3)
        #expect(noTraps.trapRate(at: 20) == 0)
    }

    @Test func relocationSpeedsUpAfterTwelve() {
        let nori = GhostCatalog.all[5].challenge
        #expect(nori.relocationInterval(afterCompleted: 12) == 2)
        #expect(nori.relocationInterval(afterCompleted: 13) == 1)
        #expect(misterQ.relocationInterval(afterCompleted: 13) == 3)
    }

    @Test func pixelIsTheFastestAndReaperTheTrickiest() {
        let all = GhostCatalog.all.map(\.challenge)
        #expect(all.map(\.startTime).min() == GhostCatalog.all[9].challenge.startTime)
        #expect(all.map(\.maxTrapRate).max() == GhostCatalog.all[7].challenge.maxTrapRate)
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/GhostChallengeTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan `GhostChallenge` dan isi katalog.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add per-ghost challenge profiles`.

---

### Task 3: Pembuat perintah dan pemilih titik

**Files:**
- Create: `AR2/Game/CommandDeck.swift`
- Test: `AR2Tests/CommandDeckTests.swift`

**Interfaces:**
- Consumes: `RoundRules`, `GhostChallenge`, `GhostGesture.resolved(faceCamera:)`
- Produces:
  - `struct Command: Equatable { let gesture: GhostGesture; let isTrap: Bool; let duration: TimeInterval }`
  - `protocol CommandSource { mutating func next(index: Int, ghostOnScreen: Bool) -> Command }`
  - `struct SeededGenerator: RandomNumberGenerator { init(seed: UInt64) }` (SplitMix64)
  - `struct CommandDeck: CommandSource { init(challenge: GhostChallenge, signature: [GhostGesture], faceCamera: Bool, seed: UInt64); static func sharedPool(faceCamera: Bool) -> [GhostGesture] }`
  - `struct SpotPicker { init(seed: UInt64); mutating func next(after current: BodySpot) -> BodySpot }`, memilih dari `[.aboveHead, .besideHead(.left), .besideHead(.right), .inFrontOfFace, .peekBehindHead, .shoulder(.left), .shoulder(.right), .chest, .palm]`, tidak pernah sama dengan `current`.

Algoritma `next`:
1. Kumpulan kandidat:
   - Dengan peluang `signatureShare`, ambil dari gestur khas yang di-`resolved`. Kalau tidak, ambil dari `sharedPool`.
   - `sharedPool` = semua case kecuali `hideFace` dan `holdStill`. Di mode dunia, gestur `requiresFace` juga dibuang.
2. Saring kandidat:
   - buang `isForbidden(previous, then:)`;
   - buang `touchGhost` bila `!ghostOnScreen`;
   - bila kumpulan khas jadi kosong, pakai kumpulan umum.
3. Jebakan bila semua terpenuhi:
   - `index ≥ trapFreeCommands`,
   - perintah sebelumnya bukan jebakan,
   - `gesture.isTrappable`,
   - `rng < trapRate(at: index)`.
4. Durasi:
   - jebakan → `trapWindow`;
   - `holdStill` → `holdStillDuration + holdStillSlack`;
   - lainnya → `commandTime(at: index) × timeFactor`.

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct CommandDeckTests {
    private func deck(_ ghost: Int = 0, face: Bool = true, seed: UInt64 = 7) -> CommandDeck {
        let g = GhostCatalog.all[ghost]
        return CommandDeck(challenge: g.challenge, signature: g.signatureGestures, faceCamera: face, seed: seed)
    }
    private func draw(_ d: inout CommandDeck, _ n: Int, onScreen: Bool = true) -> [Command] {
        (0..<n).map { d.next(index: $0, ghostOnScreen: onScreen) }
    }

    @Test func sameSeedSameCommands() {
        var a = deck(), b = deck()
        #expect(draw(&a, 50) == draw(&b, 50))
    }

    @Test func neverRepeatsOrFollowsAnImpliedGesture() {
        for seed in 0..<20 {
            var d = deck(1, seed: UInt64(seed))
            let gestures = draw(&d, 60).map(\.gesture)
            for (a, b) in zip(gestures, gestures.dropFirst()) {
                #expect(!RoundRules.isForbidden(a, then: b), "\(a) → \(b)")
            }
        }
    }

    @Test func trapsFollowTheirRules() {
        var d = deck(7) // Reaper: jebakan terbanyak
        let commands = draw(&d, 400)
        #expect(commands.prefix(5).allSatisfy { !$0.isTrap })
        for (a, b) in zip(commands, commands.dropFirst()) { #expect(!(a.isTrap && b.isTrap)) }
        #expect(commands.filter(\.isTrap).allSatisfy { $0.gesture.isTrappable && $0.duration == RoundRules.trapWindow })
        #expect(commands.contains(where: \.isTrap))
    }

    @Test func worldModeHasNoFaceGestures() {
        var d = deck(1, face: false)
        #expect(draw(&d, 200).allSatisfy { !$0.gesture.requiresFace && $0.gesture != .hideFace })
    }

    @Test func noTouchWhenGhostOffScreen() {
        var d = deck(2) // Boo: touchGhost adalah gestur khas
        #expect(draw(&d, 200, onScreen: false).allSatisfy { $0.gesture != .touchGhost })
    }

    @Test func aboutHalfAreSignatureGestures() {
        var d = deck(0, seed: 99)
        let signature = Set(GhostCatalog.all[0].signatureGestures)
        let share = Double(draw(&d, 1000).filter { signature.contains($0.gesture) }.count) / 1000
        // 50% khas + sebagian kecil dari kumpulan umum yang juga memuat gestur khas
        #expect(share > 0.45 && share < 0.7)
    }

    @Test func durationsFollowTheCurve() {
        var d = deck(0)
        let first = d.next(index: 0, ghostOnScreen: true)
        let expected = first.gesture == .holdStill
            ? RoundRules.holdStillDuration + RoundRules.holdStillSlack
            : 5.0 * first.gesture.timeFactor
        #expect(abs(first.duration - expected) < 0.0001)
    }

    @Test func spotPickerNeverRepeats() {
        var picker = SpotPicker(seed: 3)
        var spot = BodySpot.aboveHead
        for _ in 0..<100 {
            let next = picker.next(after: spot)
            #expect(next != spot)
            spot = next
        }
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/CommandDeckTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan sesuai algoritma di atas.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add seeded command deck and spot picker`.

---

### Task 4: Mesin ronde

**Files:**
- Create: `AR2/Game/RoundEngine.swift`
- Test: `AR2Tests/RoundEngineTests.swift`

**Interfaces:**
- Consumes: `Command`, `CommandSource`, `GhostChallenge`, `RoundRules`
- Produces:

```swift
enum MissReason: Equatable { case timeout, fooledByTrap }
enum RoundOutcome: Equatable { case lost, won }
enum RoundEvent: Equatable {
    case countdownStarted
    case commandStarted(Command)
    case success(points: Int)
    case trapPassed(points: Int)
    case miss(MissReason)
    case relocate
    case finished(RoundOutcome)
}
struct RoundEngine {
    enum Phase: Equatable {
        case intro(until: TimeInterval), countdown(until: TimeInterval)
        case command(Command, deadline: TimeInterval), reacting(until: TimeInterval)
        case moving, paused, over(RoundOutcome)
    }
    init(challenge: GhostChallenge, commands: any CommandSource, skipIntro: Bool, noMiss: Bool = false, startTime: TimeInterval)
    private(set) var phase: Phase
    private(set) var score: Int, hearts: Int, streak: Int, completed: Int
    var multiplier: Int { get }
    var currentCommand: Command? { get }                    // nil di luar fase .command
    func timeRemaining(at now: TimeInterval) -> Double      // 0...1 selama .command, selain itu 0
    func countdownRemaining(at now: TimeInterval) -> Int?   // 3, 2, 1 selama .countdown
    mutating func update(at now: TimeInterval, ghostOnScreen: Bool) -> [RoundEvent]
    mutating func gestureCompleted(at now: TimeInterval) -> [RoundEvent]
    mutating func pause(at now: TimeInterval)
    mutating func resume(at now: TimeInterval, countdown: Bool) -> [RoundEvent]
    mutating func arrived(at now: TimeInterval, ghostOnScreen: Bool) -> [RoundEvent]
}
```

Aturan yang belum ditentukan oleh tanda tangan di atas:

**Alur dasar**
- `intro` (2,5 dtk) → `countdown` (3 dtk, mengirim `.countdownStarted`) → perintah pertama.
- Dengan `skipIntro`, fase awal adalah `intro(until: startTime)`, sehingga `update` pertama langsung mengirim `.countdownStarted`.
- Batas waktu inklusif: fase berakhir saat `now >= until`/`deadline`.

**Sukses** (`gestureCompleted` saat perintah bukan jebakan)
- Poin: `(100 + floor(100 × sisa)) × multiplier`. Multiplier dihitung **sebelum** `streak` bertambah.
- Lalu `streak += 1`, `completed += 1`.
- Masuk `reacting(now + 0.35)`.

**Jebakan**
- Lolos (waktu habis): poin `50 × multiplier`, `streak += 1`, `completed += 1`.
- Dilakukan: `.miss(.fooledByTrap)`.

**Meleset**
- `hearts −= 1` (kecuali `noMiss`), `streak = 0`, `completed += 1`.
- Masuk `reacting(now + 0.6)`.

**Akhir ronde** (diperiksa setelah setiap hasil, kalah lebih dulu dari menang)
- `hearts == 0` → `.over(.lost)` + `.finished(.lost)`.
- `completed == 25` → `score += 1000`, `.over(.won)` + `.finished(.won)`.

**Akhir `reacting`**
- Bila `completed % challenge.relocationInterval(afterCompleted: completed) == 0` → `.moving` + `.relocate`.
- Bila tidak → tarik perintah berikutnya + `.commandStarted`.
- `arrived` hanya berlaku di `.moving`, dan langsung menarik perintah.

**Jeda**
- `pause` menyimpan fase dan waktunya.
- `resume` saat perintah sedang berjalan:
  - dengan `countdown: true` → hitung mundur, lalu **perintah yang sama** dengan waktu penuh;
  - dengan `countdown: false` → langsung perintah yang sama dengan waktu penuh.
- `resume` untuk fase lain: semua tenggat digeser sebesar lama jeda.
- `.moving` tetap `.moving`.

**Pengabaian:** `gestureCompleted` di luar fase `.command` diabaikan (`[]`).

- [ ] **Step 1: Tulis tes yang gagal.** Pakai sumber perintah skrip di file tes:

```swift
import Testing
@testable import AR2

private struct Scripted: CommandSource {
    var commands: [Command]
    mutating func next(index: Int, ghostOnScreen: Bool) -> Command { commands[index % commands.count] }
}
private let smile = Command(gesture: .smile, isTrap: false, duration: 4)
private let trap = Command(gesture: .wink, isTrap: true, duration: 1.6)
private let calm = GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 100)

struct RoundEngineTests {
    /// Mesin yang sudah berada di perintah pertama pada t = 3.
    private func started(_ cmds: [Command] = [smile], challenge: GhostChallenge = calm, noMiss: Bool = false) -> RoundEngine {
        var e = RoundEngine(challenge: challenge, commands: Scripted(commands: cmds), skipIntro: true, noMiss: noMiss, startTime: 0)
        _ = e.update(at: 0, ghostOnScreen: true)
        _ = e.update(at: 3, ghostOnScreen: true)
        return e
    }
    /// Menyelesaikan reaksi lalu masuk ke perintah berikutnya.
    private func nextCommand(_ e: inout RoundEngine, at t: TimeInterval) { _ = e.update(at: t, ghostOnScreen: true) }

    @Test func introThenCountdownThenFirstCommand() {
        var e = RoundEngine(challenge: calm, commands: Scripted(commands: [smile]), skipIntro: false, startTime: 0)
        #expect(e.update(at: 1, ghostOnScreen: true).isEmpty)
        #expect(e.update(at: 2.5, ghostOnScreen: true) == [.countdownStarted])
        #expect(e.countdownRemaining(at: 2.6) == 3)
        #expect(e.update(at: 5.5, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func instantSuccessScoresTwoHundred() {
        var e = started()
        #expect(e.gestureCompleted(at: 3) == [.success(points: 200)])
        #expect(e.score == 200 && e.streak == 1 && e.completed == 1)
        #expect(e.phase == .reacting(until: 3.35))
    }

    @Test func multiplierAppliesFromTheFifthSuccess() {
        var e = started()
        var t: TimeInterval = 3
        for _ in 0..<4 { _ = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        #expect(e.gestureCompleted(at: t) == [.success(points: 400)])
    }

    @Test func timeoutCostsAHeartAndTheStreak() {
        var e = started()
        _ = e.gestureCompleted(at: 3); nextCommand(&e, at: 3.35)
        #expect(e.update(at: 3.35 + 4.01, ghostOnScreen: true) == [.miss(.timeout)])
        #expect(e.hearts == 2 && e.streak == 0 && e.completed == 2)
    }

    @Test func ignoredTrapPassesAndDoneTrapFools() {
        var e = started([trap])
        #expect(e.update(at: 4.61, ghostOnScreen: true) == [.trapPassed(points: 50)])
        var f = started([trap])
        #expect(f.gestureCompleted(at: 3.5) == [.miss(.fooledByTrap)])
        #expect(f.hearts == 2)
    }

    @Test func threeMissesLose() {
        var e = started()
        var t: TimeInterval = 3
        var events: [RoundEvent] = []
        for _ in 0..<3 { t += 4.01; events += e.update(at: t, ghostOnScreen: true); t += 0.6; events += e.update(at: t, ghostOnScreen: true) }
        #expect(events.contains(.finished(.lost)))
        #expect(e.phase == .over(.lost))
        #expect(e.update(at: t + 10, ghostOnScreen: true).isEmpty)
    }

    @Test func twentyFifthCommandWinsWithBonus() {
        var e = started()
        var t: TimeInterval = 3
        var last: [RoundEvent] = []
        for _ in 0..<25 { last = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        #expect(last.contains(.finished(.won)))
        #expect(e.score > 1000 && e.phase == .over(.won))
    }

    @Test func lastCommandMissOnLastHeartLoses() {
        var e = started()
        var t: TimeInterval = 3
        for _ in 0..<22 { _ = e.gestureCompleted(at: t); t += 0.35; nextCommand(&e, at: t) }
        for _ in 0..<2 { t += 4.01; _ = e.update(at: t, ghostOnScreen: true); t += 0.6; nextCommand(&e, at: t) }
        #expect(e.completed == 24 && e.hearts == 1)
        let events = e.update(at: t + 4.01, ghostOnScreen: true)
        #expect(events.contains(.finished(.lost)))
        #expect(!events.contains(.finished(.won)))
    }

    @Test func relocatesOnScheduleAndWaitsForArrival() {
        var e = started(challenge: GhostChallenge(startTime: 4, maxTrapRate: 0, relocateEvery: 2))
        _ = e.gestureCompleted(at: 3); nextCommand(&e, at: 3.35)
        _ = e.gestureCompleted(at: 3.5)
        #expect(e.update(at: 3.85, ghostOnScreen: true) == [.relocate])
        #expect(e.phase == .moving)
        #expect(e.update(at: 9, ghostOnScreen: true).isEmpty)
        #expect(e.arrived(at: 9, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func pauseDuringCommandRestartsItWithFullTime() {
        var e = started()
        e.pause(at: 5)
        #expect(e.update(at: 20, ghostOnScreen: true).isEmpty)
        #expect(e.resume(at: 20, countdown: false) == [.commandStarted(smile)])
        #expect(e.timeRemaining(at: 20) == 1)
        #expect(e.hearts == 3)
    }

    @Test func resumeWithCountdownRepeatsTheSameCommand() {
        var e = started([smile, trap])
        e.pause(at: 4)
        #expect(e.resume(at: 10, countdown: true) == [.countdownStarted])
        #expect(e.update(at: 13, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func pauseDuringReactingShiftsTime() {
        var e = started()
        _ = e.gestureCompleted(at: 3)
        e.pause(at: 3.1)
        _ = e.resume(at: 10, countdown: false)
        #expect(e.update(at: 10.2, ghostOnScreen: true).isEmpty)
        #expect(e.update(at: 10.26, ghostOnScreen: true) == [.commandStarted(smile)])
    }

    @Test func gestureOutsideACommandIsIgnored() {
        var e = started()
        _ = e.gestureCompleted(at: 3)
        #expect(e.gestureCompleted(at: 3.1).isEmpty)
    }

    @Test func noMissKeepsHearts() {
        var e = started(noMiss: true)
        _ = e.update(at: 7.01, ghostOnScreen: true)
        #expect(e.hearts == 3)
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/RoundEngineTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan `RoundEngine` sesuai aturan di atas.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add timestamp-based round engine`.

---

### Task 5: Gerbang pelacakan (jeda karena wajah/bidang hilang)

**Files:**
- Create: `AR2/Game/TrackingGate.swift`
- Test: `AR2Tests/TrackingGateTests.swift`

**Interfaces:**
- Produces:
  - `struct TrackingGate { enum Action: Equatable { case none, pause, resume }; static let lostAfter = 0.25; static let regainAfter = 0.5; static let hideFaceGrace = 1.0; private(set) var isPaused: Bool }`
  - `mutating func update(tracked: Bool, expected: GhostGesture?, at now: TimeInterval) -> Action`
  - Mengembalikan `.pause` sekali saat target hilang > 0,25 dtk, dan `.resume` sekali saat target terlacak lagi ≥ 0,5 dtk.
  - Selama `expected == .hideFace` dan 1 dtk setelah `expected` terakhir kali `.hideFace`, kehilangan target diabaikan.

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct TrackingGateTests {
    private func run(_ gate: inout TrackingGate, _ frames: [(Bool, GhostGesture?, TimeInterval)]) -> [TrackingGate.Action] {
        frames.map { gate.update(tracked: $0.0, expected: $0.1, at: $0.2) }.filter { $0 != .none }
    }

    @Test func briefLossDoesNotPause() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .smile, 0), (false, .smile, 0.1), (false, .smile, 0.3), (true, .smile, 0.34)]).isEmpty)
    }

    @Test func pausesThenResumesAfterHalfASecond() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .smile, 0), (false, .smile, 0.1), (false, .smile, 0.36)]) == [.pause])
        #expect(run(&g, [(true, .smile, 1.0), (true, .smile, 1.4)]).isEmpty)
        #expect(run(&g, [(true, .smile, 1.51)]) == [.resume])
    }

    @Test func hideFaceNeverPauses() {
        var g = TrackingGate()
        #expect(run(&g, [(true, .hideFace, 0), (false, .hideFace, 0.1), (false, .hideFace, 3)]).isEmpty)
    }

    @Test func graceAfterHideFace() {
        var g = TrackingGate()
        _ = run(&g, [(false, .hideFace, 0), (false, .hideFace, 1)])
        #expect(run(&g, [(false, .smile, 1.5), (false, .smile, 1.9)]).isEmpty)
        #expect(run(&g, [(false, .smile, 2.3)]) == [.pause])
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/TrackingGateTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan. Dalam masa grace, penghitung "hilang sejak" direset, sehingga jeda baru terjadi 0,25 dtk setelah grace habis.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add tracking gate for round pauses`.

---

### Task 6: Naskah tutorial

**Files:**
- Create: `AR2/Game/TutorialScript.swift`
- Modify: `AR2/Localizable.xcstrings` (6 kalimat + terjemahan id)
- Test: `AR2Tests/TutorialScriptTests.swift`

**Interfaces:**
- Produces:
  - `struct TutorialScript { enum Event: Equatable { case advanced, fooled, finished }; static let trapWindow: TimeInterval = 3 }`
  - `init(faceCamera: Bool, startTime: TimeInterval)`
  - `var stepIndex: Int` (0–2 latihan, 3 jebakan, 4 selesai), `var expectedGesture: GhostGesture?`, `var isTrap: Bool`, `var isFinished: Bool`, `var line: LocalizedStringResource`
  - `mutating func gestureCompleted(at now: TimeInterval) -> Event?`
  - `mutating func update(at now: TimeInterval) -> Event?`

Langkahnya: latihan `smile`, `nod`, `openPalm`, lalu jebakan `smile`. Semua gestur di-`resolved(faceCamera:)`.
- Latihan tanpa batas waktu.
- Jebakan yang dilakukan → `.fooled`, tetap di langkah jebakan, jendela diulang, kalimat berganti ke kalimat tertipu.
- Jebakan yang dibiarkan 3 dtk → `.finished`.

Kalimat (Inggris → id):

| # | Inggris | Indonesia |
|---|---|---|
| 0 | "Do what the ghost says, before time runs out!" | "Lakukan yang hantu bilang, sebelum waktu habis!" |
| 1 | "Nice! Real orders start with “Ghost says”." | "Bagus! Perintah asli diawali “Hantu bilang”." |
| 2 | "One more. You're a natural!" | "Satu lagi. Kamu berbakat!" |
| 3 | "No “Ghost says”? Then DON'T do it!" | "Tanpa “Hantu bilang”? JANGAN lakukan!" |
| tertipu | "Gotcha! Only obey when the ghost says so." | "Kena! Turuti hanya kalau hantu bilang." |
| 4 | "You're ready. Let's play for real!" | "Kamu siap. Ayo main beneran!" |

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Foundation
import Testing
@testable import AR2

struct TutorialScriptTests {
    @Test func practiceThenTrapThenDone() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        #expect(t.expectedGesture == .smile && !t.isTrap)
        #expect(t.update(at: 100) == nil) // latihan tanpa batas waktu
        #expect(t.gestureCompleted(at: 100) == .advanced)
        #expect(t.gestureCompleted(at: 101) == .advanced)
        #expect(t.gestureCompleted(at: 102) == .advanced)
        #expect(t.isTrap && t.expectedGesture == .smile)
        #expect(t.update(at: 105.1) == .finished)
        #expect(t.isFinished)
    }

    @Test func fooledTrapRestartsWithoutPenalty() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        for s in 0..<3 { _ = t.gestureCompleted(at: Double(s)) }
        #expect(t.gestureCompleted(at: 3) == .fooled)
        #expect(t.isTrap)
        #expect(t.update(at: 5.9) == nil)
        #expect(t.update(at: 6.01) == .finished)
    }

    @Test func worldModeUsesHandGestures() {
        let t = TutorialScript(faceCamera: false, startTime: 0)
        #expect(t.expectedGesture == .thumbsUp)
    }

    @Test func linesFitTheBubble() {
        var t = TutorialScript(faceCamera: true, startTime: 0)
        var lines = [String(localized: t.line)]
        for s in 0..<3 { _ = t.gestureCompleted(at: Double(s)); lines.append(String(localized: t.line)) }
        _ = t.gestureCompleted(at: 3); lines.append(String(localized: t.line))
        _ = t.update(at: 7); lines.append(String(localized: t.line))
        #expect(Set(lines).count == 6)
        #expect(lines.allSatisfy { $0.count <= 72 })
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/TutorialScriptTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan dan tambahkan string ke `Localizable.xcstrings`.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add round tutorial script`.

---

### Task 7: Level pemain dan katalog kosmetik

**Files:**
- Create: `AR2/Game/PlayerProgress.swift`, `AR2/Game/Cosmetics.swift`
- Modify: `AR2/Localizable.xcstrings` (31 nama kosmetik + id)
- Test: `AR2Tests/PlayerProgressTests.swift`

**Interfaces:**
- Produces:
  - `enum PlayerProgress { static let maxLevel = 30; static let legacyXPPerStory = 150 }`
  - `static func xpToNext(level: Int) -> Int` = `300 + 150 × (level − 1)`
  - `static func totalXP(forLevel level: Int) -> Int`
  - `static func level(forXP xp: Int) -> Int`
  - `struct Progress: Equatable { let level: Int; let current: Int; let needed: Int; var isMax: Bool { level == maxLevel } }`
  - `static func progress(forXP xp: Int) -> Progress`
  - `static func roundXP(score: Int, newStars: Int, newBest: Bool) -> Int` = `50 + score / 10 + 100 × newStars + (newBest ? 50 : 0)`
  - `enum CosmeticKind: CaseIterable { case title, frame, aura }`
  - `struct Cosmetic: Identifiable, Equatable { let id: String; let kind: CosmeticKind; let name: LocalizedStringResource; let level: Int; let symbol: String?; let color: SIMD3<Float> }`
  - `enum CosmeticCatalog { static let all: [Cosmetic]; static let defaultTitle: Cosmetic; static func reward(forLevel: Int) -> Cosmetic?; static func rewards(from: Int, to: Int) -> [Cosmetic] }`
    - `rewards(from:to:)` mengembalikan hadiah untuk level `from+1 … to`.

Isi katalog (id kebab-case, nama Inggris di kode):
- **Gelar bawaan Lv 1:** `title-scaredy` "Scaredy Newbie" ("Penakut Pemula").
- **Pola Lv 2–30:** `(L − 2) % 3`: 0 = gelar, 1 = bingkai, 2 = aura.
- **Gelar** (Lv 2, 5, …, 29): Ghost Spotter, Night Owl, Boo Buster, Spook Wrangler, Ghost Whisperer, Haunt Hunter, Phantom Pal, Grave Guardian, Ghost Master, King of the Graveyard.
- **Bingkai** (Lv 3, 6, …, 30; `symbol` emoji):
  - Pumpkin 🎃, Graveyard 🪦, Pixel 👾, Moon 🌙, Cobweb 🕸️,
  - Candy 🍬, Bats 🦇, Potion 🧪, Skull 💀, Stars ✨.
- **Aura** (Lv 4, 7, …, 28; `color`):
  - Slime Green [0.4, 1, 0.3], Midnight Purple [0.6, 0.3, 1], Gold [1, 0.8, 0.2],
  - Ice Blue [0.4, 0.8, 1], Candy Pink [1, 0.45, 0.75], Ember Orange [1, 0.5, 0.1],
  - Ghost White [0.95, 0.95, 1], Toxic Lime [0.75, 1, 0], Blood Moon [1, 0.15, 0.2].
- Warna gelar dan bingkai: aksen labu `[1, 0.55, 0.1]`.

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct PlayerProgressTests {
    @Test func levelCurve() {
        #expect(PlayerProgress.level(forXP: 0) == 1)
        #expect(PlayerProgress.level(forXP: 299) == 1)
        #expect(PlayerProgress.level(forXP: 300) == 2)
        #expect(PlayerProgress.level(forXP: 749) == 2)
        #expect(PlayerProgress.level(forXP: 750) == 3)
        #expect(PlayerProgress.totalXP(forLevel: 30) == 69_600)
        #expect(PlayerProgress.level(forXP: 10_000_000) == 30)
    }

    @Test func progressWithinALevel() {
        #expect(PlayerProgress.progress(forXP: 400) == .init(level: 2, current: 100, needed: 450))
        #expect(PlayerProgress.progress(forXP: 999_999).isMax)
    }

    @Test func roundXPFollowsTheSpecExamples() {
        #expect(PlayerProgress.roundXP(score: 800, newStars: 0, newBest: false) == 130)
        #expect(PlayerProgress.roundXP(score: 5000, newStars: 2, newBest: true) == 800)
    }

    @Test func exactlyOneRewardPerLevel() {
        for level in 2...30 { #expect(CosmeticCatalog.reward(forLevel: level) != nil, "Lv \(level)") }
        #expect(CosmeticCatalog.reward(forLevel: 31) == nil)
        let ids = CosmeticCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        let rewards = CosmeticCatalog.all.filter { $0.level >= 2 }
        #expect(rewards.filter { $0.kind == .title }.count == 10)
        #expect(rewards.filter { $0.kind == .frame }.count == 10)
        #expect(rewards.filter { $0.kind == .aura }.count == 9)
    }

    @Test func rewardsAcrossSeveralLevelUps() {
        let gained = CosmeticCatalog.rewards(from: 1, to: 4)
        #expect(gained.map(\.level) == [2, 3, 4])
        #expect(gained.map(\.kind) == [.title, .frame, .aura])
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/PlayerProgressTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan dan tambahkan nama ke `Localizable.xcstrings` dengan terjemahan id (nama bingkai/aura diterjemahkan: "Bingkai Labu", "Aura Hijau Lendir", dan seterusnya).
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add player levels and cosmetic catalog`.

---

### Task 8: Rekor, buka-kunci, akhir ronde, migrasi

**Files:**
- Create: `AR2/Game/ProgressRules.swift`
- Modify: `AR2/Support/AppSettings.swift`:
  - kunci baru: `ghostRecords`, `playerXP`, `equippedTitle`, `equippedFrame`, `equippedAura`, `hasSeenRoundTutorial`, `jumpscareEnabled`, `progressMigrated`;
  - `registerDefaults` menambah `jumpscareEnabled: true` dan `equippedTitle: "title-scaredy"`.
- Test: `AR2Tests/ProgressRulesTests.swift`

**Interfaces:**
- Consumes: `RoundRules.stars(for:)`, `PlayerProgress`, `CosmeticCatalog`, `RoundOutcome`
- Produces:
  - `struct GhostRecord: Codable, Equatable { var best = 0; var stars = 0 }`
  - `struct SavedProgress: Equatable { var records: [String: GhostRecord]; var xp: Int }`
  - `SavedProgress.decodeRecords(_ json: String) -> [String: GhostRecord]` (static; string kosong/rusak → `[:]`), `SavedProgress.encodedRecords() -> String` (instance)
  - `struct RoundSummary: Equatable { let ghostID: String; let score: Int; let outcome: RoundOutcome; let stars: Int; let newStars: Int; let isNewBest: Bool; let xpGained: Int; let levelBefore: Int; let levelAfter: Int; let rewards: [Cosmetic]; let newlyUnlocked: [String] }`
  - `enum ProgressRules`:
    - `static func isUnlocked(index: Int, ids: [String], progress: SavedProgress, legacyCompleted: Set<String>) -> Bool`
      - indeks 0 selalu terbuka;
      - selain itu terbuka bila `records[ids[index-1]].stars ≥ 1`, **atau** `level ≥ 2 × index + 1`, **atau** `legacyCompleted` memuat `ids[index]` atau `ids[index-1]`.
    - `static func finishRound(ghostID: String, score: Int, outcome: RoundOutcome, ids: [String], progress: inout SavedProgress, legacyCompleted: Set<String>) -> RoundSummary`
    - `static func migrateLegacy(_ progress: inout SavedProgress, legacyCompleted: Set<String>, alreadyMigrated: Bool) -> Bool`
      - menambah `150 × jumlah cerita tamat` hanya bila `!alreadyMigrated`;
      - mengembalikan `true` bila diterapkan; pemanggil lalu menyimpan `progressMigrated = true`.

- [ ] **Step 1: Tulis tes yang gagal**

```swift
import Testing
@testable import AR2

struct ProgressRulesTests {
    private let ids = GhostCatalog.all.map(\.id)

    @Test func firstGhostOnlyAtTheStart() {
        let p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 0, ids: ids, progress: p, legacyCompleted: []))
        #expect(!ProgressRules.isUnlocked(index: 1, ids: ids, progress: p, legacyCompleted: []))
    }

    @Test func aStarOrALevelUnlocksTheNext() {
        let star = SavedProgress(records: [ids[0]: GhostRecord(best: 1600, stars: 1)], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 1, ids: ids, progress: star, legacyCompleted: []))
        let lv3 = SavedProgress(records: [:], xp: 750)
        #expect(ProgressRules.isUnlocked(index: 1, ids: ids, progress: lv3, legacyCompleted: []))
        #expect(!ProgressRules.isUnlocked(index: 2, ids: ids, progress: lv3, legacyCompleted: []))
    }

    @Test func legacyStoriesStayUnlocked() {
        let p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.isUnlocked(index: 4, ids: ids, progress: p, legacyCompleted: [ids[3]]))
    }

    @Test func finishRoundUpdatesRecordsXPAndUnlocks() {
        var p = SavedProgress(records: [:], xp: 0)
        let s = ProgressRules.finishRound(ghostID: ids[0], score: 4200, outcome: .lost, ids: ids, progress: &p, legacyCompleted: [])
        #expect(s.stars == 2 && s.newStars == 2 && s.isNewBest)
        #expect(s.xpGained == 50 + 420 + 200 + 50)
        #expect(s.levelBefore == 1 && s.levelAfter == 2)
        #expect(s.rewards.map(\.level) == [2])
        #expect(s.newlyUnlocked == [ids[1]])
        #expect(p.records[ids[0]] == GhostRecord(best: 4200, stars: 2))
    }

    @Test func worseScoreKeepsTheRecord() {
        var p = SavedProgress(records: [ids[0]: GhostRecord(best: 5000, stars: 2)], xp: 0)
        let s = ProgressRules.finishRound(ghostID: ids[0], score: 900, outcome: .lost, ids: ids, progress: &p, legacyCompleted: [])
        #expect(!s.isNewBest && s.newStars == 0)
        #expect(p.records[ids[0]] == GhostRecord(best: 5000, stars: 2))
        #expect(s.xpGained == 140)
    }

    @Test func migrationRunsOnce() {
        var p = SavedProgress(records: [:], xp: 0)
        #expect(ProgressRules.migrateLegacy(&p, legacyCompleted: [ids[0], ids[1]], alreadyMigrated: false))
        #expect(p.xp == 300)
        #expect(!ProgressRules.migrateLegacy(&p, legacyCompleted: [ids[0], ids[1]], alreadyMigrated: true))
        #expect(p.xp == 300)
    }

    @Test func recordsSurviveEncoding() {
        let p = SavedProgress(records: [ids[2]: GhostRecord(best: 10, stars: 0)], xp: 5)
        #expect(SavedProgress.decodeRecords(p.encodedRecords()) == p.records)
        #expect(SavedProgress.decodeRecords("not json").isEmpty)
    }
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/ProgressRulesTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan. `newlyUnlocked` = id hantu yang terkunci sebelum `finishRound` dan terbuka sesudahnya, sesuai urutan katalog.
- [ ] **Step 4:** `$TEST`. Expected: lulus.
- [ ] **Step 5:** Commit: `feat: add progress rules, unlocks and migration`.

---

### Task 9: Detektor: aturan awal-baru, durasi diam, tepuk

**Files:**
- Modify: `AR2/AR/FaceGestureDetector.swift`, `AR2/AR/HandGestureDetector.swift`
- Test: `AR2Tests/FaceGestureDetectorTests.swift`, `AR2Tests/HandGestureDetectorTests.swift` (tambah tes; pakai helper yang sudah ada di file itu)

**Interfaces:**
- Produces:
  - `FaceGestureDetector.stillDuration: TimeInterval` sebagai properti instance (bawaan 3). Model menyetelnya ke `RoundRules.holdStillDuration`.
  - Kedua detektor punya `private var armed = false` yang direset saat `expected` berubah. Untuk gestur berbasis tahan (ekspresi, bentuk tangan, `touchGhost`, `hideFace`), progres tetap 0 sampai satu frame *tidak cocok* terlihat.
  - Tepuk:
    - bila `expected == .clap`, `clapStart` hanya boleh mulai setelah kedua tangan terlihat berjauhan (> `clapDistance`) minimal satu frame sejak perintah muncul;
    - `didClap` dengan `expected == .clap` berarti selesai.
  - `HandGestureDetector.process` tetap dengan tanda tangan yang sama.

- [ ] **Step 1: Tulis tes yang gagal**
  - `smileAlreadyHeldNeedsRelease`: sinyal `smile: 0.9` dari t = 0 sampai 1,0 dengan `expected: .smile` tidak pernah `didComplete`. Satu frame `smile: 0` di t = 1,05, lalu `smile: 0.9` dari 1,1 sampai 1,65 → `didComplete == true`.
  - `holdStillUsesConfiguredDuration`: `stillDuration = 1.5`, sinyal diam tanpa tangan dari t = 0 → selesai di t ≈ 1,5 dan belum selesai di t = 1,4.
  - `fistAlreadyHeldNeedsRelease`: tangan `.fist` sejak frame pertama dengan `expected: .fist` tidak selesai dalam 1 dtk. Setelah satu frame `.open`, `.fist` selama 0,55 dtk → selesai.
  - `clapNeedsHandsApartFirst`: dua telapak berdekatan sejak frame pertama dengan `expected: .clap, canClap: true` → `didClap == false` selama 1,5 dtk. Lalu satu frame berjauhan, kemudian berdekatan 0,85 dtk → `didClap == true`.
- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/FaceGestureDetectorTests -only-testing:AR2Tests/HandGestureDetectorTests`. Expected: 4 tes baru gagal.
- [ ] **Step 3:** Implementasikan.
- [ ] **Step 4:** `$TEST`. Expected: semua lulus, termasuk tes detektor lama. Tes lama mungkin dimulai dengan gestur sudah cocok sejak frame pertama; kalau gagal karena aturan baru, tambahkan satu frame netral di awal tes itu. Jangan melonggarkan aturannya.
- [ ] **Step 5:** Commit: `feat: require fresh gesture onset per command`.

---

### Task 10: Tempo arkade dan jumpscare di `GhostMotion`

**Files:**
- Modify: `AR2/AR/GhostMotion.swift`
- Test: `AR2Tests/GhostMotionTests.swift` (tambah tes)

**Interfaces:**
- Produces:
  - `struct Tempo { var wait, rise, knock, knockPause, returning, shrink, grow, celebrate, nudge: TimeInterval }`, dengan:
    - `static let story` = konstanta statis yang sudah ada (konstanta statis tetap ada, supaya tes lama tetap valid);
    - `static let arcade` = wait 0,5 · rise 1,2 · knock 0,3 · knockPause 0,2 · returning 0,4 · shrink 0,25 · grow 0,25 · celebrate 0,35 · nudge 0,6.
  - `init(layout: Layout, style: MotionStyle, startTime: TimeInterval, tempo: Tempo = .story)`
  - `Layout.lungeOffset: SIMD3<Float>`: face `[0, -0.05, 0.25]`, world `[0, 0.1, 0.6]`.
  - `Phase.lunging` dan `static let lungeDuration = 0.25`, `static let lungeHold = 0.6`, `static let lungeScale: Float = 2.5`.
  - `mutating func lunge(at now: TimeInterval) -> Bool`: berhasil dari fase apa pun kecuali `.waiting` dan `.hidden`.
  - Pose: melesat (ease-out) ke `lungeOffset` dengan skala 2,5, lalu bergetar selama `lungeHold`, lalu `.hidden`.

- [ ] **Step 1: Tulis tes yang gagal**

```swift
@Test func arcadeTempoIsFaster() {
    var m = GhostMotion(layout: .face, style: .still, startTime: 0, tempo: .arcade)
    _ = m.update(at: 0.5 + 1.2 + 0.01)
    #expect(m.phase == .idle)
    #expect(m.celebrate(at: 2))
    _ = m.update(at: 2.36)
    #expect(m.phase == .idle)
}

@Test func lungeGrowsTowardTheCameraThenHides() {
    var m = GhostMotion(layout: .face, style: .still, startTime: 0, tempo: .arcade)
    _ = m.update(at: 2)
    #expect(m.lunge(at: 2))
    let peak = m.update(at: 2.25)
    #expect(abs(peak.scale - GhostMotion.lungeScale) < 0.05)
    #expect(peak.position.z > 0.2)
    _ = m.update(at: 2.86)
    #expect(m.phase == .hidden)
    #expect(!m.lunge(at: 3))
}
```

- [ ] **Step 2:** `$TEST -only-testing:AR2Tests/GhostMotionTests`. Expected: gagal kompilasi.
- [ ] **Step 3:** Implementasikan. Semua `progress(elapsed, Self.xDuration)` dan `nextStep()` membaca `tempo`.
- [ ] **Step 4:** `$TEST`. Expected: semua lulus.
- [ ] **Step 5:** Commit: `feat: add arcade tempo and lunge to ghost motion`.

---

### Task 11: `GhostARModel` menjalankan ronde

**Files:**
- Create: `AR2/AR/GhostARModel+Round.swift` (logika ronde dalam extension)
- Modify:
  - `AR2/AR/GhostARModel.swift`: properti tersimpan dan titik sambung di `update()` dan `handleVision`;
  - `AR2/Audio/SoundManager.swift`: tambah `func play(sound name: String, volume: Float = 1, pitch: Float)` lewat mesin varispeed `voiceNode`/`voicePitch` yang sudah ada.

**Interfaces:**
- Consumes: Task 1–10.
- Produces (dibaca UI di Task 13–15):

```swift
struct RoundHUDState: Equatable {
    var score = 0, hearts = RoundRules.hearts, multiplier = 1, completed = 0
    var command: Command?            // perintah yang tampil di chip
    var timeFraction = 0.0           // 0...1, diperbarui ≤ 30×/dtk
    var countdown: Int?              // 3, 2, 1
    var isPaused = false
    var pauseReason: PauseReason?    // .menu, .trackingLost, .needsHand
    var missCount = 0                // pemicu haptic/animasi ♥ pecah
    var successCount = 0             // pemicu haptic + kata cheer
    var lastPoints = 0
    var jumpscareCount = 0           // pemicu haptic berat (Task 12)
    var tutorialLine: LocalizedStringResource?
    var introLine: LocalizedStringResource?
}
enum PauseReason: Equatable { case menu, trackingLost, needsHand }
// Di GhostARModel:
private(set) var hud: RoundHUDState
func restartRound()      // tombol "Lagi!": mesin baru, skipIntro: true
func pauseRound()        // tombol ⏸ / sheet terbuka / latar belakang
func resumeRound()       // dari menu jeda: resume(countdown: true)
```

Langkah:

- [ ] **Step 1: Ganti cerita dengan mesin ronde.** Di `GhostARModel`:
  - Hapus `story: StoryProgress` beserta `advanceStory`, `syncStory`, `completeStoryStep`, `nudgeIfIgnored`, `transform()`, dan `nextGhost`.
  - Tambah properti tersimpan `round: RoundEngine?`, `tutorial: TutorialScript?`, `trackingGate`, `spotPicker`, dan `hud`.
  - Benih (seed) acak per ronde. Di DEBUG, `UserDefaults.standard.integer(forKey: "debug.roundSeed")` dipakai bila > 0, dan `noMiss = UserDefaults.standard.bool(forKey: "debug.noMiss")`.
  - `GhostMotion` dibuat dengan `tempo: .arcade`.
  - `faceDetector.stillDuration = RoundRules.holdStillDuration`.
- [ ] **Step 2: Hubungkan gestur.** Buat `var expectedGesture: GhostGesture? { tutorial?.expectedGesture ?? round?.currentCommand?.gesture }`. Pakai di semua tempat yang tadinya membaca `story.expectedGesture`.
  - `canClap` = `expectedGesture == .clap`; `didClap` → selesai.
  - `canPunch` = `expectedGesture == .punch && motion.canPunch`; pukulan memanggil `motion.punch` lalu dianggap selesai.
  - Setiap gestur selesai memanggil `handleGestureCompleted()`, yang meneruskan ke `tutorial` bila ada, atau ke `round`.
- [ ] **Step 3: Terapkan event** di `func apply(_ events: [RoundEvent], now: TimeInterval)`:

  | Event | Efek |
  |---|---|
  | `.commandStarted` | `resetGestures()`, `hud.command` |
  | `.success` | `motion.celebrate`, `play(sound: activeGhost.voice.cheer)`, `spawnBurst(finale: false)`, `hud.successCount += 1`, `hud.lastPoints` |
  | `.trapPassed` | sama seperti `.success` tetapi tanpa ledakan partikel |
  | `.miss` | `motion.nudge`, `play(sound: "sfx_nudge", pitch: 0.7)`, `hud.missCount += 1` |
  | `.relocate` | `motion.beginRelocation` + asap + `sfx_vanish`; `spot = spotPicker.next(after: spot)` saat `.hidden`; `motion.reveal`; panggil `round.arrived` saat fase kembali `.idle`, atau tunda bila `spot == .palm` dan telapak belum terlihat, maksimal 2 dtk sejak tiba (`hud.pauseReason = .needsHand` selama menunggu) |
  | `.countdownStarted` | `sfx_tick` di tiap angka |
  | `.finished` | diteruskan ke `endRound(_:)` (Task 12); untuk sementara cukup memanggil `motion.celebrate` |

- [ ] **Step 4: Frame loop.**
  - `update()` memanggil `round.update(at: now, ghostOnScreen:)` setiap frame dan `apply` hasilnya.
  - `ghostOnScreen` = titik layar hantu berada di dalam `arView.bounds`.
  - `hud` diperbarui maksimal 30×/dtk (pakai jadwal `layoutInterval` yang sudah ada), dan hanya ditulis bila nilainya berbeda.
  - Ronde dimulai saat `motion` pertama kali mencapai `.idle`, dengan `introLine = activeGhost.story.steps[0].line`.
  - DEBUG: catat waktu `.commandStarted`. Saat sukses, tambahkan baris `react 1.23s / 3.80s` (waktu reaksi / durasi perintah) ke `debugText` yang sudah ditampilkan overlay DEBUG.
- [ ] **Step 5: Verifikasi.** `$BUILD` → `** BUILD SUCCEEDED **`; `$TEST` → lulus.
- [ ] **Step 6:** Commit: `feat: drive the AR ghost with the round engine`.

---

### Task 12: Jeda, tutorial, jumpscare, simpan progres

**Files:**
- Modify: `AR2/AR/GhostARModel+Round.swift`, `AR2/AR/GhostARModel.swift`, `AR2/Views/PhotoPreviewView.swift` (`PhotoComposer`)

**Interfaces:**
- Consumes: `TrackingGate`, `TutorialScript`, `ProgressRules`, `CosmeticCatalog`, `GhostMotion.lunge`
- Produces:
  - `private(set) var roundSummary: RoundSummary?` dan `private(set) var resultPhoto: UIImage?`, dibaca layar hasil.
  - `PhotoComposer.compose(_ snapshot: UIImage, accent: SpookyAccent, frame: Cosmetic? = nil, caption: String? = nil) -> UIImage`

- [ ] **Step 1: Jeda.**
  - `trackingGate.update(tracked: isTargetFound, expected: expectedGesture, at:)`:
    - `.pause` → `round.pause` + `hud.pauseReason = .trackingLost`;
    - `.resume` → `round.resume(countdown: false)`.
  - `GhostARView` memanggil `pauseRound()` saat `scenePhase != .active`, saat sheet Pengaturan atau foto terbuka, dan dari tombol ⏸.
  - `ARSessionObserver.sessionWasInterrupted` juga menjeda.
  - `resumeRound()` hanya dari menu jeda.
- [ ] **Step 2: Tutorial.**
  - Bila `!UserDefaults.standard.bool(forKey: AppSettings.hasSeenRoundTutorial)` dan hantu aktif adalah indeks 0, jalankan `TutorialScript` sebelum `RoundEngine`.
  - `hud.tutorialLine = tutorial.line`. `.fooled` → `sfx_nudge` + hantu `nudge`, tanpa ♥ hilang.
  - `.finished` → simpan flag, lalu buat `RoundEngine(skipIntro: true)`.
  - Ekspos `func replayTutorial()` untuk Pengaturan: cukup mereset flag; tutorial berjalan di ronde berikutnya.
- [ ] **Step 3: `endRound(_ outcome: RoundOutcome)`.**
  - **Kalah, jumpscare nyala** (`UserDefaults.standard.bool(forKey: AppSettings.jumpscareEnabled)`):
    - `motion.lunge(at:)`, `play(sound: "sfx_appear", volume: 1, pitch: 0.6)`, haptic `.heavy` (tambah `hud.jumpscareCount` sebagai pemicu);
    - ambil `snapshot()` 0,35 dtk setelah lunge dimulai, dicek di frame loop dengan timestamp.
  - **Kalah, jumpscare mati:** `play(sound: "sfx_vanish")` + asap + `beginRelocation`. Snapshot diambil sebelum menyusut.
  - **Menang:** `motion.celebrate`, `spawnBurst(finale: true)`, jingle hantu, snapshot 0,5 dtk kemudian.
  - Lalu `ProgressRules.finishRound(...)`: baca/tulis `AppSettings.ghostRecords` dan `playerXP`; `legacyCompleted` dari `AppSettings.completedStories`.
  - Kosmetik hadiah otomatis dipakai: tulis id ke `equippedTitle`/`equippedFrame`/`equippedAura` sesuai jenisnya.
  - Set `roundSummary` dan `resultPhoto` (`PhotoComposer` dengan bingkai yang dipakai dan teks `"<nama hantu> · <skor>"`).
- [ ] **Step 4: Aura.** `spawnBurst` dan `spawnSmoke` memakai `color` dari aura yang dipakai bila ada; bila tidak, `activeGhost.glow`.
- [ ] **Step 5: Bingkai di `PhotoComposer`.** Garis tepi 3% lebar gambar dengan warna aksen, dan `symbol` bingkai digambar di empat sudut dengan ukuran 9% lebar gambar. `caption` digambar di atas watermark.
- [ ] **Step 6: Verifikasi.** `$BUILD` dan `$TEST` lulus.
- [ ] **Step 7:** Commit: `feat: add pausing, tutorial, jumpscare and progress saving`.

---

### Task 13: HUD ronde

**Files:**
- Create: `AR2/Views/RoundHUDView.swift` (berisi `RoundHUDView`, `CommandChip`, `CountdownView`, `PauseMenuView`)
- Modify: `AR2/Views/GhostARView.swift`, `AR2/Views/StoryOverlayView.swift`, `AR2/Localizable.xcstrings`

**Interfaces:**
- Consumes: `model.hud`, `pauseRound()`, `resumeRound()`, `restartRound()`

Tata letak sesuai sketsa §4.1 spesifikasi:

- [ ] **Step 1: `RoundHUDView`.**
  - Baris atas: 3 ikon ♥ (`heart.fill`/`heart`; ♥ yang pecah beranimasi saat `missCount` berubah), skor dengan `contentTransition(.numericText())`, `x{multiplier} 🔥` bila > 1, dan tombol ⏸ (`SpookyIconButtonStyle`).
  - `CommandChip` di bawah:
    - perintah biasa: mahkota 👑 + "Ghost says:", ikon `gesture.symbol`, `gesture.instruction`, cincin waktu (`Circle().trim(to: timeFraction)`), warna `spookyAccent`;
    - jebakan: tanpa mahkota dan baris "Ghost says:", warna hijau lendir `[0.4, 1, 0.3]`.
  - Saat `hearts == 1`: `SpookyVignetteView` berdenyut merah (`.repeatForever`, dimatikan bila Reduce Motion).
  - "+{lastPoints}" meletup saat `successCount` berubah.
- [ ] **Step 2: `CountdownView`** (angka 3-2-1 besar dengan skala pegas) dan **`PauseMenuView`**: "Paused", tombol "Resume" (`resumeRound`), "Restart" (`restartRound`), "Quit" (`isARActive = false`).
  - Untuk `.trackingLost`, tampilkan kartu "Where's your face? 👀" (mode dunia: "Point at the floor again") tanpa tombol.
  - Untuk `.needsHand`: "Raise your palm ✋".
- [ ] **Step 3: `GhostARView`.**
  - Hapus `GestureProgressRing` tepuk, `StoryFinaleView`, dan pemicu cheer cerita.
  - Pasang `RoundHUDView`.
  - `sensoryFeedback` untuk `successCount` (`.success`), `missCount` (`.error`), dan `jumpscareCount` (`.impact(weight: .heavy)`), mengikuti `hapticsEnabled`.
  - `pauseRound()` saat `showSettings` atau `capturedPhoto` berubah menjadi aktif, dan dari `.onChange(of: scenePhase)`.
- [ ] **Step 4: `StoryOverlayView`.** Sisakan gelembung untuk `hud.introLine` (2,5 dtk) dan `hud.tutorialLine`; hapus kartu langkah cerita, nomor langkah, dan nudge.
- [ ] **Step 5:** Tambahkan semua string baru + terjemahan id:

  | Inggris | Indonesia |
  |---|---|
  | "Ghost says:" | "Hantu bilang:" |
  | "Paused" | "Dijeda" |
  | "Resume" | "Lanjut" |
  | "Restart" | "Ulang" |
  | "Quit" | "Keluar" |
  | "Where's your face? 👀" | "Mana wajahmu? 👀" |
  | "Point at the floor again" | "Arahkan ke lantai lagi" |
  | "Raise your palm ✋" | "Angkat telapak tanganmu ✋" |

- [ ] **Step 6: Verifikasi.** `$BUILD` dan `$TEST` lulus.
- [ ] **Step 7:** Commit: `feat: add round HUD, countdown and pause menu`.

---

### Task 14: Layar hasil dan naik level

**Files:**
- Create: `AR2/Views/RoundResultView.swift` (berisi `RoundResultView`, `LevelUpView`)
- Modify: `AR2/Views/GhostARView.swift`, `AR2/Localizable.xcstrings`

**Interfaces:**
- Consumes: `model.roundSummary`, `model.resultPhoto`, `restartRound()`, `CosmeticCatalog`, `PlayerProgress.progress(forXP:)`
- Produces:
  - `RoundResultView(summary: RoundSummary, photo: UIImage?, onAgain: () -> Void, onTry: (String) -> Void, onHome: () -> Void)`
  - `onTry` berisi id hantu baru: tulis `AppStorage(selectedGhost)` lalu `restartRound` dengan hantu itu (model perlu `func switchGhost(toID:)`, yang menukar model 3D saat `.hidden` seperti alur ganti wujud lama).

- [ ] **Step 1: `RoundResultView`.**
  - Judul: "{ghost} wins!" (kalah) atau "You befriended {ghost}!" (menang).
  - Skor besar, "Best: {best}" + lencana "New record!".
  - Bintang ★☆☆ yang menyala satu per satu.
  - Bar XP terisi dari XP lama ke XP baru (animasi 1 dtk).
  - Untuk setiap level naik, tampilkan `LevelUpView` berurutan: "LEVEL UP!", "Lv {n}", kartu hadiah (ikon jenis, nama, contoh warna atau simbol), jingle hantu, dan haptic `.success`.
  - Thumbnail foto + `ShareLink`.
  - Tombol "Again!" (utama), "Try {ghost}" (bila `newlyUnlocked` tidak kosong), dan "Other ghosts" (ke Home).
  - Untuk Pixel ★ pertama, tampilkan "All ghosts unlocked!".
- [ ] **Step 2:** Tampilkan sebagai overlay penuh saat `roundSummary != nil`. "Again!" memanggil `restartRound()`: ronde baru, hantu bangkit cepat, kamera tidak dimulai ulang.
  - `restartRound()` mengosongkan `roundSummary` lebih dulu, sehingga overlay (dan tombolnya) hilang. Ketukan ganda tidak bisa memicu dua restart.
  - `restartRound()` tidak melakukan apa pun bila ronde sedang berjalan.
- [ ] **Step 3:** String + terjemahan id:

  | Inggris | Indonesia |
  |---|---|
  | "%@ wins!" | "%@ menang!" |
  | "You befriended %@!" | "Kamu berteman dengan %@!" |
  | "Best: %lld" | "Rekor: %lld" |
  | "New record!" | "Rekor baru!" |
  | "LEVEL UP!" | "NAIK LEVEL!" |
  | "Again!" | "Lagi!" |
  | "Try %@" | "Coba %@" |
  | "Other ghosts" | "Hantu lain" |
  | "All ghosts unlocked!" | "Semua hantu terbuka!" |

- [ ] **Step 4: Verifikasi.** `$BUILD` dan `$TEST` lulus.
- [ ] **Step 5:** Commit: `feat: add round results and level-up reveal`.

---

### ⛳ Titik cek perangkat A (oleh pengguna di iPhone)

Bangun ke iPhone dari Xcode dengan launch argument `-debug.roundSeed 42`. Lalu:
1. Main 3 ronde dengan Mister Q (tutorial muncul di ronde pertama).
2. Catat setiap gestur yang terasa telat atau tidak terbaca. Overlay DEBUG menampilkan bentuk tangan dan nilai blendshape.
3. Coba jeda: tutup wajah dengan tangan saat perintah "Hide your face" (tidak boleh menjeda), keluarkan wajah dari kamera (harus menjeda), dan tekan tombol Home lalu kembali.
4. Kalah dengan sengaja: jumpscare, foto, layar hasil, "Again!".

Laporkan temuannya. Nilai `RoundRules` (lantai, `timeFactor`, durasi tahan) disetel sesuai temuan **sebelum** Task 15.

---

### Task 15: Home sebagai layar pilih level, Koleksi, Pengaturan, Onboarding

**Files:**
- Create: `AR2/Views/CollectionView.swift`
- Modify:
  - `AR2/Views/HomeView.swift`, `AR2/Views/SettingsView.swift`, `AR2/Views/OnboardingView.swift`, `AR2/Localizable.xcstrings`;
  - `AR2/AR2App.swift` atau `ContentView`: migrasi `ProgressRules.migrateLegacy` sekali saat aplikasi mulai, lalu `progressMigrated = true`.

**Interfaces:**
- Consumes: `ProgressRules.isUnlocked`, `SavedProgress.decodeRecords`, `PlayerProgress.progress(forXP:)`, `CosmeticCatalog`, kunci `AppSettings` (Task 8)

- [ ] **Step 1: Home** (sketsa §4 spesifikasi):
  - Header: "Lv {n}", bar XP, gelar yang dipakai, dan tombol 🎒 yang membuka `CollectionView` sebagai sheet.
  - Di atas hero: "LEVEL {i} · {ghost}".
  - Di bawah hero: ★ dan "Best {best}".
  - Hantu terkunci:
    - `GhostHeroView` digelapkan (`.brightness(-0.6)`, `.saturation(0)`) dengan ikon 🔒;
    - tombol utama dinonaktifkan dan bertuliskan "Locked: get ★ on {prev} or reach Lv {2i−1}".
  - Tombol utama "PLAY" (menggantikan "SUMMON THE GHOST").
  - `PageDots` memakai bintang: titik penuh bila ≥ 1★.
  - Teks "{x}/30 ★" menggantikan "x of 10 stories complete".
- [ ] **Step 2: `CollectionView`.**
  - Tiga bagian (Titles, Frames, Auras), masing-masing grid kosmetik.
  - Kosmetik yang terbuka bisa diketuk untuk dipakai (tulis id ke kunci `equipped*`; bingkai dan aura punya opsi "None").
  - Kosmetik yang terkunci tampil redup dengan "Lv {n}".
- [ ] **Step 3: Pengaturan.** Toggle "Jumpscare" (`AppSettings.jumpscareEnabled`) dengan penjelasan "Turn off for a gentler ending", dan tombol "Replay tutorial" (reset `hasSeenRoundTutorial`).
- [ ] **Step 4: Onboarding.** Perbarui halaman yang menjelaskan cerita dan tepuk menjadi: aturan "Ghost says", 3 nyawa, dan bintang/level. Kalimat pendek.
- [ ] **Step 5:** String + terjemahan id untuk semua teks di Step 1–4.
- [ ] **Step 6: Verifikasi.**
  - `$BUILD` dan `$TEST` lulus.
  - Jalankan di simulator, lalu ambil tangkapan layar Home: hantu 1 terbuka, hantu 2 terkunci dengan teks syarat, Lv 1, dan tombol 🎒 membuka Koleksi.
  - Ulangi dengan `-AppleLanguages (id)` untuk mengecek terjemahan.
- [ ] **Step 7:** Commit: `feat: turn home into level select with collection`.

---

### Task 16: Bersih-bersih, lokalisasi, dokumentasi

**Files:**
- Delete: `AR2/AR/StoryProgress.swift`, `AR2Tests/StoryProgressTests.swift`
- Modify: `AR2Tests/GhostStoryCatalogTests.swift` (tes "different spot each step" dihapus bila titik cerita tidak dipakai lagi; tes panjang kalimat dan keunikan tetap), `CLAUDE.md`, `AR2/Localizable.xcstrings`

- [ ] **Step 1:** Hapus file, `StoryFinaleView`, dan kode mati lainnya yang tidak lagi dirujuk, yaitu simbol cerita yang hanya dipakai `StoryProgress`. Cek dengan `grep -rn "StoryProgress\|StoryFinaleView\|storyStepIndex\|transformCount" AR2 AR2Tests`. Expected: kosong.
- [ ] **Step 2: Cek lokalisasi.**

```bash
python3 -I -c "import json,sys;d=json.load(open('AR2/Localizable.xcstrings'));m=[k for k,v in d['strings'].items() if k.strip() and 'id' not in v.get('localizations',{}) and v.get('shouldTranslate',True)];print('\n'.join(m));sys.exit(1 if m else 0)"
```

  Expected: tidak ada output, exit 0.
- [ ] **Step 3: Perbarui `CLAUDE.md`.**
  - Ringkasan proyek: ronde kilat, 10 level, level pemain.
  - Bagian "Story" diganti "Round": `RoundEngine`, `CommandDeck`, `TrackingGate`, `TutorialScript`, `ProgressRules`, `PlayerProgress`, `CosmeticCatalog`; `GhostMotion.Tempo` dan `.lunging`; aturan awal-baru di detektor.
  - Launch argument `-debug.roundSeed` dan `-debug.noMiss`.
  - Hapus kalimat tentang tepuk mengganti hantu dan tentang "transform button".
- [ ] **Step 4:** `$BUILD` dan `$TEST` lulus.
- [ ] **Step 5:** Commit: `chore: remove story mode leftovers and update docs`.

---

### ⛳ Titik cek perangkat B (oleh pengguna di iPhone)

1. **Main ulang:** main setiap hantu yang terbuka minimal 2 ronde. Catat skor dan lama ronde. Targetnya: ronde 45–120 dtk, dan ★ pertama Mister Q bisa didapat di percobaan pertama atau kedua.
2. **Mode dunia:** `-debug.forceWorldMode YES`, lalu main satu ronde: perintah hanya gestur tangan, jumpscare melesat ke kamera.
3. **Migrasi:** pasang build lama, tamatkan satu cerita, lalu pasang build baru. Hantu itu dan hantu sesudahnya harus terbuka, dengan +150 XP satu kali.
4. **Toggle Jumpscare mati:** kalah tanpa jumpscare.
5. **Sampai menang:** `-debug.noMiss YES` sampai perintah ke-25. Yang diharapkan: pesta, bonus, layar hasil menang.

Setel ambang bintang dan `startTime` per hantu dari data ini. Itu commit terpisah: `tune: adjust round difficulty from playtest`.
