//
//  DepthGauge.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

// MARK: - Depth gauge (fishing lines)

/// One fishing line per prompt. Each answer drops a hook to its own depth:
/// a deep cut sinks far, an obvious answer barely leaves the surface.
struct DepthGauge: View {
    let scores: [Int]
    let tiers: [String?]
    let slots: Int

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(LinearGradient(
                        colors: [Depth.color(at: 0), Depth.color(at: 0.5), Depth.color(at: 1)],
                        startPoint: .top, endPoint: .bottom))

                // Faint depth rulers at 25 / 50 / 75%.
                ForEach([0.25, 0.5, 0.75], id: \.self) { f in
                    Rectangle()
                        .fill(.white.opacity(0.08))
                        .frame(height: 1)
                        .offset(y: 14 + CGFloat(f) * (geo.size.height - 28))
                }

                HStack(spacing: 0) {
                    ForEach(0..<slots, id: \.self) { i in
                        Group {
                            if i < scores.count {
                                FishingLine(
                                    fraction: Depth.answerFraction(scores[i]),
                                    color: TierStyle.color(tiers[i]),
                                    height: geo.size.height)
                            } else {
                                Color.clear
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                if let last = scores.last, let tier = tiers.last {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("+\(last)").font(.title3.bold()).monospacedDigit()
                        Text(tier == "timeout" ? "Time's up" : (tier ?? "").capitalized)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(10)
                }
            }
        }
    }
}

/// Line + hook that drops from the surface when it first appears (a new answer, or app launch).
struct FishingLine: View {
    let fraction: Double
    let color: Color
    let height: CGFloat

    @State private var progress: CGFloat = 0

    var body: some View {
        let y = 14 + CGFloat(fraction) * (height - 28) * progress

        ZStack(alignment: .top) {
            Rectangle()
                .fill(.white.opacity(0.45))
                .frame(width: 1.5, height: y)
            Circle()
                .fill(color)
                .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 1.5))
                .frame(width: 16, height: 16)
                .offset(y: y - 8)
        }
        .frame(height: height, alignment: .top)
        .onAppear {
            withAnimation(.spring(response: 1.3, dampingFraction: 0.65)) { progress = 1 }
        }
    }
}
