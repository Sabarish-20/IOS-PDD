import SwiftData
import SwiftUI

struct HomeDashboardView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var tabRouter: MainTabRouter
    @Query(sort: \GBMemoryProfile.fullName) private var profiles: [GBMemoryProfile]
    @Query(sort: \GBMemoryItem.memoryDate, order: .reverse) private var memories: [GBMemoryItem]

    private var primaryProfile: GBMemoryProfile? { profiles.first }

    private var memoryOfTheDay: GBMemoryItem? {
        guard !memories.isEmpty else { return nil }
        let dayIndex = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return memories[dayIndex % memories.count]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if let primaryProfile {
                        featured(profile: primaryProfile)
                    } else {
                        noProfileCard
                    }

                    actionGrid

                    memoryOfDay
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color(.systemBackground))
            .navigationBarHidden(true)
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .memoryVault:
                    MemoryVaultView(onAddMemory: { tabRouter.presentAddMemory() })
                }
            }
        }
    }

    private enum HomeRoute: Hashable {
        case memoryVault
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hello \(appState.userDisplayName)")
                .font(.title.weight(.semibold))

            Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var noProfileCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text("No profile yet")
                .font(.headline)
                .foregroundStyle(.primary)

            Button("Create memory profile") {
                appState.phase = .createMemoryProfile
            }
            .buttonStyle(.borderedProminent)
            .tint(GBTheme.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
        )
        .padding(.top, 10)
    }

    private func featured(profile: GBMemoryProfile) -> some View {
        Button {
            tabRouter.selectTab(.chat)
        } label: {
            HStack(spacing: 14) {
                AvatarView(imageData: profile.profilePhotoData, fallbackSymbol: "person.crop.circle.fill")

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(profile.fullName)’s Memory Profile")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text("Relationship: \(profile.relationship.rawValue)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.thinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var actionGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            actionCard(
                title: "Chat",
                subtitle: primaryProfile.map { "Chat with \($0.fullName)" } ?? "Create a profile first",
                symbol: "message.fill",
                tint: .purple
            ) {
                guard primaryProfile != nil else {
                    appState.phase = .createMemoryProfile
                    return
                }
                tabRouter.selectTab(.chat)
            }

            actionCard(
                title: "Voice call",
                subtitle: "Talk and listen",
                symbol: "waveform.circle.fill",
                tint: .pink
            ) {
                guard primaryProfile != nil else {
                    appState.phase = .createMemoryProfile
                    return
                }
                tabRouter.selectTab(.voice)
            }

            actionCard(
                title: "Grief journal",
                subtitle: "Daily reflection",
                symbol: "book.closed.fill",
                tint: .orange
            ) {
                tabRouter.selectTab(.journal)
            }

            NavigationLink(value: HomeRoute.memoryVault) {
                actionCardLabel(
                    title: "Memory vault",
                    subtitle: memories.isEmpty ? "Add your first memory" : "\(memories.count) memories saved",
                    symbol: "photo.on.rectangle.angled",
                    tint: .teal
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func actionCard(
        title: String,
        subtitle: String,
        symbol: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            actionCardLabel(title: title, subtitle: subtitle, symbol: symbol, tint: tint)
        }
        .buttonStyle(.plain)
    }

    private func actionCardLabel(title: String, subtitle: String, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(tint)
                Spacer()
            }

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
        )
    }

    private var memoryOfDay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Memory of the day")
                    .font(.headline)
                Spacer()
                if let item = memoryOfTheDay {
                    Text(item.emotion.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.thinMaterial, in: Capsule())
                }
            }

            Group {
                if let item = memoryOfTheDay {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.caption.isEmpty ? item.type.rawValue : item.caption)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("Shared by \(item.sharedBy) · \(item.memoryDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else if let quote = primaryProfile?.alwaysSaid, !quote.isEmpty {
                    Text("“\(quote)”")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text("“Love is how you stay alive, even after you are gone.”")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .padding(.top, 8)
    }
}

private struct AvatarView: View {
    var imageData: Data?
    var fallbackSymbol: String

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(.secondarySystemBackground))
                .frame(width: 54, height: 54)
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 1))

            if let imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
                    .clipShape(Circle())
            } else {
                Image(systemName: fallbackSymbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    HomeDashboardView()
        .environmentObject(AppState())
        .environmentObject(MainTabRouter())
        .modelContainer(for: [
            GBUser.self,
            GBMemoryProfile.self,
            GBMemoryItem.self,
            GBJournalEntry.self,
            GBCollaborator.self
        ], inMemory: true)
}
