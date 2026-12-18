import SwiftUI

struct AccountView: View {
    @Environment(AccountStore.self) private var account

    var body: some View {
        VStack(spacing: 20) {
            if let user = account.user {
                ProfileCard(user: user)
                StravaCard(connected: user.stravaConnected)
                AccountActionsCard()
            } else {
                SignInCard()
            }
        }
        .page(tint: Theme.ice)
        .animation(.smooth, value: account.isSignedIn)
    }
}

private struct SignInCard: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.cloud) private var cloud

    @State private var creating = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Wordmark(text: "YOUR ACCOUNT")
            HeroTitle(plain: creating ? "Join the" : "Welcome", accent: creating ? "chase" : "back", size: 34)
            Text("An account saves your goal and run history, and lets you link Strava and a music service.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)

            Picker("Mode", selection: $creating) {
                Text("Sign in").tag(false)
                Text("Create account").tag(true)
            }
            .pickerStyle(.segmented)

            if creating {
                TextField("Name", text: $name)
                    .textContentType(.name)
                    .modifier(InputField())
            }
            TextField("Email", text: $email)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .modifier(InputField())
            SecureField(creating ? "Password (8 or more characters)" : "Password", text: $password)
                .textContentType(creating ? .newPassword : .password)
                .modifier(InputField())

            if let error = account.errorMessage {
                Label(error, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.orange)
            }
            GlowButton(title: creating ? "Create account" : "Sign in", isBusy: account.isWorking, action: submit)
        }
        .card()
        .onChange(of: creating) { account.errorMessage = nil }
    }

    private func submit() {
        Task {
            let signedIn = creating
                ? await account.register(email: email, password: password, name: name)
                : await account.signIn(email: email, password: password)
            if signedIn { await cloud?.pullEverything() }
        }
    }
}

private struct ProfileCard: View {
    let user: User
    @Environment(AccountStore.self) private var account
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Text(String((user.name.isEmpty ? user.email : user.name).prefix(1)).uppercased())
                    .font(.system(size: 30, design: .serif))
                    .frame(width: 64, height: 64)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Theme.accent, lineWidth: 2))
                VStack(alignment: .leading, spacing: 2) {
                    HeroTitle(plain: "Hello,", accent: user.name.isEmpty ? "runner" : user.name, size: 28)
                    Text(user.email).font(.caption).foregroundStyle(Theme.muted)
                }
            }

            LabeledField(label: "Name") {
                TextField("Your name", text: $name)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .onSubmit { save(ProfileUpdate(name: name)) }
                    .modifier(InputField())
            }
            LabeledField(label: "Preferred unit") {
                Picker("Preferred unit", selection: Binding(get: { user.preferredUnit },
                                                            set: { save(ProfileUpdate(preferredUnit: $0)) })) {
                    ForEach(DistanceUnit.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            LabeledField(label: "Music service for playlists") {
                Picker("Music service", selection: Binding(get: { user.musicProvider },
                                                           set: { save(ProfileUpdate(musicProvider: $0)) })) {
                    if user.musicProvider == nil { Text("Choose").tag(MusicProvider?.none) }
                    ForEach(MusicProvider.allCases) { Text($0.label).tag(MusicProvider?.some($0)) }
                }
                .pickerStyle(.segmented)
            }
            if let error = account.errorMessage {
                Label(error, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.orange)
            }
        }
        .card()
        .onAppear { name = user.name }
    }

    private func save(_ changes: ProfileUpdate) {
        Task { await account.update(changes) }
    }
}

private struct LabeledField<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline).foregroundStyle(Theme.muted)
            content
        }
    }
}

private struct StravaCard: View {
    let connected: Bool
    @Environment(\.cloud) private var cloud
    @State private var isWorking = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconBadge(symbol: "arrow.triangle.2.circlepath",
                          gradient: LinearGradient(colors: [.orange, Theme.red], startPoint: .top, endPoint: .bottom))
                HeroTitle(plain: "Strava", accent: connected ? "linked" : "", size: 26)
            }
            Text(connected
                 ? "Your Strava runs are added to your run history. Import again to fetch new ones."
                 : "Link Strava to bring your recorded runs into your history. Chasing Paces only reads your activities; it never posts.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            if let message {
                Text(message).font(.subheadline)
            }
            if connected {
                GlowButton(title: "Import runs", symbol: "arrow.down.circle", isBusy: isWorking) {
                    run { await cloud?.importFromStrava() }
                }
                Button("Unlink Strava", role: .destructive) {
                    Task {
                        await cloud?.unlinkStrava()
                        message = nil
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                GlowButton(title: "Link Strava", symbol: "link", isBusy: isWorking) {
                    run { await cloud?.linkStrava() }
                }
            }
        }
        .card()
    }

    private func run(_ action: @escaping () async -> CloudSync.StravaOutcome?) {
        Task {
            isWorking = true
            defer { isWorking = false }
            switch await action() {
            case .connected(let imported): message = imported == 1 ? "Imported 1 run." : "Imported \(imported) runs."
            case .denied: message = "Strava access wasn't granted. Activity access is needed to import runs."
            case .failed(let reason): message = reason
            case .cancelled, nil: message = nil
            }
        }
    }
}

private struct AccountActionsCard: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.cloud) private var cloud
    @State private var confirmingDelete = false

    var body: some View {
        VStack(spacing: 14) {
            Button("Sign out") {
                Task {
                    await account.signOut()
                    cloud?.signedOut()
                }
            }
            .frame(maxWidth: .infinity)
            Divider().overlay(Theme.border)
            Button("Delete account", role: .destructive) { confirmingDelete = true }
                .frame(maxWidth: .infinity)
        }
        .card()
        .confirmationDialog("Delete your account?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete account and all saved data", role: .destructive) {
                Task {
                    if await account.deleteAccount() { cloud?.signedOut() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes your profile, goal, run history and Strava link from the server.")
        }
    }
}
