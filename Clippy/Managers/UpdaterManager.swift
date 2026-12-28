import Foundation
import AppKit
import Combine
import UserNotifications
import Sparkle

// MARK: - UpdaterManager
//
// Thin wrapper around Sparkle's standard controller so SwiftUI views can:
//   • bind to `canCheckForUpdates` to enable/disable the menu item
//   • trigger a manual check via `checkForUpdates()`
//   • read `currentVersion` / `lastUpdateCheckDate` for the UI
//
// Sparkle itself is configured through Info.plist keys:
//   - SUFeedURL               → GitHub-hosted appcast.xml
//   - SUPublicEDKey           → EdDSA public key (private key signs each release)
//   - SUEnableAutomaticChecks → periodic background checks enabled
//   - SUScheduledCheckInterval = 86400 (every 24h)
//
// Gentle reminders (this file's SPUStandardUserDriverDelegate conformance):
//   Clippy is a menu-bar agent (LSUIElement). When Sparkle finds an update
//   during a *background* check, throwing up a modal update sheet over
//   whatever the user is doing is jarring — and Sparkle now warns about
//   exactly this. Instead we:
//     1. Post a (provisional, non-intrusive) user notification.
//     2. Badge the menu-bar icon with a dot so there's a persistent cue
//        even if notifications are muted.
//   The loud modal sheet is reserved for *user-initiated* checks (Settings
//   → Check for Updates) and for when the user taps our notification.

extension Notification.Name {
    /// Posted when a background update becomes available — StatusBarController
    /// draws a badge dot on the menu-bar icon in response.
    static let clippyUpdateAvailable = Notification.Name("com.yarasa.Clippy.updateAvailable")
    /// Posted once the user has engaged with the update (or the session
    /// ended) — clears the menu-bar badge.
    static let clippyUpdateCleared = Notification.Name("com.yarasa.Clippy.updateCleared")
}

@MainActor
final class UpdaterManager: NSObject, ObservableObject {

    static let shared = UpdaterManager()

    /// IUO because `self` must be passed as the user-driver delegate, which
    /// requires the object to exist before the controller is created.
    private var controller: SPUStandardUpdaterController!

    private let updateNotificationID = "com.yarasa.Clippy.updateAvailableNotification"

    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var lastCheckDate: Date?

    // MARK: - In-panel update strip
    //
    // The quiet notification and the menu-bar dot were easy to miss, so a
    // found update also shows as a strip at the top of the panel, which
    // people open many times a day. It stays until the update is installed,
    // skipped or postponed in Sparkle's window; × hides it for a few days
    // (the dot stays), after which it comes back.

    /// Version a background check found that is waiting for the user.
    @Published private(set) var pendingUpdateVersion: String?

    private let bannerDismissedVersionKey = "updateBannerDismissedVersion"
    private let bannerDismissedAtKey = "updateBannerDismissedAt"
    private let bannerSnooze: TimeInterval = 3 * 86_400

    var shouldShowUpdateBanner: Bool {
        guard let version = pendingUpdateVersion else { return false }
        let defaults = UserDefaults.standard
        if defaults.string(forKey: bannerDismissedVersionKey) == version,
           let dismissedAt = defaults.object(forKey: bannerDismissedAtKey) as? Date,
           Date().timeIntervalSince(dismissedAt) < bannerSnooze {
            return false
        }
        return true
    }

    /// × on the strip: hide this version's strip for `bannerSnooze`.
    func dismissUpdateBanner() {
        guard let version = pendingUpdateVersion else { return }
        UserDefaults.standard.set(version, forKey: bannerDismissedVersionKey)
        UserDefaults.standard.set(Date(), forKey: bannerDismissedAtKey)
        objectWillChange.send()
    }

    /// "Update" on the strip: close the panel so Sparkle's window isn't
    /// under it, then bring up the update that is already waiting.
    func showPendingUpdate() {
        NotificationCenter.default.post(name: .closeClippyPopover, object: nil)
        checkForUpdates()
    }

