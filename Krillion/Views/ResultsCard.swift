//
//  ResultsCard.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI
import Charts

struct ResultsCard: View {
    let score: Int
    let summary: CompleteResponse

    /// ASSUMPTION: dist is N equal buckets over 0...Depth.maxScore.
    private var yourBucket: Int {
        min(score * summary.dist.count / Depth.maxScore, summary.dist.count - 1)
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("\(score)").font(.system(size: 44, weight: .bold)).monospacedDigit()
            Text("Better than \(summary.betterThan)% of \(summary.sample.formatted()) players")
                .font(.subheadline)
                .multilineTextAlignment(.center)

            Chart {
                ForEach(Array(summary.dist.enumerated()), id: \.offset) { i, count in
                    BarMark(x: .value("Score", i), y: .value("Players", count))
                        .foregroundStyle(i == yourBucket ? Color.orange : Color.cyan.opacity(0.5))
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 120)

            Text("You're in the orange bar")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}
