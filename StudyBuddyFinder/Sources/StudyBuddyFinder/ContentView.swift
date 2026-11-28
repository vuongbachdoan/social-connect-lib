import SwiftUI
import SocialConnect

struct ContentView: View {
    @State private var spotResult = SuggestionResult.empty
    @State private var classmateResult = SuggestionResult.empty

    private let engine = SuggestionEngine()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                SuggestionSection(
                    title: "Good spots to study right now",
                    result: spotResult,
                    displayName: MockData.spotName(for:)
                )
                SuggestionSection(
                    title: "Classmates you might want to study with",
                    result: classmateResult,
                    displayName: MockData.classmateName(for:)
                )
                footnote
            }
            .padding(28)
        }
        .frame(minWidth: 460, minHeight: 560)
        .tint(.orange)
        .task { refresh() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("StudyBuddyFinder").font(.largeTitle.bold())
            Text("A campus study-spot finder — a different app from CheckInDemo, built on the exact same SuggestionEngine from social-connect-lib. \"Venues\" become study spots, \"visits\" become study sessions, \"mutual friends\" become mutual classes.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var footnote: some View {
        Text("Every spot and classmate above is synthetic demo data (see MockData.swift). No code in SocialConnect itself changed to support this different domain.")
            .font(.caption)
            .foregroundStyle(.tertiary)
    }

    private func refresh() {
        let now = Date()
        let context = VenueContext(coordinate: MockData.campusCoordinate, timeZone: .current)
        spotResult = engine.suggestVenues(
            context: context,
            candidates: MockData.spotCandidates,
            history: MockData.studyHistory(now: now),
            limit: 5)
        classmateResult = engine.suggestPeople(
            candidates: MockData.classmateCandidates(now: now),
            excluding: MockData.exclusions,
            limit: 10)
    }
}

private struct SuggestionSection: View {
    let title: String
    let result: SuggestionResult
    let displayName: (SuggestionID) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title2.bold())
            if result.suggestions.isEmpty {
                Text("No suggestions.").foregroundStyle(.secondary)
            } else {
                ForEach(Array(result.suggestions.enumerated()), id: \.element.id) { index, suggestion in
                    SuggestionRow(rank: index + 1, name: displayName(suggestion.id), suggestion: suggestion)
                }
            }
            if result.skippedInvalidCount > 0 {
                Text("\(result.skippedInvalidCount) candidate(s) skipped as invalid.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct SuggestionRow: View {
    let rank: Int
    let name: String
    let suggestion: Suggestion

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(rank)").font(.headline).monospacedDigit()
                .frame(width: 20, alignment: .trailing).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(name).font(.headline)
                    Spacer()
                    Text(String(format: "%.0f%%", suggestion.score * 100))
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                ScoreBar(score: suggestion.score)
                HStack(spacing: 6) {
                    ForEach(suggestion.reasons, id: \.reason) { detail in
                        Text(MockData.reasonLabel(detail.reason, count: detail.count))
                            .font(.caption).padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.quaternary, in: Capsule())
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ScoreBar: View {
    let score: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(.tint)
                    .frame(width: geometry.size.width * max(0, min(1, score)))
            }
        }
        .frame(height: 6)
    }
}

#Preview {
    ContentView()
}
