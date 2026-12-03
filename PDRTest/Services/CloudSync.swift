import Foundation

/// Keeps progress in sync between the learner's devices through iCloud
/// key-value storage (Premium). Without iCloud it silently does nothing.
@MainActor
final class CloudSync {
    static let shared = CloudSync()
    static let enabledKey = "icloudSync"

    private let store = NSUbiquitousKeyValueStore.default
    private let key = "progress.v1"
    private weak var progress: ProgressStore?
    private var lastPush = Date.distantPast
    private var pendingPush: Task<Void, Never>?
    private var observer: NSObjectProtocol?
    var isActive = false

    var userEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    func attach(_ progress: ProgressStore) {
        guard self.progress !== progress else { return }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        self.progress = progress
        progress.onSaved = { [weak self] data in
            Task { @MainActor in self?.push(data) }
        }
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.pull() }
        }
    }

    /// Turns syncing on or off (Premium and the switch in the profile).
    func setActive(_ active: Bool) {
        isActive = active
        guard active else { return }
        store.synchronize()
        pull()
        if let data = progress?.encoded() { push(data, now: true) }
    }

    func pull() {
        guard isActive, let progress, let data = store.data(forKey: key) else { return }
        if progress.merge(data) { AppAnalytics.log("icloud_merge") }
    }

    /// Uploads at most every 20 seconds; the key-value store has its own limits.
    func push(_ data: Data, now: Bool = false) {
        guard isActive, data.count < 900_000 else { return }
        pendingPush?.cancel()
        let wait = now ? 0 : max(0, 20 - Date().timeIntervalSince(lastPush))
        pendingPush = Task { @MainActor [weak self] in
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard let self, !Task.isCancelled else { return }
            self.store.set(self.progress?.encoded() ?? data, forKey: self.key)
            self.store.set(Date().timeIntervalSince1970, forKey: self.key + ".at")
            self.lastPush = Date()
        }
    }
}
