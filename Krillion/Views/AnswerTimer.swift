//
//  AnswerTimer.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

// MARK: - Answer countdown

/// Shrinking bar + seconds left for the current prompt. Turns red in the last 5 seconds.
struct AnswerTimer: View {
    let deadline: Date?

    var body: some View {
        if let deadline {
            TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                let limit = GameViewModel.answerTimeLimit
                let remaining = min(limit, max(0, deadline.timeIntervalSince(ctx.date)))
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(remaining.rounded(.up)))s")
                        .font(.caption.monospacedDigit().bold())
                        .foregroundStyle(remaining <= 5 ? .red : .secondary)
                    ProgressView(value: remaining, total: limit)
                        .tint(remaining <= 5 ? .red : .cyan)
                }
            }
        }
    }
}
