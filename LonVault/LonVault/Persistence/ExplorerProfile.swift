//
//  ExplorerProfile.swift
//  LonVault
//
//  Everything that survives between expeditions: the explorer's rank, banked
//  gold, lifetime statistics, and earned achievements. Plain Codable values so
//  the archivist can write them to disk without ceremony.
//

import Foundation

/// Lifetime tallies shown on the stats panel.
struct ExpeditionStats: Codable {
    var tilesRevealed: Int = 0
    var treasuresFound: Int = 0      // chests opened + vaults claimed
    var trapEscapes: Int = 0         // traps shrugged off by shield / scale
    var longestExpedition: Int = 0   // most tiles revealed in a single run
    var expeditionsRun: Int = 0
    var vaultsClaimed: Int = 0
}

/// The four MVP achievements.
enum Achievement: String, CaseIterable, Codable {
    case treasureHunter = "Treasure Hunter"
    case dragonWhisperer = "Dragon Whisperer"
    case vaultBreaker = "Vault Breaker"
    case coralMaster = "Coral Master"

    var detail: String {
        switch self {
        case .treasureHunter:  return "Open your first ancient chest."
        case .dragonWhisperer: return "Trigger a Dragon tile event."
        case .vaultBreaker:    return "Claim the hidden Dragon Vault."
        case .coralMaster:     return "Reach Explorer Rank 10."
        }
    }

    var icon: String {
        switch self {
        case .treasureHunter:  return "📦"
        case .dragonWhisperer: return "🐉"
        case .vaultBreaker:    return "💎"
        case .coralMaster:     return "🏆"
        }
    }
}

/// Permanent upgrades bought at the Dragon Workshop with banked gold. Each
/// raises a starting bonus for every future dive and never resets.
struct WorkshopUpgrades: Codable {
    var heart = 0    // +1 max heart per level
    var gold = 0     // +5% gold per level
    var luck = 0     // +4% chest-relic chance per level

    static let heartCap = 5
    static let goldCap = 8
    static let luckCap = 5
}

/// One-shot provisions bought before a dive. Consumed by the navigator at the
/// start of the run, then cleared so they are never spent twice.
struct PendingProvisions: Codable {
    var keys = 0      // start the run already holding this many keys
    var hearts = 0    // extra starting (and max) hearts for this run only
    var shields = 0   // trap-absorbing shield charges to begin with

    var isEmpty: Bool { keys == 0 && hearts == 0 && shields == 0 }
}

/// The persisted save. One value, written whole.
struct ExplorerProfile: Codable {
    var rank: Int = 1
    var xp: Int = 0
    var bankedGold: Int = 0
    var stats = ExpeditionStats()
    var unlocked: Set<Achievement> = []
    var upgrades = WorkshopUpgrades()
    var provisions = PendingProvisions()

    // MARK: - Backward-compatible decoding
    //
    // Older saves predate the workshop fields. Decode each key on its own so a
    // profile written before this feature still loads — and keeps its gold —
    // instead of failing the whole decode and silently resetting to a fresh
    // explorer.
    private enum CodingKeys: String, CodingKey {
        case rank, xp, bankedGold, stats, unlocked, upgrades, provisions
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rank = try c.decodeIfPresent(Int.self, forKey: .rank) ?? 1
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        bankedGold = try c.decodeIfPresent(Int.self, forKey: .bankedGold) ?? 0
        stats = try c.decodeIfPresent(ExpeditionStats.self, forKey: .stats) ?? ExpeditionStats()
        unlocked = try c.decodeIfPresent(Set<Achievement>.self, forKey: .unlocked) ?? []
        upgrades = try c.decodeIfPresent(WorkshopUpgrades.self, forKey: .upgrades) ?? WorkshopUpgrades()
        provisions = try c.decodeIfPresent(PendingProvisions.self, forKey: .provisions) ?? PendingProvisions()
    }

    // MARK: - Rank curve (1 -> 50)

    /// XP required to advance from `rank` to the next.
    static func xpForNext(rank: Int) -> Int {
        guard rank < 50 else { return .max }
        return 100 + (rank - 1) * 50
    }

    var isMaxRank: Bool { rank >= 50 }

    /// Apply earned XP, rolling over into as many rank-ups as it covers.
    /// Returns the number of ranks gained.
    @discardableResult
    mutating func award(xp earned: Int) -> Int {
        guard earned > 0 else { return 0 }
        xp += earned
        var gained = 0
        while !isMaxRank {
            let need = ExplorerProfile.xpForNext(rank: rank)
            if xp >= need {
                xp -= need
                rank += 1
                gained += 1
            } else {
                break
            }
        }
        if isMaxRank { xp = 0 }
        if rank >= 10 { unlocked.insert(.coralMaster) }
        return gained
    }

    // MARK: - Rank- and workshop-driven starting bonuses

    /// Hearts the explorer starts a run with: base 5, +1 every 8 ranks, plus
    /// every Reinforced Hull upgrade, the whole thing capped at 10.
    var startingHearts: Int {
        min(5 + (rank - 1) / 8 + upgrades.heart, 10)
    }

    /// Flat percentage bonus applied to all gold earned: rank curve plus the
    /// Golden Ledger upgrade (+5% each).
    var goldBonusPercent: Int {
        min((rank - 1) * 2 + upgrades.gold * 5, 80)
    }

    /// Extra chance (0...1) that a chest yields a relic instead of plain gold:
    /// rank curve plus the Lucky Charm upgrade (+4% each).
    var treasureChance: Double {
        min(0.30 + Double(rank - 1) * 0.01 + Double(upgrades.luck) * 0.04, 0.90)
    }

    // MARK: - Workshop pricing
    //
    // Permanent upgrades climb in price the more you own, so each tier costs
    // meaningfully more banked gold than the last. Provisions are flat per unit.

    /// Gold to buy the next level of a permanent upgrade, given how many are
    /// already owned. Returns nil once the upgrade is maxed.
    static func upgradeCost(owned: Int, base: Int, cap: Int) -> Int? {
        guard owned < cap else { return nil }
        return base + owned * base
    }

    /// Per-unit price of each provision, charged at the workshop.
    enum ProvisionPrice {
        static let key = 120
        static let heart = 100
        static let shield = 150
    }
}