    // MARK: - Check frequency (issue #10)
    //
    // The user can choose how often Sparkle checks in the background —
    // or turn scheduled checks off entirely. We drive Sparkle's own
    // persisted properties (`automaticallyChecksForUpdates` and
    // `updateCheckInterval` both write to UserDefaults themselves), so
    // there is no separate SettingsManager key to keep in sync.
    // "Off" never blocks the manual "Check Now" button.
    enum CheckFrequency: String, CaseIterable, Identifiable {
        case daily, every3Days, weekly, monthly, off

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .daily:      return "Daily"
            case .every3Days: return "Every 3 days"
            case .weekly:     return "Weekly"
            case .monthly:    return "Monthly"
            case .off:        return "Never"
            }
        }

        var interval: TimeInterval {
            switch self {
            case .daily:      return 86_400
            case .every3Days: return 259_200
            case .weekly:     return 604_800
            case .monthly:    return 2_592_000
            case .off:        return 0 // unused; checks are disabled
            }
        }

        /// Reverse-maps a stored Sparkle interval back to a menu case,
        /// snapping unknown values to the closest named option.
        static func from(interval: TimeInterval) -> CheckFrequency {
            let candidates: [CheckFrequency] = [.daily, .every3Days, .weekly, .monthly]
            return candidates.min(by: {
                abs($0.interval - interval) < abs($1.interval - interval)
            }) ?? .daily
        }
    }

    @Published var checkFrequency: CheckFrequency = .daily {
        didSet {
            guard checkFrequency != oldValue else { return }
            applyCheckFrequency()
        }
    }

    override init() {
        super.init()

        // startingUpdater: true — Sparkle begins scheduled checks as soon as
        // this object is created. We keep it alive for the app's lifetime.
        // userDriverDelegate: self — wires up the gentle-reminder behavior.
        self.controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: self
        )

        // We handle taps on our own update notification.
        UNUserNotificationCenter.current().delegate = self

        // Mirror Sparkle state into published properties so SwiftUI views update.
        controller.updater
            .publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$canCheckForUpdates)

        #if DEBUG
        // Preview the strip without a real release:
        //   defaults write com.yarasa.Clippy.dev debugFakeUpdateVersion 1.0.18
        // and remove it again with `defaults delete … debugFakeUpdateVersion`.
        if let fake = UserDefaults.standard.string(forKey: "debugFakeUpdateVersion"), !fake.isEmpty {
            self.pendingUpdateVersion = fake
        }
        #endif

        // Seed once; Sparkle doesn't publish lastUpdateCheckDate changes,
        // so we poll whenever the user triggers a check.
        self.lastCheckDate = controller.updater.lastUpdateCheckDate

        // Seed the frequency picker from Sparkle's persisted state
        // (it stores both flags in UserDefaults across launches).
        let updater = controller.updater
        if !updater.automaticallyChecksForUpdates {
            self.checkFrequency = .off
        } else {
            self.checkFrequency = CheckFrequency.from(interval: updater.updateCheckInterval)
        }
    }

    private func applyCheckFrequency() {
        let updater = controller.updater
        if checkFrequency == .off {
            updater.automaticallyChecksForUpdates = false
        } else {
            updater.automaticallyChecksForUpdates = true
            updater.updateCheckInterval = checkFrequency.interval
        }
    }

    /// Manually triggered from the Settings UI. Shows Sparkle's native
    /// "Checking…" → "Up to date / Update available" sheet.
    ///
    /// The double-click bug this guards against: if the user hits the
    /// button while a background scheduled check is still in flight,
    /// Sparkle silently no-ops the first user-driven `checkForUpdates`
    /// call and only the second click actually surfaces the sheet.
    /// We explicitly use `checkForUpdates(_:)` with an AnyObject sender
    /// (the NSApp) which Sparkle treats as unambiguously user-initiated,
    /// and we fall through to `checkForUpdateInformation` if for any
    /// reason the updater isn't ready yet — so the user sees *something*
    /// on the first click.
    func checkForUpdates() {
        // Come forward first. Clippy is an LSUIElement agent, so when it
        // isn't the active app Sparkle's window opens behind whatever the
        // user is looking at and the check appears to do nothing at all.
        //
        // Settings' "Check Now" happened to work only because opening that
        // window activates the app already, and the notification handler had
        // its own `activate` call — the status-bar menu item was the one path
        // with neither, which is exactly where it looked broken. Doing it
        // here covers every caller instead of patching them one at a time.
        NSApp.activate(ignoringOtherApps: true)

        let updater = controller.updater

        if updater.canCheckForUpdates {
            controller.checkForUpdates(NSApp)
        } else {
            // Updater is mid-cycle or not yet ready — ask it to reload
            // feed state and try again on the next run loop tick. This
            // turns "two clicks needed" into a one-click experience.
            updater.checkForUpdateInformation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self = self else { return }
                if self.controller.updater.canCheckForUpdates {
                    self.controller.checkForUpdates(NSApp)
                }
            }
        }

        // Refresh the cached check date on next run loop cycle.
        DispatchQueue.main.async {
            self.lastCheckDate = self.controller.updater.lastUpdateCheckDate
        }
    }

    /// Silent check shortly after launch.
    ///
    /// Sparkle's scheduled check only fires once `SUScheduledCheckInterval`
    /// (24h) has elapsed since the last one, and nothing else looked for an
    /// update at startup — so launching Clippy did not check at all, and a
    /// release could sit unnoticed for a day or more no matter how often the
    /// user restarted the app.
    ///
    /// `checkForUpdatesInBackground()` runs through the same path a scheduled
    /// check does, which means `userInitiated` is false and the gentle
    /// reminder above handles it: a quiet notification and the menu-bar dot,
    /// never a modal sheet over whatever the user is doing.
    ///
    /// The delay keeps launch cheap and gives the network a moment to be
    /// there; "Never" is honoured, since that setting is the user saying they
    /// don't want background checks at all.
    func checkForUpdatesAtLaunch() {
        guard checkFrequency != .off else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            self?.controller.updater.checkForUpdatesInBackground()
        }
    }

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
    }

    var feedURL: String? {
        (Bundle.main.infoDictionary?["SUFeedURL"] as? String)
    }

    // MARK: - Gentle reminder helpers

    private func postUpdateNotification(for update: SUAppcastItem) {
        let center = UNUserNotificationCenter.current()
        // Provisional authorization delivers quietly to Notification Center
        // with no upfront permission prompt — the textbook "gentle" path.
        center.requestAuthorization(options: [.alert, .sound, .provisional]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Clippy update available"
            content.body = "Version \(update.displayVersionString) is ready to install."
            content.sound = nil
            let request = UNNotificationRequest(
                identifier: self.updateNotificationID,
                content: content,
                trigger: nil
            )
            center.add(request)
        }
        // Persistent visual cue on the menu-bar icon.
        NotificationCenter.default.post(name: .clippyUpdateAvailable, object: nil)
        // And the strip at the top of the panel.
        pendingUpdateVersion = update.displayVersionString
    }

    private func clearUpdateNotification() {
        UNUserNotificationCenter.current()
            .removeDeliveredNotifications(withIdentifiers: [updateNotificationID])
        NotificationCenter.default.post(name: .clippyUpdateCleared, object: nil)
        pendingUpdateVersion = nil
    }
}

