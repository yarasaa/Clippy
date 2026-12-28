//
//  AppDelegate.swift
//  Clippy
//
//  Created by Mehmet Akbaba on 17.09.2025.
//


import AppKit
import SwiftUI
import HotKey
import Combine

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusBarController: StatusBarController?
    var settingsWindow: NSWindow?
    var aboutWindow: NSWindow?
    var detailWindow: NSWindow?
    var diffWindow: NSWindow?
    var clipboardMonitor: ClipboardMonitor?
    var parameterWindow: NSWindow?
    var templateReviewWindow: NSWindow?
    var keywordManager: KeywordExpansionManager?
    var screenshotEditorWindow: NSWindow?
    var editorWindow: NSWindow?
    var snippetPreviewWindow: NSWindow?
    var pasteAllHotKey: HotKey?
    var hotKey: HotKey?
    var sequentialCopyHotKey: HotKey?
    var sequentialPasteHotKey: HotKey?
    var clearQueueHotKey: HotKey?
    var screenshotHotKey: HotKey?
    var screenTextGrabHotKey: HotKey?
    var quickPreviewHotKey: HotKey?

    private var dockPreviewCoordinator: DockPreviewCoordinator?
    private var dockPreviewCancellable: AnyCancellable?
    private var windowSwitcherCoordinator: WindowSwitcherCoordinator?
    private var eventTap: CFMachPort?

    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if ClippyApp.isTesting { return }
        #endif
        clipboardMonitor = ClipboardMonitor()
        keywordManager = KeywordExpansionManager()
        keywordManager?.appDelegate = self
        keywordManager?.startMonitoring()
        clipboardMonitor?.startMonitoring()

        // Items that earlier versions marked as locked were stored in the
        // clear — the flag drew a lock and nothing encrypted anything.
        // Seal them now, before any of them can be shown or copied.
        clipboardMonitor?.migrateLegacyEncryptedItems()

        // Anything a crash left in the share staging directory. No share
        // sheet survives a relaunch, so nothing here is still in use.
        ShareStaging.purge()

        // One-shot prune on launch — clears any overgrowth from previous
        // versions that didn't have auto-pruning, and trims anything
        // accumulated while the app was closed.
        //
        // It does NOT collect orphaned image files, whatever this comment
        // used to say: pruning only deletes the files belonging to rows it
        // deletes itself. Files whose row is already gone are found by
        // HistoryPruner.reapOrphanedImages(), from Settings → Features.
        Task(priority: .utility) {
            await HistoryPruner.shared.pruneAutomatically()
        }

        statusBarController = StatusBarController(clipboardMonitor: clipboardMonitor!)
        clipboardMonitor?.appDelegate = self

        PasteManager.shared.statusBarController = statusBarController
        PasteManager.shared.clipboardMonitor = clipboardMonitor
        ScreenTextGrabber.shared.clipboardMonitor = clipboardMonitor

        createMenu()

        // Look for a new version on launch. Sparkle's own schedule only
        // fires 24h after the previous check, so without this a restart
        // never looked at all.
        UpdaterManager.shared.checkForUpdatesAtLaunch()

        setupHotkey()

        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(systemDidWake), name: NSWorkspace.didWakeNotification, object: nil)

        setupAdvancedWindowFeatures()

        showOnboardingIfNeeded()
    }

    private var onboardingWindow: NSWindow?

    func showOnboardingIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") else { return }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 500),
            styleMask: [.titled, .fullSizeContentView, .closable],
            backing: .buffered,
            defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.center()
        window.level = .floating
        window.isReleasedWhenClosed = false

        let hosting = NSHostingController(
            rootView: OnboardingView(onComplete: { [weak self] in
                guard let self = self else { return }
                DispatchQueue.main.async {
                    self.onboardingWindow?.orderOut(nil)
                    self.onboardingWindow = nil
                }
            })
            .environmentObject(SettingsManager.shared)
        )
        window.contentViewController = hosting

        self.onboardingWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setupHotkey() {
        let settings = SettingsManager.shared

        // Granular subscriptions — avoid rebuilding hotkeys + menu on every unrelated setting change.
        // Previously any @Published property triggered updateAllHotkeys + recreateMenu together.

        let hotkeyPublishers: [AnyPublisher<Void, Never>] = [
            settings.$hotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$hotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$pasteAllHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$pasteAllHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$sequentialCopyHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$sequentialCopyHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$sequentialPasteHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$sequentialPasteHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$clearQueueHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$clearQueueHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$screenshotHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$screenshotHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$enableScreenTextGrab.map { _ in () }.eraseToAnyPublisher(),
            settings.$screenTextGrabHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$screenTextGrabHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$quickPreviewHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$quickPreviewHotkeyModifiers.map { _ in () }.eraseToAnyPublisher(),
            settings.$switcherHotkeyKey.map { _ in () }.eraseToAnyPublisher(),
            settings.$switcherHotkeyModifiers.map { _ in () }.eraseToAnyPublisher()
        ]

        Publishers.MergeMany(hotkeyPublishers)
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .debounce(for: .milliseconds(150), scheduler: RunLoop.main)
            .sink { [weak self] in
                self?.updateAllHotkeys()
            }
            .store(in: &cancellables)

        settings.$isKeywordExpansionEnabled
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.toggleKeywordExpansion()
            }
            .store(in: &cancellables)

        settings.$appLanguage
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.recreateUIForLanguageChange()
            }
            .store(in: &cancellables)

        updateAllHotkeys()
    }

    @objc private func recreateUIForLanguageChange() {
        createMenu()
    }

    private func setupAdvancedWindowFeatures() {
        // Her iki koordinatörü de uygulama başında bir kez oluşturarak yönetimi basitleştir.
        // Bu, onların durumlarını daha tutarlı bir şekilde yönetmemizi sağlar.
        windowSwitcherCoordinator = WindowSwitcherCoordinator()

        // Ayar değişikliklerini dinle ve koordinatörü yönet.
        dockPreviewCancellable = SettingsManager.shared.$enableDockPreview
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isEnabled in
                guard let self = self else { return }
                if isEnabled {
                    // Singleton tasarım desenine geçildiği için, her zaman paylaşılan örneği kullanıyoruz.
                    self.dockPreviewCoordinator = DockPreviewCoordinator.shared
                    self.startDockPreviewWithPermissionCheck()
                    self.setupSwitcherEventTap()
                } else {
                    self.dockPreviewCoordinator?.stop()
                    // Belleği serbest bırakmak ve durumu sıfırlamak için referansı kaldır.
                    self.dockPreviewCoordinator = nil
                    self.stopSwitcherEventTap()
                }
            }

        // Come alive as soon as the user grants Accessibility in System
        // Settings — previously the feature stayed dead until Clippy was
        // relaunched, which made granting the permission look ineffective.
        NotificationCenter.default.addObserver(
            forName: .clippyPermissionGranted, object: nil, queue: .main
        ) { [weak self] note in
            guard let self,
                  (note.userInfo?["permission"] as? String) == ClippyPermission.accessibility.rawValue,
                  SettingsManager.shared.enableDockPreview else { return }
            Task { @MainActor in
                self.dockPreviewCoordinator = DockPreviewCoordinator.shared
                self.dockPreviewCoordinator?.start()
                self.setupSwitcherEventTap()
            }
        }
    }

    private func stopSwitcherEventTap() {
        if let tap = eventTap {
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
        windowSwitcherCoordinator?.confirmSelectionAndHide() // Switcher'ı gizle
    }

    private func setupSwitcherEventTap() {
        // Option tuşunun (keyCode: 58) ve Tab tuşunun (keyCode: 48) olaylarını dinle.
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)

        // DOCKDOOR ÇÖZÜMÜ: Event Tap oluşturmak için Erişilebilirlik izni gereklidir.
        // İzin yoksa, kullanıcıyı bilgilendir ve işlemi durdur.
        guard AXIsProcessTrusted() else {
            // Kullanıcıya izin istemek için, daha önce yazdığımız yardımcı fonksiyonu çağır.
            requestAccessibilityPermissions()
            return
        }

        guard eventTap == nil else { return }

        eventTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
                let appDelegate = Unmanaged<AppDelegate>.fromOpaque(refcon).takeUnretainedValue()

                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

                // Sadece Option (Alt) ve Tab tuşlarıyla ilgileniyoruz.
                // KeyCode 58: Option, KeyCode 48: Tab
                if keyCode == 58 || keyCode == 48 {
                    switch type {
                    case .flagsChanged:
                        // Option tuşu bırakıldığında seçimi onayla.
                        if !event.flags.contains(.maskAlternate) {
                            DispatchQueue.main.async {
                                appDelegate.windowSwitcherCoordinator?.confirmSelectionAndHide()
                            }
                        }
                    case .keyDown:
                        // Option basılıyken Tab tuşuna basıldı mı diye kontrol et.
                        if keyCode == 48 && event.flags.contains(.maskAlternate) {
                            DispatchQueue.main.async {
                                appDelegate.windowSwitcherCoordinator?.handleTab()
                            }
                            return nil // Tab tuşunun normal işlevini engelle.
                        }
                    default:
                        break
                    }
                }
                
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )

        guard eventTap != nil else {
            return
        }

        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
    }

    @MainActor
    private func startDockPreviewWithPermissionCheck() {
        guard PermissionManager.shared.isGranted(.accessibility) else {
            // Don't silently flip the setting back off — that reads as
            // "the toggle is broken". Ask properly (system prompt the
            // first time, System Settings after that), leave the toggle
            // on, and start the moment permission lands.
            PermissionManager.shared.request(.accessibility)
            return
        }

        // Screen Recording is only needed for live previews, not static ones.
        dockPreviewCoordinator?.start()
    }

    @MainActor
    func requestAccessibilityPermissions() {
        // Routed through PermissionManager so the "already asked once"
        // case opens System Settings instead of doing nothing — macOS
        // shows its own dialog only once per app, ever.
        PermissionManager.shared.request(.accessibility)
    }

    @MainActor
    func requestScreenCapturePermission() {
        PermissionManager.shared.request(.screenRecording)
    }

    private func updateAllHotkeys() {
        updateHotkey()
        updatePasteAllHotkey()
        updateSequentialCopyHotkey()
        updateSequentialPasteHotkey()
        updateClearQueueHotkey()
        updateScreenshotHotkey()
        updateScreenTextGrabHotkey()
        updateQuickPreviewHotkey()
        // updateSwitcherHotkey() artık kullanılmıyor.
    }

    @objc private func systemDidWake(notification: NSNotification) {
        // ContinuousClock resumes across sleep. Only start a missing loop
        // so a wake never cancels an in-flight image write or queued OCR.
        clipboardMonitor?.startMonitoring()

        keywordManager?.stopMonitoring()
        toggleKeywordExpansion()

        updateAllHotkeys()

    }
    func applicationWillTerminate(_ notification: Notification) {
        #if DEBUG
        if ClippyApp.isTesting { return }
        #endif
        clipboardMonitor?.stopMonitoring()
        keywordManager?.stopMonitoring()
        clipboardMonitor?.saveContext()
        // Staged share files are only ever needed by an open share sheet,
        // and none is open once we're quitting.
        ShareStaging.purgeAll()
    }

    func updateHotkey() {
        let settings = SettingsManager.shared
        guard !settings.hotkeyKey.isEmpty, let key = Key(string: settings.hotkeyKey.lowercased()) else {
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.hotkeyModifiers)

        hotKey = nil

        hotKey = HotKey(key: key, modifiers: modifiers)
        hotKey?.keyDownHandler = { [weak self] in
            self?.statusBarController?.togglePopover(nil)
        }

    }

    func updatePasteAllHotkey() {
        let settings = SettingsManager.shared
        guard !settings.pasteAllHotkeyKey.isEmpty, let key = Key(string: settings.pasteAllHotkeyKey.lowercased()) else {
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.pasteAllHotkeyModifiers)

        pasteAllHotKey = nil

        pasteAllHotKey = HotKey(key: key, modifiers: modifiers)
        pasteAllHotKey?.keyDownHandler = { [weak self] in
            guard let self = self, let monitor = self.clipboardMonitor, !monitor.selectedItemIDs.isEmpty else { return }
            monitor.copySelectionToClipboard()
            PasteManager.shared.performPaste {
                monitor.clearSelection()
            }
        }

    }

    func updateSequentialCopyHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableSequentialPaste,
              !settings.sequentialCopyHotkeyKey.isEmpty,
              let key = Key(string: settings.sequentialCopyHotkeyKey.lowercased()) else {
            sequentialCopyHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.sequentialCopyHotkeyModifiers)

        sequentialCopyHotKey = nil
        sequentialCopyHotKey = HotKey(key: key, modifiers: modifiers)
        sequentialCopyHotKey?.keyDownHandler = { [weak self] in
            self?.clipboardMonitor?.prepareForSequentialCopy()
            let source = CGEventSource(stateID: .hidSystemState)
            let cKeyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: true)
            cKeyDown?.flags = .maskCommand
            let cKeyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: false)
            cKeyUp?.flags = .maskCommand
            cKeyDown?.post(tap: .cgAnnotatedSessionEventTap)
            cKeyUp?.post(tap: .cgAnnotatedSessionEventTap)
        }

    }

    func updateSequentialPasteHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableSequentialPaste,
              !settings.sequentialPasteHotkeyKey.isEmpty,
              let key = Key(string: settings.sequentialPasteHotkeyKey.lowercased()) else {
            sequentialPasteHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.sequentialPasteHotkeyModifiers)

        sequentialPasteHotKey = nil
        sequentialPasteHotKey = HotKey(key: key, modifiers: modifiers)
        sequentialPasteHotKey?.keyDownHandler = { [weak self] in
            guard let self = self, let monitor = self.clipboardMonitor else { return }

            monitor.pasteNextInSequence() {
            }
        }

    }

    func updateClearQueueHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableSequentialPaste,
              !settings.clearQueueHotkeyKey.isEmpty,
              let key = Key(string: settings.clearQueueHotkeyKey.lowercased()) else {
            clearQueueHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.clearQueueHotkeyModifiers)

        clearQueueHotKey = nil
        clearQueueHotKey = HotKey(key: key, modifiers: modifiers)
        clearQueueHotKey?.keyDownHandler = { [weak self] in
            self?.clipboardMonitor?.clearSequentialPasteQueue()
        }
    }

    func updateScreenshotHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableScreenshot,
              !settings.screenshotHotkeyKey.isEmpty,
              let key = Key(string: settings.screenshotHotkeyKey.lowercased()) else {
            screenshotHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.screenshotHotkeyModifiers)

        screenshotHotKey = nil
        screenshotHotKey = HotKey(key: key, modifiers: modifiers)
        screenshotHotKey?.keyDownHandler = { [weak self] in
            self?.takeScreenshot()
        }
    }

    func updateScreenTextGrabHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableScreenTextGrab,
              !settings.screenTextGrabHotkeyKey.isEmpty,
              let key = Key(string: settings.screenTextGrabHotkeyKey.lowercased()) else {
            screenTextGrabHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.screenTextGrabHotkeyModifiers)

        screenTextGrabHotKey = nil
        screenTextGrabHotKey = HotKey(key: key, modifiers: modifiers)
        screenTextGrabHotKey?.keyDownHandler = {
            ScreenTextGrabber.shared.grab()
        }
    }

    func updateQuickPreviewHotkey() {
        let settings = SettingsManager.shared
        guard settings.enableQuickPreview,
              !settings.quickPreviewHotkeyKey.isEmpty,
              let key = Key(string: settings.quickPreviewHotkeyKey.lowercased()) else {
            quickPreviewHotKey = nil
            return
        }
        let modifiers = NSEvent.ModifierFlags(rawValue: settings.quickPreviewHotkeyModifiers)

        quickPreviewHotKey = nil
        quickPreviewHotKey = HotKey(key: key, modifiers: modifiers)
        quickPreviewHotKey?.keyDownHandler = {
            QuickPreviewPanelController.shared.toggle()
        }
    }

    private func createMenu() {
        let menu = NSMenu()

        let aboutItem = NSMenuItem(title: L("About Clippy", settings: SettingsManager.shared), action: #selector(openAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        if SettingsManager.shared.enableScreenshot {
            menu.addItem(NSMenuItem.separator())

            let captureAreaItem = NSMenuItem(title: L("Capture Area", settings: SettingsManager.shared), action: #selector(captureArea), keyEquivalent: "")
            captureAreaItem.target = self
            menu.addItem(captureAreaItem)

            let captureScreenItem = NSMenuItem(title: L("Capture Screen", settings: SettingsManager.shared), action: #selector(captureFullScreen), keyEquivalent: "")
            captureScreenItem.target = self
            menu.addItem(captureScreenItem)

            let captureWindowItem = NSMenuItem(title: L("Capture Window", settings: SettingsManager.shared), action: #selector(captureWindow), keyEquivalent: "")
            captureWindowItem.target = self
            menu.addItem(captureWindowItem)

            // Delay is a submenu rather than a fixed 3 seconds: three is
            // barely enough to open a menu, and nothing about the old
            // single item said what it would do or let you pick.
            let delayedItem = NSMenuItem(title: L("Delayed Capture", settings: SettingsManager.shared), action: nil, keyEquivalent: "")
            let delayedMenu = NSMenu()
            for seconds in [3, 5, 10] {
                let item = NSMenuItem(
                    title: String(format: L("Full Screen after %ds", settings: SettingsManager.shared), seconds),
                    action: #selector(captureDelayed(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.tag = seconds
                delayedMenu.addItem(item)
            }
            delayedItem.submenu = delayedMenu
            menu.addItem(delayedItem)

        }

        menu.addItem(NSMenuItem.separator())

        let settingsItem = NSMenuItem(title: L("Settings", settings: SettingsManager.shared), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let toggleKeywordExpansionItem = NSMenuItem(title: L("Keyword Expansion", settings: SettingsManager.shared), action: #selector(toggleKeywordExpansion), keyEquivalent: "")
        toggleKeywordExpansionItem.target = self
        menu.addItem(toggleKeywordExpansionItem)

        if SettingsManager.shared.enableSequentialPaste {
            let clearQueueItem = NSMenuItem(title: L("Clear Sequential Queue", settings: SettingsManager.shared), action: #selector(clearSequentialQueue), keyEquivalent: "")
            clearQueueItem.target = self
            menu.addItem(clearQueueItem)
        }

        menu.addItem(NSMenuItem.separator())

        if SettingsManager.shared.enableFileConverter {
            let fileConverterItem = NSMenuItem(title: "File Converter", action: #selector(openFileConverter), keyEquivalent: "")
            fileConverterItem.target = self
            menu.addItem(fileConverterItem)
        }

        if SettingsManager.shared.enableDragDropShelf {
            let shelfItem = NSMenuItem(title: "Drag & Drop Shelf", action: #selector(toggleDragDropShelf), keyEquivalent: "")
            shelfItem.target = self
            menu.addItem(shelfItem)
        }

        menu.addItem(NSMenuItem.separator())

        let dockPreviewToggleItem = NSMenuItem(title: "Dock Preview & Switcher", action: #selector(toggleDockPreview), keyEquivalent: "")
        dockPreviewToggleItem.target = self
        menu.addItem(dockPreviewToggleItem)

        menu.addItem(NSMenuItem.separator())

        let checkUpdatesItem = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        checkUpdatesItem.target = self
        menu.addItem(checkUpdatesItem)

        menu.addItem(NSMenuItem.separator())

        menu.addItem(withTitle: L("Quit Clippy", settings: SettingsManager.shared), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusBarController?.rightClickMenu = menu
        menu.delegate = self
    }

    @objc private func checkForUpdates() {
        Task { @MainActor in
            UpdaterManager.shared.checkForUpdates()
        }
    }

    @objc func openSettings() {
        if let window = settingsWindow {
            // Önce uygulamayı aktif et
            NSApp.activate(ignoringOtherApps: true)

            // Minimize edilmiş ise geri aç
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }

            // Pencere seviyesini geçici olarak yükselt
            let originalLevel = window.level
            window.level = .floating

            // Pencereyi en öne getir - tüm metodlar birlikte
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)

            // Kısa bir gecikme sonrası normal seviyeye dön
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                window.level = originalLevel
            }

            return
        }

        let settingsView = SettingsView()
            .environmentObject(SettingsManager.shared)
        let window = NSWindow(contentViewController: NSHostingController(rootView: settingsView))
        window.title = L("Clippy Settings", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable, .resizable]
        window.delegate = self
        window.setContentSize(NSSize(width: 500, height: 380))
        window.center()

        // İlk açılışta da uygulamayı aktif et ve window'u öne getir
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        self.settingsWindow = window
    }

    @objc func openAbout() {
        if let window = aboutWindow {
            // Önce uygulamayı aktif et
            NSApp.activate(ignoringOtherApps: true)

            // Minimize edilmiş ise geri aç
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }

            // Pencere seviyesini geçici olarak yükselt
            let originalLevel = window.level
            window.level = .floating

            // Pencereyi en öne getir - tüm metodlar birlikte
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)

            // Kısa bir gecikme sonrası normal seviyeye dön
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                window.level = originalLevel
            }

            return
        }

        let aboutView = AboutView()
            .environmentObject(SettingsManager.shared)
        let window = NSWindow(contentViewController: NSHostingController(rootView: aboutView))
        window.title = L("About Clippy", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable]
        window.delegate = self
        window.setContentSize(NSSize(width: 320, height: 280))
        window.center()

        // İlk açılışta da uygulamayı aktif et ve window'u öne getir
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        self.aboutWindow = window
    }

    @objc func openFileConverter() {
        FileConverterPanelController.shared.show()
    }

    @objc func toggleDragDropShelf() {
        DragDropShelfPanelController.shared.toggle()
    }

    @objc func toggleDockPreview() {
        SettingsManager.shared.enableDockPreview.toggle()
    }

    @objc func clearSequentialQueue() {
        clipboardMonitor?.clearSequentialPasteQueue()
    }

    @objc func toggleKeywordExpansion() {
        let settings = SettingsManager.shared
        settings.isKeywordExpansionEnabled ? keywordManager?.startMonitoring() : keywordManager?.stopMonitoring()
    }

    func showDetailWindow(for item: ClipboardItemEntity) {
        detailWindow?.close()
        detailWindow = nil

        let detailView = ClipboardDetailView(item: item, monitor: clipboardMonitor!)
            .environmentObject(SettingsManager.shared)

        let hostingController = NSHostingController(rootView: detailView)
        let window = NSWindow(contentViewController: hostingController)

        guard let mainPopoverWindow = statusBarController?.popover.contentViewController?.view.window else {
            return
        }

        window.title = L("Detail", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.delegate = self

        // Position on the same screen as the popover, centered and clamped within visible frame.
        positionWindowOnPopoverScreen(window, popoverWindow: mainPopoverWindow)

        mainPopoverWindow.addChildWindowSafely(window, ordered: .above)

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.detailWindow = window
    }

    /// Presents the "Make a template" review window for a detected
    /// repeated-copy pattern. Hosted as a child of the popover window
    /// (like the detail window) so it survives the popover losing focus.
    func showTemplateReviewWindow(samples: [String]) {
        templateReviewWindow?.close()
        templateReviewWindow = nil

        guard let monitor = clipboardMonitor,
              let mainPopoverWindow = statusBarController?.popover.contentViewController?.view.window else {
            return
        }

        let view = TemplateSuggestionSheet(
            samples: samples,
            onClose: { [weak self] saved in
                guard let self else { return }
                let window = self.templateReviewWindow
                if saved { self.templateReviewWindow = nil }
                window?.close()
            }
        )
        .environmentObject(SettingsManager.shared)
        .environmentObject(monitor)

        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = L("Make a Template", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable]
        window.delegate = self
        positionWindowOnPopoverScreen(window, popoverWindow: mainPopoverWindow)
        mainPopoverWindow.addChildWindowSafely(window, ordered: .above)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.templateReviewWindow = window
    }

    /// Centers `window` on the same NSScreen as `popoverWindow`, then clamps
    /// its frame fully inside that screen's visible area. Prevents detail
    /// windows from spawning partly off-screen when the menu bar icon is
    /// at the far right of a display.
    private func positionWindowOnPopoverScreen(_ window: NSWindow, popoverWindow: NSWindow) {
        let anchorPoint = NSPoint(x: popoverWindow.frame.midX, y: popoverWindow.frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(anchorPoint) }
            ?? popoverWindow.screen
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = screen?.visibleFrame else {
            window.center()
            return
        }

        let size = window.frame.size
        var origin = NSPoint(
            x: visible.origin.x + (visible.width - size.width) / 2,
            y: visible.origin.y + (visible.height - size.height) / 2
        )

        // Clamp so the window stays fully inside the screen.
        origin.x = max(visible.minX, min(origin.x, visible.maxX - size.width))
        origin.y = max(visible.minY, min(origin.y, visible.maxY - size.height))

        window.setFrameOrigin(origin)
    }

    func showDiffWindow(oldText: String, newText: String,
                        oldLabel: String = "Older", newLabel: String = "Newer") {
        diffWindow?.close()
        diffWindow = nil

        let diffView = DiffView(
            oldText: oldText,
            newText: newText,
            oldLabel: oldLabel,
            newLabel: newLabel,
            // The window is a plain NSWindow, so SwiftUI's dismiss() is a
            // no-op here — close it explicitly instead.
            onClose: { [weak self] in
                self?.diffWindow?.close()
                self?.diffWindow = nil
            }
        )
            .environmentObject(SettingsManager.shared)
            .environmentObject(clipboardMonitor!)

        let hostingController = NSHostingController(rootView: diffView)
        let window = NSWindow(contentViewController: hostingController)

        guard let mainPopoverWindow = statusBarController?.popover.contentViewController?.view.window else {
            return
        }

        mainPopoverWindow.addChildWindowSafely(window, ordered: .above)

        window.title = L("Compare Differences", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.diffWindow = window
    }

    func showParameterInputDialog(parameters: [String], snippetTemplate: String? = nil, completion: @escaping ([String: String]?) -> Void) {
        parameterWindow?.close()

        let parameterView = ParameterInputView(
            parameters: parameters,
            snippetTemplate: snippetTemplate,
            onConfirm: { values in
                self.parameterWindow?.close()
                completion(values)
            },
            onCancel: {
                self.parameterWindow?.close()
                completion(nil)
            }
        )
        .environmentObject(SettingsManager.shared)

        let window = NSWindow(contentViewController: NSHostingController(rootView: parameterView))
        window.title = L("Enter Snippet Values", settings: SettingsManager.shared)
        window.styleMask = [.titled, .closable]
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.parameterWindow = window
    }

    func showSnippetPreview(keyword: String, content: String, completion: @escaping (Bool) -> Void) {
        snippetPreviewWindow?.close()

        let previewView = SnippetPreviewView(
            keyword: keyword,
            previewContent: content,
            onConfirm: {
                self.snippetPreviewWindow?.close()
                completion(true)
            },
            onCancel: {
                self.snippetPreviewWindow?.close()
                completion(false)
            }
        )
        .environmentObject(SettingsManager.shared)

        let window = NSWindow(contentViewController: NSHostingController(rootView: previewView))
        window.title = "Snippet Preview"
        window.styleMask = [.titled, .closable]
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.snippetPreviewWindow = window
    }

    func showScreenshotEditor(with image: NSImage) {
        // Close existing window if any to prevent memory accumulation
        if let existingWindow = screenshotEditorWindow {
            existingWindow.close()
            screenshotEditorWindow = nil
        }

        let editorView = ScreenshotEditorView(image: image, clipboardMonitor: self.clipboardMonitor!)
            .environmentObject(SettingsManager.shared)

        let hostingController = NSHostingController(rootView: editorView)
        let window = NSWindow(contentViewController: hostingController)

        window.styleMask = [NSWindow.StyleMask.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.isOpaque = true
        window.backgroundColor = NSColor.windowBackgroundColor
        window.hasShadow = true
        window.titlebarAppearsTransparent = true
        window.titleVisibility = NSWindow.TitleVisibility.hidden
        window.title = "Screenshot Editor"

        let padding: CGFloat = 80
        let toolbarHeight: CGFloat = 60

        var desiredSize = NSSize(width: image.size.width + padding, height: image.size.height + padding + toolbarHeight)

        if let screenFrame = NSScreen.main?.visibleFrame {
            let maxW = screenFrame.width * 0.9
            let maxH = screenFrame.height * 0.9

            if desiredSize.width > maxW || desiredSize.height > maxH {
                let imageAspectRatio = image.size.width / image.size.height

                if desiredSize.width > maxW {
                    desiredSize.width = maxW
                    desiredSize.height = (maxW - padding) / imageAspectRatio + padding + toolbarHeight
                }

                if desiredSize.height > maxH {
                    desiredSize.height = maxH
                    desiredSize.width = (maxH - padding - toolbarHeight) * imageAspectRatio + padding
                }
            }
        }
        window.setContentSize(desiredSize)

        window.center()

        window.level = .floating

        NSApp.activate(ignoringOtherApps: true)

        window.makeKeyAndOrderFront(self)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            window.level = .normal
        }

        window.delegate = self
        self.screenshotEditorWindow = window
    }

    @objc func takeScreenshot() {
        ScreenshotManager.shared.captureArea(mode: .interactive) { [weak self] image in
            self?.showScreenshotEditor(with: image)
        }
    }

    @objc func captureArea() {
        ScreenshotManager.shared.captureArea(mode: .interactive) { [weak self] image in
            self?.showScreenshotEditor(with: image)
        }
    }

    @objc func captureFullScreen() {
        ScreenshotManager.shared.captureArea(mode: .fullScreen) { [weak self] image in
            self?.showScreenshotEditor(with: image)
        }
    }

    @objc func captureWindow() {
        ScreenshotManager.shared.captureArea(mode: .window) { [weak self] image in
            self?.showScreenshotEditor(with: image)
        }
    }

    /// Delayed full-screen capture. The delay comes from the menu item's
    /// tag, and the countdown is visible so the wait reads as the feature
    /// working rather than the click having missed.
    @objc func captureDelayed(_ sender: NSMenuItem) {
        let seconds = sender.tag > 0 ? sender.tag : 3
        CaptureCountdown.shared.start(seconds: seconds) { [weak self] in
            ScreenshotManager.shared.captureArea(mode: .fullScreen) { image in
                self?.showScreenshotEditor(with: image)
            }
        }
    }
}

extension AppDelegate: NSWindowDelegate, NSMenuItemValidation {
    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) == settingsWindow {
            settingsWindow = nil
        }
        if (notification.object as? NSWindow) == aboutWindow {
            aboutWindow = nil
        }
        if (notification.object as? NSWindow) == parameterWindow {
            parameterWindow = nil
        }
        if (notification.object as? NSWindow) == snippetPreviewWindow {
            snippetPreviewWindow = nil
        }
        if (notification.object as? NSWindow) == screenshotEditorWindow {
            autoreleasepool {
                screenshotEditorWindow?.contentViewController = nil
                screenshotEditorWindow = nil
            }
        }
        if (notification.object as? NSWindow) == detailWindow {
            detailWindow = nil
        }
        if (notification.object as? NSWindow) == diffWindow {
            diffWindow = nil
        }
        if let window = notification.object as? NSWindow, window === templateReviewWindow {
            TemplateDetector.shared.snooze()
            templateReviewWindow = nil
        }

        // Detach unconditionally, via the window's own `parent`.
        //
        // The old code re-derived the parent from the popover's content
        // view, which is nil once the popover has closed — so the edge
        // survived exactly when it most needed clearing, and the template
        // review window was never detached at all. Stale edges are how the
        // child-window graph accumulates until a cycle forms, at which
        // point AppKit recurses through the chain until the stack dies.
        (notification.object as? NSWindow)?.detachFromParentWindow()
    }

    /// Toggle items follow the macOS convention: a stable noun title plus a
    /// checkmark for the current state. Flipping the *title* between
    /// "Enable…"/"Disable…" while also showing a checkmark says two
    /// contradictory things at once — a ticked "Disable Dock Preview" reads
    /// as "disabling is on".
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleKeywordExpansion) {
            guard SettingsManager.shared.isKeywordExpansionEnabled else { return false }
            menuItem.title = L("Keyword Expansion", settings: SettingsManager.shared)
            menuItem.state = (keywordManager?.isEnabled ?? false) ? .on : .off
        }
        if menuItem.action == #selector(toggleDockPreview) {
            menuItem.title = L("Dock Preview & Switcher", settings: SettingsManager.shared)
            menuItem.state = SettingsManager.shared.enableDockPreview ? .on : .off
        }
        return true
    }
}
