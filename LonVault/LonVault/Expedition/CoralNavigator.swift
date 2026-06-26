//
//  CoralNavigator.swift
//  LonVault
//
//  The heart of a single expedition. It owns the floor, the explorer's
//  hearts / gold / keys, the relics picked up this run, and the rules that
//  fire when a square is turned over. The UI talks to this object and listens
//  for outcomes; it holds no view code of its own.
//

import Foundation

/// What happened when the explorer turned a square over. The UI reads this to
/// animate, pop dialogs, update the HUD.
enum RevealOutcome {
    case gold(Int)
    case key(Int)
    case trap(damage: Int, blocked: Bool)
    case windEvent(Omen)
    case dragonEvent(Omen)
    case foundChest          // a sealed chest surfaced; awaiting a key
    case foundVaultEntrance  // the hidden entrance surfaced
    case quiet               // a calm character/already-handled tile
}

/// Result of trying to open a chest.
enum ChestOutcome {
    case needKey
    case gold(Int)
    case relic(Relic)
    case healed(Int)
}

/// Reasons a run ends.
enum ExpeditionEnding {
    case drowned        // hearts hit zero
    case vaultClaimed   // grabbed the Dragon Vault
    case withdrew       // player chose to leave
}

/// Drives one expedition through Coral Hall.
final class CoralNavigator {

    // MARK: - Live run state

    let floor: VaultFloor
    private(set) var hearts: Int
    private(set) var maxHearts: Int
    private(set) var gold: Int = 0
    private(set) var keys: Int = 0
    private(set) var relics: [Relic] = []
    private(set) var revealedCount: Int = 0
    private(set) var trapEscapes: Int = 0
    private(set) var isOver = false

    // Run modifiers driven by relics / omens.
    private var shieldCharges = 0          // each absorbs one trap fully
    private var trapDamageReduction = 0    // Golden Scale
    private var goldMultiplierBonus = 0.0  // Lucky Koi etc., as a fraction
    private var doubleNextGold = false     // Storm Conch / Lucky Eddy
    private var serpentArmed = false       // Serpent Bangle: first trap free
    private var moonFortune = false        // Moon Pearl: kinder wind events
    private var vaultRevealedEarly = false // Dragon Eye

    private let oracle: VaultOracle
    private let profile: ExplorerProfile

    // MARK: - Callbacks the UI subscribes to

    var onStateChange: (() -> Void)?
    var onCellChanged: ((GridSpot) -> Void)?
    var onVaultBecameAvailable: (() -> Void)?
    var onAchievement: ((Achievement) -> Void)?

    private var vaultAnnounced = false

    // MARK: - Init

    init(seed: UInt64, profile: ExplorerProfile) {
        self.profile = profile
        self.floor = DragonCartographer().drawFloor(seed: seed)
        self.maxHearts = profile.startingHearts
        self.hearts = profile.startingHearts
        self.goldMultiplierBonus = Double(profile.goldBonusPercent) / 100.0
        self.oracle = VaultOracle(seed: seed &+ 0x5EED)

        // Apply provisions bought at the workshop before this dive. Extra hearts
        // raise both the cap and the current count; keys and shields start the
        // run already in hand. The view controller clears them afterwards so
        // they cannot be spent on a second run.
        let bought = profile.provisions
        if bought.hearts > 0 {
            maxHearts += bought.hearts
            hearts += bought.hearts
        }
        keys += bought.keys
        shieldCharges += bought.shields
    }

    // MARK: - Derived progress

    /// Fraction of the floor turned over, 0...1.
    var revealProgress: Double {
        Double(revealedCount) / Double(floor.totalCells)
    }

    /// The Dragon Vault becomes enterable once 70% is revealed AND 3 keys held.
    var isVaultAvailable: Bool {
        revealProgress >= 0.70 && keys >= 3
    }

    // MARK: - Revealing a square

