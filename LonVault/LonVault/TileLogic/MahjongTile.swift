//
//  MahjongTile.swift
//  LonVault
//
//  The vocabulary of the dungeon. Every face-down square in Coral Hall is
//  one of these mahjong faces. The suit decides what the explorer finds
//  when the tile is turned over.
//

import Foundation

/// The five families of tiles that can hide in the dungeon floor.
enum TileSuit {
    case character   // 萬 — resource, pays gold
    case bamboo      // 條 — a dragon key
    case dot         // 筒 — a trap, costs hearts
    case wind        // 風 — an event tile
    case dragon      // 龍 — rare, triggers a special event
}

/// One mahjong face. `value` only carries meaning for character / wind tiles;
/// the others ignore it.
struct MahjongTile {
    let suit: TileSuit
    let value: Int

    /// Gold paid by a character tile: face value times ten.
    var goldReward: Int {
        suit == .character ? value * 10 : 0
    }

    /// True for tiles that subtract a heart when revealed.
    var isHazard: Bool {
        suit == .dot
    }

    /// Unicode glyph drawn on the face when the tile is turned up.
    var glyph: String {
        switch suit {
        case .character: return MahjongTile.characterGlyphs[clampedIndex(1...9)]
        case .bamboo:    return "🀐"          // a single bamboo, read as a key
        case .dot:       return "🀙"          // a single circle, read as a trap
        case .wind:      return MahjongTile.windGlyphs[clampedIndex(0...3)]
        case .dragon:    return "🀄"          // red dragon, the rare face
        }
    }

    /// Short caption shown beneath the glyph so the meaning reads clearly.
    var caption: String {
        switch suit {
        case .character: return "\(value) Wan"
        case .bamboo:    return "Key"
        case .dot:       return "Trap"
        case .wind:      return MahjongTile.windNames[clampedIndex(0...3)]
        case .dragon:    return "Dragon"
        }
    }

    private func clampedIndex(_ range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound) - range.lowerBound
    }

    // 1万..9万
    private static let characterGlyphs = [
        "🀇", "🀈", "🀉", "🀊", "🀋", "🀌", "🀍", "🀎", "🀏"
    ]
    // East / South / West / North
    private static let windGlyphs = ["🀀", "🀁", "🀂", "🀃"]
    private static let windNames  = ["East Wind", "South Wind", "West Wind", "North Wind"]

    /// Back of every tile before it is revealed.
    static let backGlyph = "🀫"
}
