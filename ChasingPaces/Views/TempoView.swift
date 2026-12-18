import SwiftUI

struct TempoView: View {
    @Environment(GoalStore.self) private var store

    var body: some View {
        Group {
            if let goal = store.goal {
                let race = TempoCalculator.suggestion(paceSecondsPerKm: goal.paceSeconds(per: .km))
                VStack(spacing: 20) {
                    TempoHero(goal: goal, tempo: race)
                    PlaylistsCard(bpm: race.bpm)
                    ZoneTemposCard(goal: goal)
                    Text("Tempos are estimated from typical step cadence at each pace. Your own cadence depends on height and stride, so adjust a few BPM either way until the beat lands on your footstrike.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                NeedsGoalCard()
            }
        }
        .page()
    }
}

private struct TempoHero: View {
    let goal: RaceGoal
    let tempo: TempoSuggestion

    var body: some View {
        VStack(spacing: 12) {
            Wordmark(text: "RACE PACE TEMPO")
            ZStack {
                PulseRings(bpm: tempo.bpm)
                VStack(spacing: -4) {
                    Text("\(tempo.bpm)")
                        .font(.system(size: 64, weight: .regular, design: .serif))
                        .monospacedDigit()
                    Text("bpm").font(.system(size: 18, design: .serif)).italic().foregroundStyle(Theme.muted)
                }
            }
            .frame(height: 250)
            BeatBars(bpm: tempo.bpm).frame(height: 44)
            Text("Look for songs between \(tempo.range.lowerBound) and \(tempo.range.upperBound) BPM to match \(Format.pace(goal.targetPace)) /\(goal.unit.short). Songs around \(tempo.halfTime) BPM also work: one beat every other step.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

private struct ZoneTemposCard: View {
    let goal: RaceGoal

    var body: some View {
        let perKm = 1000 / goal.unit.meters
        VStack(alignment: .leading, spacing: 14) {
            HeroTitle(plain: "Training", accent: "tempos", size: 26)
            ForEach(TrainingZone.zones(for: goal)) { zone in
                let tempo = TempoCalculator.suggestion(paceSecondsPerKm: (zone.minPace + zone.maxPace) / 2 * perKm)
                HStack {
                    IconBadge(symbol: zone.kind.symbol, gradient: zone.kind.gradient)
                    VStack(alignment: .leading) {
                        Text(zone.name)
                        Text("\(Format.pace(zone.minPace)) - \(Format.pace(zone.maxPace)) /\(goal.unit.short)")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Text("\(tempo.range.lowerBound)-\(tempo.range.upperBound)")
                        .font(.title3.bold())
                        .monospacedDigit()
                    Text("BPM").font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
        .card()
    }
}

private struct PlaylistsCard: View {
    let bpm: Int
    @Environment(AccountStore.self) private var account
    @Environment(\.openURL) private var openURL
    @AppStorage("selectedTab") private var selectedTab = "goal"

    @State private var playlists: [Playlist] = []
    @State private var message: String?
    @State private var isLoading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HeroTitle(plain: "Playlists at", accent: "\(bpm)", size: 26)
            content
        }
        .card()
        // Reload when the tempo, the account or the chosen service changes.
        .task(id: "\(bpm)-\(account.user?.id ?? "")-\(account.user?.musicProvider?.rawValue ?? "")") {
            await load()
        }
    }

    @ViewBuilder
    private var content: some View {
        if !account.isSignedIn {
            Text("Sign in to get playlists from Spotify or Apple Music that match this tempo.")
                .font(.subheadline).foregroundStyle(Theme.muted)
            Button("Sign in or create an account") { selectedTab = "you" }
        } else if account.user?.musicProvider == nil {
            Text("Which music service do you use?").font(.subheadline).foregroundStyle(Theme.muted)
            HStack {
                ForEach(MusicProvider.allCases) { provider in
                    Button(provider.label) {
                        Task { await account.update(ProfileUpdate(musicProvider: provider)) }
                    }
                    .buttonStyle(.bordered)
                }
            }
        } else if isLoading {
            ProgressView().frame(maxWidth: .infinity)
        } else if let message {
            Text(message).font(.subheadline).foregroundStyle(Theme.muted)
        } else {
            ForEach(playlists) { playlist in
                Button {
                    if let url = URL(string: playlist.url) { openURL(url) }
                } label: {
                    PlaylistRow(playlist: playlist)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func load() async {
        guard let provider = account.user?.musicProvider else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            // Apple Music catalogues differ by country, so ask for the runner's own.
            let storefront = Locale.current.region?.identifier.lowercased() ?? "gb"
            let response: PlaylistsResponse = try await account.api.get(
                "api/music/playlists", query: ["bpm": "\(bpm)", "storefront": storefront])
            playlists = response.playlists
            message = playlists.isEmpty ? "No playlists found at this tempo on \(provider.label)." : nil
        } catch let error as APIError where error.code == "provider_not_configured" {
            message = "\(provider.label) isn't available yet. Try the other service on the You tab."
        } catch {
            message = error.localizedDescription
        }
    }
}

private struct PlaylistRow: View {
    let playlist: Playlist

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: playlist.imageUrl.flatMap(URL.init(string:))) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Theme.field.overlay(Image(systemName: "music.note").foregroundStyle(Theme.muted))
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.name).lineLimit(1)
                Text(playlist.owner ?? playlist.provider.label)
                    .font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer()
            Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(Theme.muted)
        }
        .contentShape(Rectangle())
    }
}