    /// Turn over a square. Returns the outcome, or nil if the tap is a no-op
    /// (already revealed, or run already finished).
    @discardableResult
    func reveal(at spot: GridSpot) -> RevealOutcome? {
        guard !isOver else { return nil }
        let cell = floor.cell(at: spot)
        guard !cell.isRevealed else { return nil }

        cell.isRevealed = true
        revealedCount += 1

        let outcome = resolve(cell)
        announceVaultIfReady()
        notifyState()
        onCellChanged?(spot)
        return outcome
    }

    /// Apply the consequence of a freshly revealed cell.
    private func resolve(_ cell: VaultCell) -> RevealOutcome {
        // Furniture takes priority over the underlying tile.
        switch cell.furniture {
        case .chest:
            return .foundChest
        case .dragonVault:
            return .foundVaultEntrance
        case .none:
            break
        }

        switch cell.tile.suit {
        case .character:
            let amount = applyGold(cell.tile.goldReward)
            return .gold(amount)

        case .bamboo:
            keys += 1
            return .key(1)

        case .dot:
            return takeTrapHit()

        case .wind:
            let omen = oracle.drawWindOmen(fortunate: moonFortune)
            apply(omen)
            return .windEvent(omen)

        case .dragon:
            unlock(.dragonWhisperer)
            let omen = oracle.drawDragonOmen()
            apply(omen)
            return .dragonEvent(omen)
        }
    }

    // MARK: - Trap handling

    private func takeTrapHit() -> RevealOutcome {
        // Serpent Bangle waves off the first trap of the run for free.
        if serpentArmed {
            serpentArmed = false
            trapEscapes += 1
            return .trap(damage: 0, blocked: true)
        }
        // A held ward (shield) soaks the whole hit.
        if shieldCharges > 0 {
            shieldCharges -= 1
            trapEscapes += 1
            return .trap(damage: 0, blocked: true)
        }
        // Golden Scale shaves the damage; a trap normally costs one heart.
        let applied = max(0, 1 - trapDamageReduction)
        if applied == 0 {
            trapEscapes += 1
            return .trap(damage: 0, blocked: true)
        }
        hearts -= applied
        if hearts <= 0 {
            hearts = 0
            isOver = true
        }
        return .trap(damage: applied, blocked: false)
    }

    // MARK: - Gold

    private func applyGold(_ base: Int) -> Int {
        guard base > 0 else { return 0 }
        var multiplier = 1.0 + goldMultiplierBonus
        if doubleNextGold {
            multiplier *= 2.0
            doubleNextGold = false
        }
        let amount = Int((Double(base) * multiplier).rounded())
        gold += amount
        return amount
    }

    // MARK: - Omen effects

    private func apply(_ omen: Omen) {
        switch omen.effect {
        case .gold(let g):       _ = applyGold(g)
        case .loseGold(let g):   gold = max(0, gold - g)
        case .heal(let h):       hearts = min(maxHearts, hearts + h)
        case .wound(let w):      applyDirectWound(w)
        case .grantKey(let k):   keys += k
        case .grantShield:       shieldCharges += 1
        case .grantRelic:        collect(randomRelic())
        case .revealNeighbours:  break // handled by the engine caller via revealNeighbours(of:)
        case .doubleNextGold:    doubleNextGold = true
        case .nothing:           break
        }
    }

    /// A wound that ignores shields (event-driven, e.g. Dragon's Toll).
    private func applyDirectWound(_ amount: Int) {
        hearts -= amount
        if hearts <= 0 {
            hearts = 0
            isOver = true
        }
    }

    // MARK: - Chests

    /// Open a sealed chest at `spot`, spending one key.
    func openChest(at spot: GridSpot) -> ChestOutcome {
        let cell = floor.cell(at: spot)
        guard cell.isSealedChest else { return .needKey }
        guard keys > 0 else { return .needKey }

        keys -= 1
        cell.isOpened = true
        recordTreasure()
        unlock(.treasureHunter)

        let outcome = rollChestReward()
        notifyState()
        onCellChanged?(spot)
        return outcome
    }

