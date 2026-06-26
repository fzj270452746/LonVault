//
//  VaultCell.swift
//  LonVault
//
//  A single square on the 8x10 floor. It owns a mahjong tile plus the
//  optional "furniture" that a square can carry — an ancient chest, or the
//  hidden entrance to the Dragon Vault. The board reads these to decide
//  what happens when the explorer turns the square over.
//

import Foundation

/// Grid coordinate. Column 0..<columns, row 0..<rows.
struct GridSpot: Hashable {
    let column: Int
    let row: Int
}

/// Extra structures that can sit on top of a tile.
enum CellFurniture {
    case none
    case chest          // needs a key to open
    case dragonVault    // the hidden treasure entrance, gated behind progress
}

/// State of a square as the expedition unfolds.
final class VaultCell {
    let spot: GridSpot
    let tile: MahjongTile
    let furniture: CellFurniture

    /// Number of adjacent hazard (dot) tiles — the minesweeper hint,
    /// rendered as dragon marks rather than a digit.
    var nearbyHazards: Int = 0

    /// Has the explorer turned this square face-up yet?
    var isRevealed: Bool = false

    /// A chest, once opened, will not ask for a key again.
    var isOpened: Bool = false

    init(spot: GridSpot, tile: MahjongTile, furniture: CellFurniture) {
        self.spot = spot
        self.tile = tile
        self.furniture = furniture
    }

    /// True while this is a chest still waiting for a key.
    var isSealedChest: Bool {
        furniture == .chest && !isOpened
    }
}
