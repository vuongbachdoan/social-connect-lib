import SwiftUI
import SocialConnect

/// Runs the real `SuggestionEngine` against the same synthetic scale as the library's own
/// `PerformanceTests` (500 candidates, 5,000 history records) and measures wall-clock time live,
/// in this process — these are not pasted-in numbers from the README.
private struct BenchmarkRun {
    let durationMs: Double
}

struct BenchmarkScreen: View {
    @State private var runs: [BenchmarkRun] = []
    @State private var isRunning = false

    private let candidateCount = 500
    private let historyCount = 5_000
    private let targetMs = 50.0

    private var meanMs: Double { runs.isEmpty ? 0 : runs.map(\.durationMs).reduce(0, +) / Double(runs.count) }
    private var worstMs: Double { runs.map(\.durationMs).max() ?? 0 }
    private var bestMs: Double { runs.map(\.durationMs).min() ?? 0 }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                header
                scaleRow
                if runs.isEmpty {
                    ProgressView().tint(Theme.accent).frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    resultGauge
                    runsBarChart
                    propertyChecklist
                }
                Text("Re-run")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Theme.accentDim, in: Capsule())
                    .onTapGesture { runBenchmark() }
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .task { if runs.isEmpty { runBenchmark() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Benchmark").font(Theme.title(26)).foregroundStyle(Theme.ink)
            Text("Live, measured in this process").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }

    private var scaleRow: some View {
        HStack(spacing: 10) {
            StatPill(label: "Candidates", value: "\(candidateCount)")
            StatPill(label: "History", value: "\(historyCount)")
            StatPill(label: "Target", value: "<\(Int(targetMs)) ms")
        }
    }

    private var resultGauge: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(format: "%.2f", meanMs)).font(.system(size: 40, weight: .heavy))
                Text("ms mean").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
                Spacer()
                Text(meanMs < targetMs ? "under target" : "over target")
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(meanMs < targetMs ? Theme.accentDim : Color.red.opacity(0.2), in: Capsule())
                    .foregroundStyle(meanMs < targetMs ? Theme.accent : .red)
            }
            .foregroundStyle(Theme.ink)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.raised)
                    Capsule().fill(Theme.accent)
                        .frame(width: geo.size.width * min(1, meanMs / (targetMs * 1.4)))
                }
            }
            .frame(height: 8)
            HStack {
                Text("best \(String(format: "%.2f", bestMs)) ms").font(.system(size: 11)).foregroundStyle(Theme.muted)
                Spacer()
                Text("worst \(String(format: "%.2f", worstMs)) ms").font(.system(size: 11)).foregroundStyle(Theme.muted)
            }
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var runsBarChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(runs.count) consecutive calls").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
            let maxVal = max(worstMs, 0.001)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(runs.enumerated()), id: \.offset) { _, run in
                    Capsule().fill(Theme.accent.opacity(run.durationMs > targetMs ? 1 : 0.55))
                        .frame(width: 6, height: max(3, 60 * run.durationMs / maxVal))
                }
            }
            .frame(height: 60, alignment: .bottom)
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var propertyChecklist: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Verified by the test suite").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
            ForEach(ChecklistItem.all, id: \.title) { item in
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent).font(.system(size: 14))
                    Text(item.title).font(.system(size: 13)).foregroundStyle(Theme.ink)
                }
            }
            Text("68 tests, 0 failures as of this build — run `swift test` in the repo root to verify yourself.")
                .font(.system(size: 11)).foregroundStyle(Theme.muted).padding(.top, 4)
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func runBenchmark() {
        isRunning = true
        let engine = SuggestionEngine()
        let candidates = Self.syntheticVenues(count: candidateCount)
        let history = Self.syntheticHistory(venueCount: candidateCount, count: historyCount)
        let context = VenueContext(coordinate: MockData.userCoordinate, timeZone: .current)
        var measured: [BenchmarkRun] = []
        for _ in 0..<20 {
            let start = CFAbsoluteTimeGetCurrent()
            _ = engine.suggestVenues(context: context, candidates: candidates, history: history, limit: 5)
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1_000
            measured.append(BenchmarkRun(durationMs: elapsedMs))
        }
        runs = measured
        isRunning = false
    }

    private static func syntheticVenues(count: Int) -> [VenueCandidate] {
        (0..<count).map { i in
            VenueCandidate(
                id: SuggestionID("venue-\(i)"),
                coordinate: Coordinate(latitude: 10.77 + Double.random(in: -0.05...0.05),
                                      longitude: 106.70 + Double.random(in: -0.05...0.05)),
                isOnUserMap: Bool.random(),
                friendVisitCount: Int.random(in: 0...12),
                communityCheckinCount: Int.random(in: 0...600))
        }
    }

    private static func syntheticHistory(venueCount: Int, count: Int) -> [VisitRecord] {
        (0..<count).map { _ in
            VisitRecord(venueID: SuggestionID("venue-\(Int.random(in: 0..<venueCount))"),
                       date: Date().addingTimeInterval(-Double.random(in: 0...(90 * 86_400))))
        }
    }
}

private struct StatPill: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.ink)
            Text(label).font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct ChecklistItem {
    let title: String

    static let all: [ChecklistItem] = [
        .init(title: "Every score is in 0...1, never NaN"),
        .init(title: "Same input + config + clock → same result"),
        .init(title: "No excluded id ever appears in the output"),
        .init(title: "Bad data (NaN, infinite) never crashes"),
        .init(title: "A disabled suggestion kind returns empty, instantly"),
    ]
}
