import SwiftUI
import SocialConnect

struct ContentView: View {
    @State private var screen: Screen = .suggestions

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $screen) {
                Text("App").tag(Screen.suggestions)
                Text("Benchmark").tag(Screen.benchmark)
            }
            .pickerStyle(.segmented)
            .padding(16)
            .background(Color(white: 0.9))
            ZStack {
                switch screen {
                case .suggestions: PhoneFrame { SuggestionsScreen() }
                case .benchmark: PhoneFrame { BenchmarkScreen() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(white: 0.9))
        }
        .frame(width: 460, height: 860)
    }

    private enum Screen { case suggestions, benchmark }
}

/// Mirrors the host app's own suggestion UI pattern exactly: a check-in place picker ("Bạn đang
/// ở đâu?") with a "Suggested for you" row of `CompactPlaceRow`-style cards, each followed by a
/// one-line reason summary and a dismiss action — and a "People you may know" list below it. No
/// numeric score is ever shown to the user in that app, so none is shown here either; only the
/// ranking order and the reason text come from `SuggestionEngine`.
private struct SuggestionsScreen: View {
    @State private var venueResult = SuggestionResult.empty
    @State private var personResult = SuggestionResult.empty
    @State private var dismissedVenues: Set<SuggestionID> = []
    @State private var dismissedPeople: Set<SuggestionID> = []

    private let engine = SuggestionEngine()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Bạn đang ở đâu?").font(Theme.title(20)).foregroundStyle(Theme.ink)
                    .padding(.top, 4)

                HStack(spacing: 6) {
                    Image(systemName: "sparkles").font(.system(size: 13)).foregroundStyle(Theme.accentInk)
                    Text("Suggested for you").font(Theme.text(15, weight: .semibold)).foregroundStyle(Theme.ink)
                }.padding(.top, 6)

                ForEach(venueResult.suggestions.filter { !dismissedVenues.contains($0.id) }, id: \.id) { s in
                    VStack(alignment: .leading, spacing: 4) {
                        VenueRow(venue: MockData.venue(for: s.id))
                        HStack(spacing: 8) {
                            Text(MockData.summary(s.reasons))
                                .font(Theme.text(12)).foregroundStyle(Theme.muted)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                            Button("Bỏ qua") { withAnimation { dismissedVenues.insert(s.id) } }
                                .font(Theme.text(12, weight: .semibold))
                                .buttonStyle(.plain).foregroundStyle(Theme.accentInk)
                        }.padding(.horizontal, 14)
                    }
                }

                Text("Tất cả địa điểm").font(Theme.text(15, weight: .semibold)).foregroundStyle(Theme.ink)
                    .padding(.top, 10)
                ForEach(MockData.venues.filter { venue in !venueResult.suggestions.contains { $0.id == venue.id } }, id: \.id) { venue in
                    VenueRow(venue: venue)
                }

                HStack(spacing: 6) {
                    Image(systemName: "person.2.fill").font(.system(size: 14)).foregroundStyle(Theme.accentInk)
                    Text("Có thể bạn quen").font(Theme.title(18))
                }.padding(.top, 18).accessibilityAddTraits(.isHeader)

                ForEach(personResult.suggestions.filter { !dismissedPeople.contains($0.id) }, id: \.id) { s in
                    PersonRow(name: MockData.personName(for: s.id), summary: MockData.summary(s.reasons)) {
                        withAnimation { dismissedPeople.insert(s.id) }
                    }
                }

                Text("Powered by SocialConnect — social-connect-lib")
                    .font(Theme.text(10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .task { refresh() }
    }

    private func refresh() {
        let now = Date()
        let context = VenueContext(coordinate: MockData.userCoordinate, timeZone: .current)
        venueResult = engine.suggestVenues(context: context, candidates: MockData.venueCandidates,
                                           history: MockData.visitHistory(now: now), limit: 3)
        personResult = engine.suggestPeople(candidates: MockData.personCandidates(now: now),
                                            excluding: MockData.exclusions, limit: 3)
    }
}

/// Matches the host app's `CompactPlaceRow`: a thumbnail, name, neighborhood, category label and
/// a trailing chevron, on a raised card.
private struct VenueRow: View {
    let venue: MockData.DisplayVenue?

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: venue?.tint ?? [Theme.raised, Theme.raised],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 64, height: 64)
                .overlay {
                    Image(systemName: venue?.symbol ?? "mappin")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(venue?.name ?? "—").font(Theme.title(15)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(venue?.neighborhood ?? "").font(Theme.text(12)).foregroundStyle(Theme.muted).lineLimit(1)
                Text(venue?.category ?? "").font(Theme.text(10, weight: .semibold)).foregroundStyle(Theme.accentInk)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
        .padding(13)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Matches the host app's friend-suggestion row: an initials avatar, name, one-line reason
/// summary, a chevron to view the profile, and a separate dismiss button.
private struct PersonRow: View {
    let name: String
    let summary: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(Theme.raised).frame(width: 44, height: 44)
                .overlay(Text(String(name.prefix(1))).font(Theme.title(16)).foregroundStyle(Theme.accentInk))
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(Theme.title(15)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(summary).font(Theme.text(12)).foregroundStyle(Theme.muted).lineLimit(2)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.system(size: 13)).foregroundStyle(Theme.muted)
            Button { onDismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 13)).foregroundStyle(Theme.muted)
            }.buttonStyle(.plain)
        }
    }
}

#Preview {
    ContentView()
}
