//
//  TierBadge.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

// MARK: - Tier icon

/// Loads the tier icon from the site at runtime (not bundled). Falls back to a colored dot.
/// ASSUMPTION: icons live at /tiers/<tier>.png; only krillion.png has been confirmed.
struct TierBadge: View {
    let tier: String?

    var body: some View {
        if let tier, tier != "timeout", let url = URL(string: "https://krillion.io/tiers/\(tier).png") {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit()
                default: Circle().fill(TierStyle.color(tier))
                }
            }
            .frame(width: 28, height: 28)
        } else {
            Circle().fill(TierStyle.color(tier)).frame(width: 28, height: 28)
        }
    }
}
