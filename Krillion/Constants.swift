//
//  Constants.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

// MARK: - Tuning knobs

enum Depth {
    /// ASSUMPTION: total score at which the screen background is fully dark.
    static let maxScore = 700
    /// ASSUMPTION: score that sinks a line all the way to the bottom (observed scores: 10, 30, 60).
    static let maxPerAnswer = 100

    static let surface = (r: 0.20, g: 0.62, b: 0.82)
    static let abyss   = (r: 0.02, g: 0.04, b: 0.08)   // matches the site's #050a14

    /// Overall progress, used for the screen background.
    static func fraction(_ total: Int) -> Double {
        min(Double(total) / Double(maxScore), 1)
    }

    /// How deep one answer sinks: better (rarer) answer = deeper.
    static func answerFraction(_ score: Int) -> Double {
        min(Double(score) / Double(maxPerAnswer), 1)
    }

    static func color(at f: Double) -> Color {
        Color(red: surface.r + (abyss.r - surface.r) * f,
              green: surface.g + (abyss.g - surface.g) * f,
              blue: surface.b + (abyss.b - surface.b) * f)
    }
}

enum TierStyle {
    static func color(_ tier: String?) -> Color {
        switch tier {
        case "plankton": return .gray
        case "schooler": return .blue
        case "rare": return .purple
        case "deepcut": return .indigo
        case "timeout": return .red
        case "krillion": return .orange
        default: return .teal
        }
    }
}
