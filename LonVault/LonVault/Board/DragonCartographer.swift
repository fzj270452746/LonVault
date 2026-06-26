//
//  DragonCartographer.swift
//  LonVault
//
//  Lays out one Coral Hall floor from a seed: an 8x10 grid of mahjong tiles,
//  three to five sealed chests, a single hidden Dragon Vault entrance, and the
//  minesweeper-style hazard counts. Same seed, same floor — that is what keeps
//  the dungeon honestly procedural (and clear of 4.3 reskin territory).
//

import Foundation
import GameplayKit

/// The drawn floor plus the metadata the engine needs to run it.
struct VaultFloor {
    let columns: Int
    let rows: Int
    let cells: [[VaultCell]]            // [column][row]
    let chestSpots: [GridSpot]
    let vaultSpot: GridSpot

    var totalCells: Int { columns * rows }

    func cell(at spot: GridSpot) -> VaultCell {
        cells[spot.column][spot.row]
    }
}

/// Builds floors. Named for the explorer who maps the dragon's halls.
final class DragonCartographer {

    static let columns = 8
    static let rows = 10

    /// Draw a complete floor for the given seed.
    func drawFloor(seed: UInt64) -> VaultFloor {
        let rng = GKMersenneTwisterRandomSource(seed: seed)
        let cols = DragonCartographer.columns
        let rows = DragonCartographer.rows
        let total = cols * rows

        // 1. Decide how many of each special tile this floor carries.
        let hazardCount = 12 + rng.nextInt(upperBound: 5)   // 12..16 traps
        let keyCount    = 6  + rng.nextInt(upperBound: 3)   // 6..8 bamboo keys
        let windCount   = 8  + rng.nextInt(upperBound: 4)   // 8..11 wind events
        let dragonCount = 2  + rng.nextInt(upperBound: 2)   // 2..3 dragon tiles
        let chestCount  = 3  + rng.nextInt(upperBound: 3)   // 3..5 chests

        // 2. Build a flat bag of tile suits, then fill the rest with characters.
        var suits: [TileSuit] = []
        suits += Array(repeating: .dot,    count: hazardCount)
        suits += Array(repeating: .bamboo, count: keyCount)
        suits += Array(repeating: .wind,   count: windCount)
        suits += Array(repeating: .dragon, count: dragonCount)
        let characterCount = total - suits.count
        suits += Array(repeating: .character, count: max(0, characterCount))

        // 3. Shuffle the bag with the seeded RNG.
        suits = shuffle(suits, rng: rng)

        // 4. Materialise tiles into a flat array, then fold into a grid.
        var flatTiles: [MahjongTile] = suits.map { suit in
            switch suit {
            case .character: return MahjongTile(suit: .character, value: 1 + rng.nextInt(upperBound: 9))
            case .wind:      return MahjongTile(suit: .wind, value: rng.nextInt(upperBound: 4))
            default:         return MahjongTile(suit: suit, value: 0)
            }
        }

        // 5. Pick chest spots and the vault spot, none of them on a trap tile.
        let safeIndices = (0..<total).filter { flatTiles[$0].suit != .dot }
        var pool = shuffle(safeIndices, rng: rng)

        var chestIndexSet = Set<Int>()
        for _ in 0..<chestCount {
            if let idx = pool.popLast() { chestIndexSet.insert(idx) }
        }
        let vaultIndex = pool.popLast() ?? safeIndices.first ?? 0

        // The vault sits on a calm character tile so opening it never wounds.
        flatTiles[vaultIndex] = MahjongTile(suit: .character, value: 9)

        // 6. Assemble the grid of cells.
        func furniture(for index: Int) -> CellFurniture {
            if index == vaultIndex { return .dragonVault }
            if chestIndexSet.contains(index) { return .chest }
            return .none
        }

        var grid: [[VaultCell]] = Array(
            repeating: [], count: cols
        )
        for c in 0..<cols { grid[c].reserveCapacity(rows) }

        for index in 0..<total {
            let column = index % cols
            let row = index / cols
            let spot = GridSpot(column: column, row: row)
            let cell = VaultCell(spot: spot, tile: flatTiles[index], furniture: furniture(for: index))
            grid[column].append(cell)
        }

        // 7. Compute minesweeper hazard counts for every cell.
        for c in 0..<cols {
            for r in 0..<rows {
                grid[c][r].nearbyHazards = countHazards(around: GridSpot(column: c, row: r), in: grid, cols: cols, rows: rows)
            }
        }

        let chestSpots = chestIndexSet.map { GridSpot(column: $0 % cols, row: $0 / cols) }
        let vaultSpot = GridSpot(column: vaultIndex % cols, row: vaultIndex / cols)

        return VaultFloor(columns: cols, rows: rows, cells: grid, chestSpots: chestSpots, vaultSpot: vaultSpot)
    }

    // MARK: - Helpers

    /// Fisher–Yates with a seeded source so a seed reproduces the same floor.
    private func shuffle<T>(_ input: [T], rng: GKRandomSource) -> [T] {
        var array = input
        guard array.count > 1 else { return array }
        for i in stride(from: array.count - 1, to: 0, by: -1) {
            let j = rng.nextInt(upperBound: i + 1)
            array.swapAt(i, j)
        }
        return array
    }

    private func countHazards(around spot: GridSpot, in grid: [[VaultCell]], cols: Int, rows: Int) -> Int {
        var count = 0
        for dc in -1...1 {
            for dr in -1...1 {
                if dc == 0 && dr == 0 { continue }
                let c = spot.column + dc
                let r = spot.row + dr
                guard c >= 0, c < cols, r >= 0, r < rows else { continue }
                if grid[c][r].tile.isHazard { count += 1 }
            }
        }
        return count
    }
}