    private func rollChestReward() -> ChestOutcome {
        let roll = Double.random(in: 0..<1)
        if roll < profile.treasureChance {
            let relic = randomRelic()
            collect(relic)
            return .relic(relic)
        } else if roll < profile.treasureChance + 0.15 {
            let heal = min(maxHearts, hearts + 1) - hearts
            hearts += heal
            return .healed(max(heal, 0))
        } else {
            let amount = applyGold(80 + Int.random(in: 0...6) * 20)
            return .gold(amount)
        }
    }

    // MARK: - Dragon Vault

    /// Claim the hidden vault. Returns the gold haul and the rare relic.
    func claimVault() -> (gold: Int, relic: Relic) {
        let cell = floor.cell(at: floor.vaultSpot)
        cell.isOpened = true
        recordTreasure()
        let haul = applyGold(500 + Int.random(in: 0...10) * 50)
        let relic = randomRelic()
        collect(relic)
        unlock(.vaultBreaker)
        isOver = true
        notifyState()
        return (haul, relic)
    }

    // MARK: - Relics

    private func randomRelic() -> Relic {
        Relic.allCases.randomElement() ?? .luckyKoi
    }

    /// Pick up a relic and apply its run-long effect immediately.
    func collect(_ relic: Relic) {
        relics.append(relic)
        switch relic {
        case .goldenScale:    trapDamageReduction = min(trapDamageReduction + 1, 1)
        case .luckyKoi:       goldMultiplierBonus += 0.20
        case .tideCharm:      maxHearts += 1; hearts += 1
        case .coralCrown:     hearts = min(maxHearts, hearts + 1)
        case .serpentBangle:  serpentArmed = true
        case .mooncellMirror: moonFortune = true
        case .stormConch:     doubleNextGold = true
        case .dragonEye:      vaultRevealedEarly = true
        case .pearlCompass:   break // surfaced visually by the UI
        case .abyssalLantern: break // engine exposes neighbour reveal to UI
        }
        notifyState()
    }

    var hasDragonEye: Bool { vaultRevealedEarly }
    var hasPearlCompass: Bool { relics.contains(.pearlCompass) }

    // MARK: - Neighbour reveal (vision omens / Abyssal Lantern)

    /// Turn up the eight squares around `spot` without triggering their traps'
    /// damage twice; used by vision events. Returns the spots changed.
    @discardableResult
    func revealNeighbours(of spot: GridSpot) -> [GridSpot] {
        var changed: [GridSpot] = []
        for dc in -1...1 {
            for dr in -1...1 {
                if dc == 0 && dr == 0 { continue }
                let c = spot.column + dc
                let r = spot.row + dr
                guard c >= 0, c < floor.columns, r >= 0, r < floor.rows else { continue }
                let neighbour = floor.cells[c][r]
                guard !neighbour.isRevealed, neighbour.furniture == .none, !neighbour.tile.isHazard else { continue }
                neighbour.isRevealed = true
                revealedCount += 1
                // Vision only banks gold/keys quietly; no event cascades.
                if neighbour.tile.suit == .character { _ = applyGold(neighbour.tile.goldReward) }
                if neighbour.tile.suit == .bamboo { keys += 1 }
                changed.append(neighbour.spot)
            }
        }
        if !changed.isEmpty {
            announceVaultIfReady()
            notifyState()
        }
        return changed
    }

    // MARK: - Ending

    func withdraw() { isOver = true }

    // MARK: - Internal plumbing

    private func recordTreasure() { /* counted at bank time via stats */ }

    private func unlock(_ achievement: Achievement) {
        onAchievement?(achievement)
    }

    private func announceVaultIfReady() {
        guard !vaultAnnounced, isVaultAvailable else { return }
        vaultAnnounced = true
        onVaultBecameAvailable?()
    }

    private func notifyState() {
        onStateChange?()
    }
}
