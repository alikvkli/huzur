import VakitKit
import Network
import SwiftUI
import UIKit

struct GreetingsView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var filter = Filter.all
    @State private var favorites: Set<String> = []
    @State private var feed = GreetingPager([])
    @State private var categories: [GreetingsBundle.Category] = []
    @State private var today = CivilDate(AppClock.now, timeZone: GreetingFeed.timeZone)
    @State private var connection = Connection.checking
    @State private var isPreparingFeed = true
    @State private var isRefreshing = false
    @State private var didRefreshFail = false
    @State private var refreshVersion = 0
    @State private var pulledToRefresh = false
    @State private var position: String?
    @State private var visibleIDs: [String] = []
    @State private var isPresented = false
    @State private var autoplayEnabled = UIAccessibility.isVideoAutoplayEnabled
    @State private var manuallyStartedID: String?
    @State private var players = GreetingVideoPool()
    @State private var actions = GreetingFileActions()
    @State private var isZooming = false
    /// Akışı başa almak için artar.
    @State private var generation = 0

    private static let files: GreetingFileStore? = {
        var baseURL = AppRemote.endpoints.configBaseURL
        #if DEBUG
        // Fikstür dosyaları önbellektedir; bu adrese istek gitmez.
        if GreetingsFixture.isEnabled { baseURL = URL(string: "https://fixture.invalid") }
        #endif
        return baseURL.map { GreetingFileStore.caches(downloader: RemoteFileDownloader(baseURL: $0)) }
    }()

    private enum Filter: Equatable {
        case all, category(String), favorites
    }

    private enum Connection: Equatable {
        case checking, offline, online(constrained: Bool)

        var isOnline: Bool {
            if case .online = self { return true }
            return false
        }
    }

    private struct FeedRequest: Equatable {
        let bundle: GreetingsBundle?
        let today: CivilDate
        let filter: Filter
        let favoriteIDs: Set<String>
        let offline: Bool
        let refreshVersion: Int
        let generation: Int
    }

    private struct PlaybackRequest: Equatable {
        let current: Greeting?
        let upcoming: Greeting?
        let online: Bool
    }

    private var current: Greeting? {
        guard let visible = visibleIDs.first else { return nil }
        return feed.items.first { $0.id == visible }
    }

    private var upcoming: ArraySlice<Greeting> {
        guard let anchor = position ?? current?.id else { return [] }
        return feed.upcoming(after: anchor).prefix(3)
    }

    /// Düşük Veri Modu otomatik oynatmayı kapatmaz; yalnızca önden indirmeyi kapatır (TB-FR-073).
    private var allowsAutoplay: Bool {
        autoplayEnabled && connection != .checking
    }

    private var allowsPreload: Bool {
        if case .online(constrained: false) = connection { return allowsAutoplay }
        return false
    }

    private var playbackRequest: PlaybackRequest {
        guard isPresented, scenePhase == .active, connection != .checking else {
            return PlaybackRequest(current: nil, upcoming: nil, online: false)
        }
        let active = current.flatMap {
            $0.isVideo && (allowsAutoplay || manuallyStartedID == $0.id) ? $0 : nil
        }
        let next = allowsPreload ? upcoming.first(where: \.isVideo) : nil
        return PlaybackRequest(current: active, upcoming: next, online: connection.isOnline)
    }

    private var feedRequest: FeedRequest {
        FeedRequest(
            bundle: model.remote.greetings,
            today: today,
            filter: filter,
            favoriteIDs: filter == .favorites ? favorites : [],
            offline: !connection.isOnline,
            refreshVersion: refreshVersion,
            generation: generation
        )
    }

    /// Görünür sayfa, bir öncekisi ve sıradakiler: yalnızca bunlar görsel tutar (TB-NFR-003).
    private var nearbyIDs: Set<String> {
        guard let anchor = position ?? current?.id ?? feed.items.first?.id,
              let index = feed.items.firstIndex(where: { $0.id == anchor })
        else { return [] }
        var ids = Set(feed.upcoming(after: anchor).prefix(3).map(\.id))
        ids.insert(anchor)
        if index > feed.items.startIndex { ids.insert(feed.items[index - 1].id) }
        if let current { ids.insert(current.id) }
        return ids
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                Color(white: 0.07).ignoresSafeArea()
                Group {
                    if connection == .checking || (isPreparingFeed && feed.items.isEmpty) {
                        ProgressView("Yükleniyor…")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if feed.items.isEmpty {
                        emptyState
                    } else {
                        pages(bottomInset: geometry.safeAreaInsets.bottom)
                    }
                }
                .environment(\.colorScheme, .dark)
                .tint(.white)
                .foregroundStyle(.white)

                LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 150)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 10) {
                    categoryMenu
                        .tourTarget(.explore)
                    if connection == .offline, !feed.items.isEmpty {
                        Text("Çevrimdışı. İndirilen tebrikler gösteriliyor.")
                            .font(.caption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.75), in: Capsule())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)

                if isRefreshing && !feed.items.isEmpty {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                        .accessibilityLabel("Keşfet yenileniyor")
                }
            }
            .overlay(alignment: .bottom) {
                actions.feedback
                    .environment(\.colorScheme, .dark)
                    .tint(.white)
                    .foregroundStyle(.white)
            }
        }
        .toolbarColorScheme(.dark, for: .tabBar)
        .onAppear {
            isPresented = true
            today = CivilDate(AppClock.now, timeZone: GreetingFeed.timeZone)
            favorites = GreetingFavoritesStore().load()
            if let bundle = model.remote.greetings {
                favorites = GreetingFavoritesStore().prune(keeping: bundle)
            }
            applyPendingCategory()
        }
        .onChange(of: model.pendingGreetingCategory) { applyPendingCategory() }
        .onDisappear {
            isPresented = false
            manuallyStartedID = nil
            players.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                today = CivilDate(AppClock.now, timeZone: GreetingFeed.timeZone)
            } else {
                players.stop()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = CivilDate(AppClock.now, timeZone: GreetingFeed.timeZone)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.videoAutoplayStatusDidChangeNotification)) { _ in
            autoplayEnabled = UIAccessibility.isVideoAutoplayEnabled
        }
        .onChange(of: model.remote.greetings) { _, bundle in
            if let bundle { favorites = GreetingFavoritesStore().prune(keeping: bundle) }
        }
        .onChange(of: current?.id) { _, id in
            if let id, id != manuallyStartedID { manuallyStartedID = nil }
        }
        .onChange(of: playbackRequest) { _, request in
            players.retain(active: request.current, upcoming: request.upcoming)
        }
        .task { await monitorConnection() }
        .task(id: feedRequest) { [request = feedRequest] in await loadFeed(request) }
        .task(id: playbackRequest) { [request = playbackRequest] in await play(request) }
        .task(id: upcoming.map(\.id)) { await prefetch() }
        .task(id: connection) {
            if connection.isOnline { await prefetch() }
        }
        .modifier(GreetingActionPresentation(actions: actions))
        .replayScreen("/greetings")
    }

    private func pages(bottomInset: CGFloat) -> some View {
        let nearby = nearbyIDs
        return ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(feed.items) { greeting in
                    let isCurrent = greeting.id == current?.id
                    GreetingPage(
                        greeting: greeting,
                        category: categories.first { $0.key == greeting.category }?.name ?? "",
                        files: Self.files,
                        loadsMedia: nearby.contains(greeting.id),
                        online: connection.isOnline,
                        refreshVersion: refreshVersion,
                        bottomInset: bottomInset,
                        isCurrent: isCurrent,
                        isFavorite: favorites.contains(greeting.id),
                        playback: isCurrent ? players.active : nil,
                        canPlayVideo: connection.isOnline,
                        autoplays: allowsAutoplay,
                        isMuted: players.isMuted,
                        setMuted: { players.setMuted($0) },
                        fileActionInProgress: actions.isWorking,
                        toggleFavorite: { toggleFavorite(greeting) },
                        startVideo: { manuallyStartedID = greeting.id },
                        setZooming: { isZooming = $0 },
                        performFileAction: { action in
                            actions.perform(action, greeting: greeting, files: Self.files, online: connection.isOnline)
                        }
                    )
                    .containerRelativeFrame([.horizontal, .vertical])
                    .id(greeting.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $position)
        .scrollDisabled(isZooming)
        .id(generation)
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.6) { visibleIDs = $0 }
        .onChange(of: position) { _, id in
            if let id { feed.loadMoreIfNeeded(visible: id, threshold: 3) }
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top < -64
        } action: { _, pulled in
            if pulled { pulledToRefresh = true }
        }
        .onScrollPhaseChange { _, phase in
            if phase == .interacting {
                pulledToRefresh = false
            } else if phase == .decelerating || phase == .idle, pulledToRefresh {
                pulledToRefresh = false
                Task { await refresh() }
            }
        }
        .ignoresSafeArea()
    }

    private var categoryMenu: some View {
        Menu {
            categoryOption("Tümü", for: .all)
            ForEach(categories) { category in
                categoryOption(category.name, for: .category(category.key))
            }
            Divider()
            categoryOption("Favoriler", for: .favorites)
        } label: {
            HStack(spacing: 7) {
                Text(filterTitle).font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .foregroundStyle(.white)
            .modifier(GreetingGlassCapsule(reduceTransparency: reduceTransparency))
            .environment(\.colorScheme, .dark)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Kategori")
        .accessibilityValue(filterTitle)
        .accessibilityIdentifier("greetings.category")
    }

    private var filterTitle: String {
        switch filter {
        case .all:
            String(localized: "Tümü")
        case .category(let key):
            categories.first { $0.key == key }?.name ?? String(localized: "Tümü")
        case .favorites:
            String(localized: "Favoriler")
        }
    }

    private func categoryOption(_ name: String, for option: Filter) -> some View {
        Button {
            select(option)
        } label: {
            if filter == option {
                Label(name, systemImage: "checkmark")
            } else {
                Text(name)
            }
        }
        .accessibilityAddTraits(filter == option ? .isSelected : [])
    }

    /// Pakette bu filtreye uyan tebrik varken akış boşsa, indirilmedikleri içindir.
    private var hasUndownloadedItems: Bool {
        let selection: GreetingFilter = switch filter {
        case .all: .all
        case .category(let key): .category(key)
        case .favorites: .favorites(favorites)
        }
        return !GreetingFeed(bundle: model.remote.greetings, today: today).items(selection).isEmpty
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            if connection == .offline, model.remote.greetings == nil || hasUndownloadedItems {
                Text("Keşfet yüklenemedi. İnternet bağlantınızı kontrol edin.")
                retryButton
            } else if model.remote.greetings == nil {
                Text("Keşfet yüklenemedi. Biraz sonra tekrar deneyin.")
                retryButton
            } else if filter == .favorites {
                Text("Henüz favori tebriğiniz yok.")
                Button("Keşfet'e göz at") { select(.all) }
            } else if filter != .all {
                Text("Bu kategoride henüz bir içerik yok.")
                Button("Tüm tebrikleri göster") { select(.all) }
            } else if didRefreshFail {
                Text("Keşfet yüklenemedi. Biraz sonra tekrar deneyin.")
                retryButton
            } else {
                Text("Henüz tebrik yok.")
                retryButton
            }
        }
        .multilineTextAlignment(.center)
        .buttonStyle(.bordered)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var retryButton: some View {
        Button {
            Task { await refresh() }
        } label: {
            if isRefreshing { ProgressView().accessibilityLabel("Keşfet yenileniyor") }
            else { Text("Tekrar dene") }
        }
        .disabled(isRefreshing)
    }

    private func select(_ option: Filter) {
        guard filter != option else { return }
        restart(with: option)
    }

    private func restart(with option: Filter) {
        filter = option
        position = nil
        visibleIDs = []
        manuallyStartedID = nil
        isZooming = false
        feed = GreetingPager([])
        isPreparingFeed = true
        generation += 1
    }

    /// Ana sayfa öneri satırından gelen kategori (TB-FR-060). Aynı kategori seçiliyse de akış başa döner.
    private func applyPendingCategory() {
        guard let key = model.pendingGreetingCategory else { return }
        model.pendingGreetingCategory = nil
        restart(with: .category(key))
    }

    private func toggleFavorite(_ greeting: Greeting) {
        favorites = GreetingFavoritesStore().setFavorite(greeting.id, isFavorite: !favorites.contains(greeting.id))
    }

    private func loadFeed(_ request: FeedRequest) async {
        isPreparingFeed = true
        let source = GreetingFeed(bundle: request.bundle, today: request.today)
        categories = source.categories
        let selection: GreetingFilter
        switch request.filter {
        case .all: selection = .all
        case .category(let key):
            guard source.categories.contains(where: { $0.key == key }) || request.bundle == nil else {
                select(.all)
                return
            }
            selection = .category(key)
        case .favorites: selection = .favorites(request.favoriteIDs)
        }
        var items = source.items(selection)
        if request.offline {
            var cached: [Greeting] = []
            if let files = Self.files {
                for item in items {
                    guard !Task.isCancelled else { return }
                    if await files.cachedFile(item.previewFile) != nil {
                        cached.append(item)
                    } else if await files.cachedFile(item.primaryFile) != nil {
                        cached.append(item)
                    }
                }
            }
            items = cached
        }
        guard !Task.isCancelled else { return }

        var updated = GreetingPager(items)
        if let position, let index = items.firstIndex(where: { $0.id == position }) {
            while !updated.items.indices.contains(index), let last = updated.items.last {
                updated.loadMoreIfNeeded(visible: last.id)
            }
        } else if position != nil {
            let oldIndex = feed.items.firstIndex(where: { $0.id == position }) ?? 0
            if !items.isEmpty {
                let index = min(oldIndex, items.count - 1)
                while !updated.items.indices.contains(index), let last = updated.items.last {
                    updated.loadMoreIfNeeded(visible: last.id)
                }
                position = items[index].id
            } else {
                position = nil
            }
        }
        feed = updated
        isPreparingFeed = false
    }

    private func monitorConnection() async {
        #if DEBUG
        // Simülatör, ana makinenin ağını kısıtlı bildirebilir; fikstürde ağ durumu sabittir.
        if GreetingsFixture.isEnabled {
            connection = .online(constrained: GreetingsFixture.isLowData)
            return
        }
        #endif
        let monitor = NWPathMonitor()
        let (paths, continuation) = AsyncStream<Connection>.makeStream(bufferingPolicy: .bufferingNewest(1))
        monitor.pathUpdateHandler = { path in
            continuation.yield(path.status == .satisfied ? .online(constrained: path.isConstrained) : .offline)
        }
        monitor.start(queue: DispatchQueue(label: "com.cloudkit.vakit.app.greetings.network", qos: .utility))
        defer { monitor.cancel() }
        for await path in paths { connection = path }
    }

    private func prefetch() async {
        guard connection.isOnline, !upcoming.isEmpty, let files = Self.files else { return }
        await files.prefetch(upcoming, videoHead: false)
    }

    private func play(_ request: PlaybackRequest) async {
        guard let files = Self.files else { return }
        if let item = request.current {
            let url = await files.cachedFile(item.primaryFile)
            guard !Task.isCancelled else { return }
            if let url {
                players.play(item, url: url)
            } else if request.online {
                players.play(item, url: files.remoteURL(for: item.primaryFile))
            }
        }
        if let item = request.upcoming {
            let url = await files.cachedFile(item.primaryFile) ?? files.remoteURL(for: item.primaryFile)
            guard !Task.isCancelled else { return }
            players.preload(item, url: url)
        }
    }

    private func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        today = CivilDate(AppClock.now, timeZone: GreetingFeed.timeZone)
        let outcome = await AppRemote.bootstrap(onProgress: nil)
        if case .failed = outcome.status {
            didRefreshFail = true
            if !feed.items.isEmpty, connection.isOnline { actions.showRefreshError() }
        } else {
            didRefreshFail = false
            let effective = AppRemote.loadEffective()
            if effective.isReady { await model.applyRemote(effective) }
        }
        refreshVersion += 1
    }
}

struct GreetingGlassCapsule: ViewModifier {
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color(white: 0.18), in: Capsule())
        } else {
            content.glassCapsule()
        }
    }
}
