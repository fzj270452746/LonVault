//
//  VaultOracle.swift
//  LonVault
//
//  The oracle decides what a Wind or Dragon tile means this time. Each
//  expedition draws from a shared pool of twenty omens, so no two runs read
//  the same. Wind tiles pull everyday omens; Dragon tiles pull the rare ones.
//

import Foundation
import GameplayKit

/// A single thing an event can do to the run. The engine reads `effect` and
/// applies it; `title`/`detail` are surfaced to the player.
struct Omen {
    enum Effect {
        case gold(Int)
        case loseGold(Int)
        case heal(Int)
        case wound(Int)
        case grantKey(Int)
        case grantShield          // negates the next trap
        case grantRelic
        case revealNeighbours     // turn up the 8 surrounding squares
        case doubleNextGold       // next tile's gold is doubled
        case nothing              // a quiet current
    }

    let title: String
    let detail: String
    let effect: Effect
    let isRare: Bool   // true => only Dragon tiles draw it
}

/// Draws omens for the expedition. World-themed name, deliberately not "EventManager".
final class VaultOracle {

    private var rng: GKMersenneTwisterRandomSource
    private let pool: [Omen]

    init(seed: UInt64) {
        self.rng = GKMersenneTwisterRandomSource(seed: seed)
        self.pool = VaultOracle.allOmens
    }

    /// Pull an omen for a Wind tile — common omens only.
    func drawWindOmen(fortunate: Bool) -> Omen {
        let common = pool.filter { !$0.isRare }
        // Moon Pearl tilts Wind events toward the helpful half.
        let candidates = fortunate ? common.filter { $0.isHelpful } : common
        let bag = candidates.isEmpty ? common : candidates
        return bag[rng.nextInt(upperBound: bag.count)]
    }

    /// Pull an omen for a Dragon tile — the rare, powerful half.
    func drawDragonOmen() -> Omen {
        let rare = pool.filter { $0.isRare }
        return rare[rng.nextInt(upperBound: rare.count)]
    }

    // MARK: - The twenty omens

    static let allOmens: [Omen] = [
        // --- Common (Wind) ---
        Omen(title: "Pearl Current", detail: "A drift of coins washes past. +40 gold.", effect: .gold(40), isRare: false),
        Omen(title: "Sunken Purse", detail: "An old purse spills open. +60 gold.", effect: .gold(60), isRare: false),
        Omen(title: "Tide Blessing", detail: "Warm water mends a wound. +1 heart.", effect: .heal(1), isRare: false),
        Omen(title: "Guardian Ward", detail: "A ward forms around you. Next trap is blocked.", effect: .grantShield, isRare: false),
        Omen(title: "Lost Key", detail: "A dragon key rests in the silt. +1 key.", effect: .grantKey(1), isRare: false),
        Omen(title: "Clear Vision", detail: "The water stills. Nearby squares surface.", effect: .revealNeighbours, isRare: false),
        Omen(title: "Greedy Eel", detail: "An eel snatches at your pouch. -30 gold.", effect: .loseGold(30), isRare: false),
        Omen(title: "Sharp Coral", detail: "Coral grazes you. -1 heart.", effect: .wound(1), isRare: false),
        Omen(title: "Still Water", detail: "Nothing stirs in the current.", effect: .nothing, isRare: false),
        Omen(title: "Lucky Eddy", detail: "A swirl of fortune. Next tile's gold doubles.", effect: .doubleNextGold, isRare: false),
        Omen(title: "Coin Shoal", detail: "A shoal of golden fish. +50 gold.", effect: .gold(50), isRare: false),
        Omen(title: "Minor Mend", detail: "A jellyfish soothes you. +1 heart.", effect: .heal(1), isRare: false),
        Omen(title: "Twin Keys", detail: "Two keys glint together. +2 keys.", effect: .grantKey(2), isRare: false),
        Omen(title: "Murky Veil", detail: "Silt clouds your purse. -20 gold.", effect: .loseGold(20), isRare: false),

        // --- Rare (Dragon) ---
        Omen(title: "Dragon's Hoard", detail: "The dragon shares its hoard. +200 gold.", effect: .gold(200), isRare: true),
        Omen(title: "Ancient Relic", detail: "A relic of the deep is yours.", effect: .grantRelic, isRare: true),
        Omen(title: "Dragon's Mercy", detail: "The dragon restores you fully. +3 hearts.", effect: .heal(3), isRare: true),
        Omen(title: "Master Key", detail: "A key ring of the old kings. +3 keys.", effect: .grantKey(3), isRare: true),
        Omen(title: "Dragon's Eye", detail: "The floor reveals itself around you.", effect: .revealNeighbours, isRare: true),
        Omen(title: "Dragon's Toll", detail: "The dragon tests your courage. -2 hearts.", effect: .wound(2), isRare: true),
    ]
}

private extension Omen {
    /// Used by Moon Pearl to bias Wind draws toward beneficial omens.
    var isHelpful: Bool {
        switch effect {
        case .gold, .heal, .grantKey, .grantShield, .grantRelic, .revealNeighbours, .doubleNextGold:
            return true
        case .loseGold, .wound, .nothing:
            return false
        }
    }
}