// MARK: - SPUStandardUserDriverDelegate (gentle reminders)

extension UpdaterManager: SPUStandardUserDriverDelegate {

    /// Tells Sparkle we want to manage scheduled (background) update
    /// reminders ourselves instead of letting it pop a modal sheet.
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    /// For user-initiated checks `immediateFocus` is true → let Sparkle's
    /// standard driver show the update right away. For background checks
    /// it's false → we'll handle the gentle reminder in `willHandleShowingUpdate`.
    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem,
        andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        return immediateFocus
    }

    /// Fires right before an update would be shown. When the check was a
    /// background one (`!state.userInitiated`) and the standard driver
    /// isn't taking over, we post our own gentle notification + badge.
    ///
    /// `handleShowingUpdate` is true when Sparkle is about to show its own
    /// update window (we returned true above, in immediate focus). The
    /// reminder used to be posted then too, so the same update arrived
    /// twice: the window plus a notification and badge.
    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        guard !handleShowingUpdate, !state.userInitiated else { return }
        Task { @MainActor in
            self.postUpdateNotification(for: update)
        }
    }

    /// The user engaged with the update (opened the sheet, etc.) — clear
    /// our gentle cues so they don't linger.
    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        Task { @MainActor in
            self.clearUpdateNotification()
        }
    }

    /// Update session finished (installed, dismissed, or skipped) — tidy up.
    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor in
            self.clearUpdateNotification()
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension UpdaterManager: UNUserNotificationCenterDelegate {

    /// Tapping the gentle notification brings the real update flow into
    /// focus — same as if the user had picked "Check for Updates".
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.notification.request.identifier == updateNotificationID {
            Task { @MainActor in
                // Route through our own method rather than the controller
                // directly: it activates the app and carries the
                // not-ready-yet retry, so tapping the notification behaves
                // like every other way in.
                self.checkForUpdates()
            }
        }
        completionHandler()
    }

    /// Show the banner even while Clippy is the active app.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}
