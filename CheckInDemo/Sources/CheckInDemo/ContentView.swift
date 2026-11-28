import SwiftUI
import SocialConnect

struct ContentView: View {
    @State private var venueResult = SuggestionResult.empty
    @State private var personResult = SuggestionResult.empty

    private let engine = SuggestionEngine()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                SuggestionSection(
                    title: "Where to check in",
                    result: venueResult,
                    displayName: MockData.venueName(for:)
                )
                SuggestionSection(
                    title: "People you may know",
                    result: personResult,
                    displayName: MockData.personName(for:)
                )
                footnote
            }
            .padding(28)
        }
        .frame(minWidth: 460, minHeight: 560)
        .task { refresh() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CheckInDemo").font(.largeTitle.bold())
            Text("A social check-in screen, ranked entirely by SocialConnect — the suggestion engine from social-connect-lib, used with no modification.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var footnote: some View {
        Text("Every venue and person above is synthetic demo data (see MockData.swift). The ranking, scores and reasons are real output from SuggestionEngine.suggestVenues(...) and .suggestPeople(...).")
            .font(.caption)
            .foregroundStyle(.tertiary)
    }

    private func refresh() {
        let now = Date()
        let context = VenueContext(coordinate: MockData.userCoordinate, timeZone: .current)
        venueResult = engine.suggestVenues(
            context: context,
            candidates: MockData.venueCandidates,
            history: MockData.visitHistory(now: now),
            limit: 5)
        personResult = engine.suggestPeople(
            candidates: MockData.personCandidates(now: now),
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
