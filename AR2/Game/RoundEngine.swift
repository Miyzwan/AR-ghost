//
//  RoundEngine.swift
//  AR2
//

import Foundation

enum MissReason: Equatable {
    case timeout
    case fooledByTrap
}

enum RoundOutcome: Equatable {
    case lost
    case won
}

/// Kejadian yang harus diterjemahkan `GhostARModel` menjadi animasi, suara, dan HUD.
enum RoundEvent: Equatable {
    case countdownStarted
    case commandStarted(Command)
    case success(points: Int)
    case trapPassed(points: Int)
    case miss(MissReason)
    /// Hantu harus pindah titik; panggil `arrived(at:ghostOnScreen:)` setelah ia muncul lagi.
    case relocate
    case finished(RoundOutcome)
}

/// Mesin keadaan satu ronde kilat. Murni dan berbasis timestamp: tidak ada timer, jadi tidak ada
/// callback yang tertinggal setelah layar AR ditutup, dan semua aturan bisa diuji.
struct RoundEngine {
    enum Phase: Equatable {
        case intro(until: TimeInterval)
        case countdown(until: TimeInterval)
        case command(Command, deadline: TimeInterval)
        /// Hantu bereaksi (sukses atau meleset); perintah berikutnya menunggu.
        case reacting(until: TimeInterval)
        case moving
        case paused
        case over(RoundOutcome)
    }

    private let challenge: GhostChallenge
    private var commands: any CommandSource
    /// DEBUG: meleset tidak mengurangi nyawa, untuk menguji sampai perintah terakhir.
    private let noMiss: Bool

    private(set) var phase: Phase
    private(set) var score = 0
    private(set) var hearts = RoundRules.hearts
    private(set) var streak = 0
    /// Perintah yang sudah selesai (sukses, meleset, atau jebakan).
    private(set) var completed = 0

    /// Perintah yang diulang setelah jeda dengan hitung mundur.
    private var pendingCommand: Command?
    private var pausedFrom: (phase: Phase, time: TimeInterval)?

    init(challenge: GhostChallenge, commands: any CommandSource, skipIntro: Bool, noMiss: Bool = false, startTime: TimeInterval) {
        self.challenge = challenge
        self.commands = commands
        self.noMiss = noMiss
        phase = .intro(until: skipIntro ? startTime : startTime + RoundRules.introDuration)
    }

    var multiplier: Int { RoundRules.multiplier(streak: streak) }

    var currentCommand: Command? {
        guard case let .command(command, _) = phase else { return nil }
        return command
    }

    /// Sisa waktu perintah, 0...1.
    func timeRemaining(at now: TimeInterval) -> Double {
        guard case let .command(command, deadline) = phase, command.duration > 0 else { return 0 }
        return min(max((deadline - now) / command.duration, 0), 1)
    }

    /// Angka hitung mundur (3, 2, 1) atau `nil` di luar hitung mundur.
    func countdownRemaining(at now: TimeInterval) -> Int? {
        guard case let .countdown(until) = phase else { return nil }
        return max(Int((until - now).rounded(.up)), 1)
    }

    // MARK: - Input

    mutating func update(at now: TimeInterval, ghostOnScreen: Bool) -> [RoundEvent] {
        switch phase {
        case let .intro(until) where now >= until:
            phase = .countdown(until: now + RoundRules.countdownDuration)
            return [.countdownStarted]
        case let .countdown(until) where now >= until:
            return startCommand(at: now, ghostOnScreen: ghostOnScreen)
        case let .command(command, deadline) where now >= deadline:
            return command.isTrap ? resolveTrapPassed(at: now) : resolveMiss(.timeout, at: now)
        case let .reacting(until) where now >= until:
            let interval = challenge.relocationInterval(afterCompleted: completed)
            if completed % interval == 0 {
                phase = .moving
                return [.relocate]
            }
            return startCommand(at: now, ghostOnScreen: ghostOnScreen)
        default:
            return []
        }
    }

    mutating func gestureCompleted(at now: TimeInterval) -> [RoundEvent] {
        guard case let .command(command, deadline) = phase else { return [] }
        if command.isTrap {
            return resolveMiss(.fooledByTrap, at: now)
        }
        let remaining = command.duration > 0 ? min(max((deadline - now) / command.duration, 0), 1) : 0
        // Toleransi kecil: selisih timestamp floating point (mis. 3.9999…) tidak boleh memotong bonus
        let bonus = Int((Double(RoundRules.speedBonus) * remaining + 1e-6).rounded(.down))
        let points = (RoundRules.basePoints + bonus) * multiplier
        score += points
        streak += 1
        completed += 1
        return [.success(points: points)] + afterResult(at: now, reaction: RoundRules.reactDuration)
    }

    /// Hantu sudah muncul di titik barunya.
    mutating func arrived(at now: TimeInterval, ghostOnScreen: Bool) -> [RoundEvent] {
        guard phase == .moving else { return [] }
        return startCommand(at: now, ghostOnScreen: ghostOnScreen)
    }

    mutating func pause(at now: TimeInterval) {
        switch phase {
        case .paused, .over: return
        default:
            pausedFrom = (phase, now)
            phase = .paused
        }
    }

    /// Perintah yang sedang berjalan diulang dengan waktu penuh; fase lain digeser selama jeda.
    mutating func resume(at now: TimeInterval, countdown: Bool) -> [RoundEvent] {
        guard phase == .paused, let saved = pausedFrom else { return [] }
        pausedFrom = nil
        let elapsed = now - saved.time
        switch saved.phase {
        case let .command(command, _):
            if countdown {
                pendingCommand = command
                phase = .countdown(until: now + RoundRules.countdownDuration)
                return [.countdownStarted]
            }
            phase = .command(command, deadline: now + command.duration)
            return [.commandStarted(command)]
        case let .intro(until):
            phase = .intro(until: until + elapsed)
        case let .countdown(until):
            phase = .countdown(until: until + elapsed)
        case let .reacting(until):
            phase = .reacting(until: until + elapsed)
        default:
            phase = saved.phase
        }
        return []
    }

    // MARK: - Hasil perintah

    private mutating func startCommand(at now: TimeInterval, ghostOnScreen: Bool) -> [RoundEvent] {
        let command = pendingCommand ?? commands.next(index: completed, ghostOnScreen: ghostOnScreen)
        pendingCommand = nil
        phase = .command(command, deadline: now + command.duration)
        return [.commandStarted(command)]
    }

    private mutating func resolveTrapPassed(at now: TimeInterval) -> [RoundEvent] {
        let points = RoundRules.trapPoints * multiplier
        score += points
        streak += 1
        completed += 1
        return [.trapPassed(points: points)] + afterResult(at: now, reaction: RoundRules.reactDuration)
    }

    private mutating func resolveMiss(_ reason: MissReason, at now: TimeInterval) -> [RoundEvent] {
        if !noMiss { hearts -= 1 }
        streak = 0
        completed += 1
        return [.miss(reason)] + afterResult(at: now, reaction: RoundRules.missDuration)
    }

    /// Kalah diperiksa lebih dulu: meleset di perintah terakhir dengan nyawa terakhir tetap kalah.
    private mutating func afterResult(at now: TimeInterval, reaction: TimeInterval) -> [RoundEvent] {
        if hearts <= 0 {
            phase = .over(.lost)
            return [.finished(.lost)]
        }
        if completed >= RoundRules.commandsToWin {
            score += RoundRules.winBonus
            phase = .over(.won)
            return [.finished(.won)]
        }
        phase = .reacting(until: now + reaction)
        return []
    }
}
