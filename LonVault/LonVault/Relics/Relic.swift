//
//  Relic.swift
//  LonVault
//
//  Relics are found inside chests and the Dragon Vault. Each one bends the
//  rules of the current expedition. They are spent per-run, but the act of
//  collecting them feeds meta progression.
//

import Foundation

/// Every relic the explorer can pull out of a chest in Coral Hall.
/// Ten kinds, per the MVP spec.
enum Relic: String, CaseIterable, Codable {
    case pearlCompass    = "Pearl Compass"
    case goldenScale     = "Golden Scale"
    case dragonEye       = "Dragon Eye"
    case luckyKoi        = "Lucky Koi"
    case tideCharm       = "Tide Charm"
    case coralCrown      = "Coral Crown"
    case abyssalLantern  = "Abyssal Lantern"
    case serpentBangle   = "Serpent Bangle"
    case mooncellMirror  = "Moon Pearl"
    case stormConch      = "Storm Conch"

    var icon: String {
        switch self {
        case .pearlCompass:   return "🧭"
        case .goldenScale:    return "🛡️"
        case .dragonEye:      return "👁️"
        case .luckyKoi:       return "🎏"
        case .tideCharm:      return "🪬"
        case .coralCrown:     return "👑"
        case .abyssalLantern: return "🏮"
        case .serpentBangle:  return "💍"
        case .mooncellMirror: return "🌙"
        case .stormConch:     return "🐚"
        }
    }

    /// One-line description shown when the relic is awarded.
    var blurb: String {
        switch self {
        case .pearlCompass:   return "Reveals nearby chests on the floor."
        case .goldenScale:    return "Traps deal one less heart of damage."
        case .dragonEye:      return "Exposes the hidden Dragon Vault sooner."
        case .luckyKoi:       return "Gold rewards increase by 20%."
        case .tideCharm:      return "Raises maximum hearts by one."
        case .coralCrown:     return "Heals one heart the moment it is found."
        case .abyssalLantern: return "Lights up the surrounding squares."
        case .serpentBangle:  return "First trap each run is shrugged off."
        case .mooncellMirror: return "Wind events lean toward fortune."
        case .stormConch:     return "Doubles gold from the very next tile."
        }
    }
}
