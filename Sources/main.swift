import AppKit
import Darwin
import Foundation

private let appVersionString = "1.0.0"
private let appAgent = "MacOverseas/1.0.0 (macOS companion guide)"

// MARK: - Live Background Network Prober (Non-blocking, Serialized DNS)

enum LiveNetworkProber {
    private static let dnsQueue = DispatchQueue(label: "com.chuupiaye.macoverseas.dns")
    private static let stateLock = NSLock()
    private static var fakeIPInFlight = false
    private static var lastFakeIP = false

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.urlCache = nil
        cfg.httpCookieStorage = nil
        cfg.urlCredentialStorage = nil
        cfg.timeoutIntervalForRequest = 6
        return URLSession(configuration: cfg)
    }()

    static func detectFakeIPAsync(completion: @escaping (Bool) -> Void) {
        stateLock.lock()
        if fakeIPInFlight {
            let cached = lastFakeIP
            stateLock.unlock()
            completion(cached)
            return
        }
        fakeIPInFlight = true
        stateLock.unlock()

        dnsQueue.async {
            let hosts = ["guzzoni.apple.com", "cp4.cloudflare.com", "apple-relay.cloudflare.com"]
            var detected = false
            for host in hosts where !detected {
                var hints = addrinfo()
                hints.ai_family = AF_INET
                hints.ai_socktype = SOCK_STREAM
                var res: UnsafeMutablePointer<addrinfo>?
                if getaddrinfo(host, nil, &hints, &res) == 0, let first = res {
                    defer { freeaddrinfo(res) }
                    var cur: UnsafeMutablePointer<addrinfo>? = first
                    while let p = cur {
                        if let sa = p.pointee.ai_addr {
                            var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                            var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                            if inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                                if CompanionParsers.isFakeIPv4(String(cString: buf)) {
                                    detected = true
                                    break
                                }
                            }
                        }
                        cur = p.pointee.ai_next
                    }
                }
            }
            stateLock.lock()
            lastFakeIP = detected
            fakeIPInFlight = false
            stateLock.unlock()
            completion(detected)
        }
    }

    static func runAllProbes(timeout: TimeInterval = 6.5, completion: @escaping (NetworkProbeSnapshot) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let proxyMode = LocalSystemInspector.detectProxyMode()
            let group = DispatchGroup()
            let lock = NSLock()
            var pepCode: String?
            var mapsOK = false
            var siriOK = false
            var pccCF = false
            var pccFastly = false
            var chatgptOK = false
            var relayOK = false
            var fakeIP = false
            var finished = false
            var tasks: [URLSessionDataTask] = []

            func req(_ url: String, method: String) -> URLRequest {
                var r = URLRequest(url: URL(string: url)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
                r.httpMethod = method
                r.setValue(appAgent, forHTTPHeaderField: "User-Agent")
                return r
            }

            group.enter()
            detectFakeIPAsync { v in
                lock.lock(); fakeIP = v; lock.unlock()
                group.leave()
            }

            group.enter()
            let t1 = session.dataTask(with: req("https://gspe1-ssl.ls.apple.com/pep/gcc", method: "GET")) { data, resp, err in
                if err == nil, let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode), let data {
                    let raw = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                    if raw.count == 2 && raw.unicodeScalars.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) {
                        lock.lock(); pepCode = raw; lock.unlock()
                    }
                }
                group.leave()
            }

            group.enter()
            let t2 = session.dataTask(with: req("https://gspe19-ssl.ls.apple.com/", method: "HEAD")) { _, resp, err in
                lock.lock(); mapsOK = (err == nil && resp is HTTPURLResponse); lock.unlock()
                group.leave()
            }

            group.enter()
            let t3 = session.dataTask(with: req("https://guzzoni.apple.com/", method: "HEAD")) { _, resp, err in
                lock.lock(); siriOK = (err == nil && resp is HTTPURLResponse); lock.unlock()
                group.leave()
            }

            group.enter()
            let t4 = session.dataTask(with: req("https://apple-relay.cloudflare.com/", method: "HEAD")) { _, resp, err in
                lock.lock(); pccCF = (err == nil && resp is HTTPURLResponse); lock.unlock()
                group.leave()
            }

            group.enter()
            let t5 = session.dataTask(with: req("https://apple-relay.fastly-edge.com/", method: "HEAD")) { _, resp, err in
                lock.lock(); pccFastly = (err == nil && resp is HTTPURLResponse); lock.unlock()
                group.leave()
            }

            group.enter()
            let t6 = session.dataTask(with: req("https://api.openai.com/v1/models", method: "HEAD")) { _, resp, err in
                lock.lock()
                if err == nil, let http = resp as? HTTPURLResponse {
                    chatgptOK = (http.statusCode != 403)
                }
                lock.unlock()
                group.leave()
            }

            group.enter()
            let t7 = session.dataTask(with: req("https://mask.icloud.com/", method: "HEAD")) { _, resp, err in
                lock.lock(); relayOK = (err == nil && resp is HTTPURLResponse); lock.unlock()
                group.leave()
            }

            let allTasks = [t1, t2, t3, t4, t5, t6, t7]
            lock.lock(); tasks = allTasks; lock.unlock()
            allTasks.forEach { $0.resume() }

            let finishOnce = {
                lock.lock()
                if finished { lock.unlock(); return }
                finished = true
                let snap = NetworkProbeSnapshot(
                    pepGcc: pepCode,
                    mapsTileReachable: mapsOK,
                    siriReachable: siriOK,
                    pccRelayReachable: pccCF || pccFastly,
                    chatgptReachable: chatgptOK,
                    privateRelayReachable: relayOK,
                    fakeIPDetected: fakeIP,
                    proxyMode: proxyMode
                )
                lock.unlock()
                DispatchQueue.main.async { completion(snap) }
            }

            group.notify(queue: .global(qos: .userInitiated), execute: finishOnce)
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout + 0.4) {
                lock.lock(); let pending = tasks; lock.unlock()
                pending.forEach { $0.cancel() }
                finishOnce()
            }
        }
    }
}

// MARK: - Main App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var selectedScenario: ScenarioID = .appleIntelligence
    var selectedProxyClient: ProxyClientKind = .clashMihomo
    var probesLoading = true
    var refreshToken = 0
    var currentSnapshot: SystemEnvironmentSnapshot?
    var evaluations: [ScenarioID: ScenarioEvaluation] = [:]

    var sidebarRows: [ScenarioID: GlassSidebarRow] = [:]
    var deviceChipBadge: GlassBadgePill!
    var pepChipBadge: GlassBadgePill!
    var overviewSubtitle: NSTextField!
    var macGPSQuickButton: GlassPillButton!
    var refreshToolbarButton: GlassPillButton!

    var detailScroll: NSScrollView!
    var detailDoc: FlippedView!
    var detailStack: NSStackView!
    var rulePreviewTextView: NSTextView?

    var toastSurface: GlassSurfaceView!
    var toastLabel: NSTextField!
    var toastTimer: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        setupWindow()
        buildLayout()
        refreshAllDiagnostics()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // MARK: - Menu & Window

    private func setupMainMenu() {
        let menu = NSMenu()

        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 Mac外区伴侣", action: #selector(showAbout), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 Mac外区伴侣", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let editItem = NSMenuItem()
        editItem.title = "编辑"
        menu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let viewItem = NSMenuItem()
        viewItem.title = "功能"
        menu.addItem(viewItem)
        let viewMenu = NSMenu(title: "功能")
        viewItem.submenu = viewMenu
        viewMenu.addItem(withTitle: "刷新全机体检", action: #selector(refreshClicked), keyEquivalent: "r")
        let aiItem = NSMenuItem(title: "复制 AI 排障提示词", action: #selector(copyAIPromptGlobalClicked), keyEquivalent: "P")
        aiItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(aiItem)
        viewMenu.addItem(withTitle: "复制脱敏体检报告", action: #selector(copyReportGlobalClicked), keyEquivalent: "")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "打开网页版交互指南", action: #selector(openWebGuideClicked), keyEquivalent: "g")
        viewMenu.addItem(withTitle: "打开 / 下载 MacGPS", action: #selector(launchOrDownloadMacGPSClicked), keyEquivalent: "")

        NSApp.mainMenu = menu
    }

    private func setupWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Mac外区伴侣"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 860, height: 600)
        window.backgroundColor = .windowBackgroundColor
        window.delegate = self
        window.setFrameAutosaveName("MacOverseasMainWindow")
        window.center()
    }

    // MARK: - Layout

    private func buildLayout() {
        let root = NSVisualEffectView()
        root.translatesAutoresizingMaskIntoConstraints = false
        root.material = .windowBackground
        root.blendingMode = .behindWindow
        root.state = .active
        window.contentView = root

        // Left Liquid Glass Sidebar
        let sidebarGlass = GlassSurfaceView(cornerRadius: 20, interactive: false, fallbackMaterial: .sidebar)
        root.addSubview(sidebarGlass)

        let sideStack = NSStackView()
        sideStack.translatesAutoresizingMaskIntoConstraints = false
        sideStack.orientation = .vertical
        sideStack.alignment = .leading
        sideStack.spacing = 8
        sideStack.edgeInsets = NSEdgeInsets(top: 16, left: 14, bottom: 14, right: 14)

        // Brand Header
        let brandRow = NSView()
        brandRow.translatesAutoresizingMaskIntoConstraints = false
        let brandTitle = makeLabel("Mac外区伴侣", size: 17, weight: .bold, color: .labelColor)
        let verPill = GlassBadgePill(text: "v\(appVersionString)", tint: .controlAccentColor, fontSize: 10)
        brandRow.addSubview(brandTitle)
        brandRow.addSubview(verPill)
        NSLayoutConstraint.activate([
            brandRow.heightAnchor.constraint(equalToConstant: 24),
            brandTitle.leadingAnchor.constraint(equalTo: brandRow.leadingAnchor, constant: 2),
            brandTitle.centerYAnchor.constraint(equalTo: brandRow.centerYAnchor),
            verPill.leadingAnchor.constraint(equalTo: brandTitle.trailingAnchor, constant: 7),
            verPill.centerYAnchor.constraint(equalTo: brandRow.centerYAnchor),
        ])

        let brandSub = makeLabel("大陆 Mac 外区生态体检与向导", size: 11, weight: .regular, color: .secondaryLabelColor)

        // Live Hardware Summary Card
        let overviewCard = GlassCardView(cornerRadius: 12)
        let ovStack = NSStackView()
        ovStack.translatesAutoresizingMaskIntoConstraints = false
        ovStack.orientation = .vertical
        ovStack.alignment = .leading
        ovStack.spacing = 6
        ovStack.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)

        let badgeRow = NSStackView()
        badgeRow.orientation = .horizontal
        badgeRow.alignment = .centerY
        badgeRow.spacing = 6
        deviceChipBadge = GlassBadgePill(text: "检测机型…", tint: .secondaryLabelColor, fontSize: 10)
        pepChipBadge = GlassBadgePill(text: "出口检测中", tint: .secondaryLabelColor, fontSize: 10)
        badgeRow.addArrangedSubview(deviceChipBadge)
        badgeRow.addArrangedSubview(pepChipBadge)

        overviewSubtitle = makeWrappingLabel("正在读取 IORegistry 区码、SIP、语言与网络状态（全程只读、免 sudo）…", size: 10.5, color: .secondaryLabelColor)

        macGPSQuickButton = GlassPillButton(
            title: "打开 / 下载 MacGPS",
            symbol: "location.fill",
            style: .secondary,
            height: 26,
            fontSize: 11
        ) { [weak self] in
            self?.launchOrDownloadMacGPS()
        }

        ovStack.addArrangedSubview(badgeRow)
        ovStack.addArrangedSubview(overviewSubtitle)
        ovStack.addArrangedSubview(macGPSQuickButton)
        overviewCard.addSubview(ovStack)
        NSLayoutConstraint.activate([
            ovStack.leadingAnchor.constraint(equalTo: overviewCard.leadingAnchor),
            ovStack.trailingAnchor.constraint(equalTo: overviewCard.trailingAnchor),
            ovStack.topAnchor.constraint(equalTo: overviewCard.topAnchor),
            ovStack.bottomAnchor.constraint(equalTo: overviewCard.bottomAnchor),
            overviewSubtitle.widthAnchor.constraint(equalTo: ovStack.widthAnchor, constant: -20),
            macGPSQuickButton.widthAnchor.constraint(equalTo: ovStack.widthAnchor, constant: -20),
        ])

        let navHeader = makeLabel("8 大外区解锁场景", size: 10.5, weight: .semibold, color: .tertiaryLabelColor)

        let navScroll = NSScrollView()
        navScroll.translatesAutoresizingMaskIntoConstraints = false
        navScroll.drawsBackground = false
        navScroll.borderType = .noBorder
        navScroll.hasVerticalScroller = true
        navScroll.autohidesScrollers = true
        let navDoc = FlippedView()
        navDoc.translatesAutoresizingMaskIntoConstraints = false
        let navStack = NSStackView()
        navStack.translatesAutoresizingMaskIntoConstraints = false
        navStack.orientation = .vertical
        navStack.alignment = .leading
        navStack.spacing = 3
        navDoc.addSubview(navStack)
        navScroll.documentView = navDoc

        for scenario in ScenarioID.allCases {
            let row = GlassSidebarRow(scenario: scenario, badgeText: "检测中", badgeTint: .secondaryLabelColor)
            row.isSelectedRow = (scenario == selectedScenario)
            row.onClick = { [weak self] in
                self?.selectScenario(scenario)
            }
            sidebarRows[scenario] = row
            navStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: navStack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            navDoc.widthAnchor.constraint(equalTo: navScroll.contentView.widthAnchor),
            navStack.leadingAnchor.constraint(equalTo: navDoc.leadingAnchor),
            navStack.trailingAnchor.constraint(equalTo: navDoc.trailingAnchor),
            navStack.topAnchor.constraint(equalTo: navDoc.topAnchor),
            navStack.bottomAnchor.constraint(equalTo: navDoc.bottomAnchor),
        ])

        let bottomSep = HairlineView()
        let sideFooter = NSStackView()
        sideFooter.orientation = .vertical
        sideFooter.alignment = .leading
        sideFooter.spacing = 6

        let aiPromptSideBtn = GlassPillButton(
            title: "复制 AI 排障提示词",
            symbol: "sparkles",
            style: .primaryAccent,
            height: 30,
            fontSize: 11.5
        ) { [weak self] in
            self?.copyAIPrompt(for: self?.selectedScenario ?? .appleIntelligence)
        }
        let webBtn = GlassPillButton(
            title: "网页版交互指南 & GitHub",
            symbol: "safari",
            style: .secondary,
            height: 28,
            fontSize: 11
        ) { [weak self] in
            self?.openURL(LocalSystemInspector.webGuideURL, toast: "已在浏览器打开交互式网页指南")
        }
        sideFooter.addArrangedSubview(aiPromptSideBtn)
        sideFooter.addArrangedSubview(webBtn)

        sideStack.addArrangedSubview(brandRow)
        sideStack.addArrangedSubview(brandSub)
        sideStack.addArrangedSubview(overviewCard)
        sideStack.addArrangedSubview(navHeader)
        sideStack.addArrangedSubview(navScroll)
        sideStack.addArrangedSubview(bottomSep)
        sideStack.addArrangedSubview(sideFooter)
        sideStack.setCustomSpacing(2, after: brandRow)
        sideStack.setCustomSpacing(10, after: brandSub)
        sideStack.setCustomSpacing(10, after: overviewCard)
        sideStack.setCustomSpacing(6, after: navHeader)

        sidebarGlass.contentContainer.addSubview(sideStack)
        NSLayoutConstraint.activate([
            sideStack.leadingAnchor.constraint(equalTo: sidebarGlass.contentContainer.leadingAnchor),
            sideStack.trailingAnchor.constraint(equalTo: sidebarGlass.contentContainer.trailingAnchor),
            sideStack.topAnchor.constraint(equalTo: sidebarGlass.contentContainer.topAnchor),
            sideStack.bottomAnchor.constraint(equalTo: sidebarGlass.contentContainer.bottomAnchor),
            brandRow.widthAnchor.constraint(equalTo: sideStack.widthAnchor, constant: -28),
            overviewCard.widthAnchor.constraint(equalTo: sideStack.widthAnchor, constant: -28),
            navScroll.widthAnchor.constraint(equalTo: sideStack.widthAnchor, constant: -28),
            bottomSep.widthAnchor.constraint(equalTo: sideStack.widthAnchor, constant: -28),
            sideFooter.widthAnchor.constraint(equalTo: sideStack.widthAnchor, constant: -28),
            aiPromptSideBtn.widthAnchor.constraint(equalTo: sideFooter.widthAnchor),
            webBtn.widthAnchor.constraint(equalTo: sideFooter.widthAnchor),
        ])
        navScroll.setContentHuggingPriority(.defaultLow, for: .vertical)

        // Right Workspace Header + Scroll Area
        let topToolbar = NSStackView()
        topToolbar.translatesAutoresizingMaskIntoConstraints = false
        topToolbar.orientation = .horizontal
        topToolbar.alignment = .centerY
        topToolbar.spacing = 8

        let toolbarHint = makeLabel("所有检测均为只读操作 · 定位修改由 MacGPS 独立完成", size: 11, weight: .regular, color: .tertiaryLabelColor)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        refreshToolbarButton = GlassPillButton(
            title: "刷新全机体检",
            symbol: "arrow.clockwise",
            style: .secondary,
            height: 28,
            fontSize: 11.5
        ) { [weak self] in
            self?.refreshAllDiagnostics()
        }
        let copyReportBtn = GlassPillButton(
            title: "复制脱敏报告",
            symbol: "square.and.arrow.up",
            style: .secondary,
            height: 28,
            fontSize: 11.5
        ) { [weak self] in
            self?.copyDiagnosticReport()
        }
        topToolbar.addArrangedSubview(toolbarHint)
        topToolbar.addArrangedSubview(spacer)
        topToolbar.addArrangedSubview(copyReportBtn)
        topToolbar.addArrangedSubview(refreshToolbarButton)
        root.addSubview(topToolbar)

        detailScroll = NSScrollView()
        detailScroll.translatesAutoresizingMaskIntoConstraints = false
        detailScroll.drawsBackground = false
        detailScroll.borderType = .noBorder
        detailScroll.hasVerticalScroller = true
        detailScroll.autohidesScrollers = true
        detailDoc = FlippedView()
        detailDoc.translatesAutoresizingMaskIntoConstraints = false
        detailStack = NSStackView()
        detailStack.translatesAutoresizingMaskIntoConstraints = false
        detailStack.orientation = .vertical
        detailStack.alignment = .leading
        detailStack.spacing = 14
        detailStack.edgeInsets = NSEdgeInsets(top: 6, left: 4, bottom: 24, right: 16)
        detailDoc.addSubview(detailStack)
        detailScroll.documentView = detailDoc
        root.addSubview(detailScroll)

        // Floating Toast Pill
        toastSurface = GlassSurfaceView(cornerRadius: 16, interactive: false, fallbackMaterial: .hudWindow)
        toastSurface.isHidden = true
        toastLabel = makeLabel("", size: 12, weight: .medium, color: .labelColor)
        toastSurface.contentContainer.addSubview(toastLabel)
        root.addSubview(toastSurface)

        NSLayoutConstraint.activate([
            sidebarGlass.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            sidebarGlass.topAnchor.constraint(equalTo: root.topAnchor, constant: 38),
            sidebarGlass.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
            sidebarGlass.widthAnchor.constraint(equalToConstant: 282),

            topToolbar.leadingAnchor.constraint(equalTo: sidebarGlass.trailingAnchor, constant: 18),
            topToolbar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -18),
            topToolbar.topAnchor.constraint(equalTo: root.topAnchor, constant: 38),
            topToolbar.heightAnchor.constraint(equalToConstant: 32),

            detailScroll.leadingAnchor.constraint(equalTo: sidebarGlass.trailingAnchor, constant: 14),
            detailScroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -8),
            detailScroll.topAnchor.constraint(equalTo: topToolbar.bottomAnchor, constant: 10),
            detailScroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -10),

            detailDoc.widthAnchor.constraint(equalTo: detailScroll.contentView.widthAnchor),
            detailStack.leadingAnchor.constraint(equalTo: detailDoc.leadingAnchor),
            detailStack.trailingAnchor.constraint(equalTo: detailDoc.trailingAnchor),
            detailStack.topAnchor.constraint(equalTo: detailDoc.topAnchor),
            detailStack.bottomAnchor.constraint(equalTo: detailDoc.bottomAnchor),

            toastLabel.leadingAnchor.constraint(equalTo: toastSurface.contentContainer.leadingAnchor, constant: 14),
            toastLabel.trailingAnchor.constraint(equalTo: toastSurface.contentContainer.trailingAnchor, constant: -14),
            toastLabel.topAnchor.constraint(equalTo: toastSurface.contentContainer.topAnchor, constant: 8),
            toastLabel.bottomAnchor.constraint(equalTo: toastSurface.contentContainer.bottomAnchor, constant: -8),
            toastSurface.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            toastSurface.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -22),
        ])
    }

    // MARK: - Data Refresh & Rendering

    private func refreshAllDiagnostics() {
        refreshToken += 1
        let token = refreshToken
        probesLoading = true
        refreshToolbarButton.isEnabled = false
        refreshToolbarButton.title = "体检中…"

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proxyMode = LocalSystemInspector.detectProxyMode()
            let initial = LocalSystemInspector.readSnapshot(
                probes: NetworkProbeSnapshot(
                    pepGcc: nil, mapsTileReachable: nil, siriReachable: nil,
                    pccRelayReachable: nil, chatgptReachable: nil, privateRelayReachable: nil,
                    fakeIPDetected: false, proxyMode: proxyMode
                )
            )
            DispatchQueue.main.async {
                guard let self, token == self.refreshToken else { return }
                self.applySnapshot(initial, loading: true)
            }
            LiveNetworkProber.runAllProbes(timeout: 6.5) { [weak self] liveProbes in
                DispatchQueue.global(qos: .userInitiated).async {
                    let full = LocalSystemInspector.readSnapshot(probes: liveProbes)
                    DispatchQueue.main.async {
                        guard let self, token == self.refreshToken else { return }
                        self.probesLoading = false
                        self.refreshToolbarButton.isEnabled = true
                        self.refreshToolbarButton.title = "刷新全机体检"
                        self.applySnapshot(full, loading: false)
                    }
                }
            }
        }
    }

    private func applySnapshot(_ snap: SystemEnvironmentSnapshot, loading: Bool) {
        currentSnapshot = snap
        let allEvals = ScenarioEvaluator.evaluateAll(snapshot: snap, probesLoading: loading)
        for ev in allEvals {
            evaluations[ev.scenario] = ev
            if let row = sidebarRows[ev.scenario] {
                let (txt, tint) = readinessAppearance(ev.readiness, loading: loading)
                row.updateBadge(text: txt, tint: tint)
            }
        }

        switch snap.regionClass {
        case .chinaMainland(let code):
            deviceChipBadge.update(text: "国行 \(code)", tint: .systemOrange)
        case .overseas(let code):
            deviceChipBadge.update(text: "外版/已伪装 \(code)", tint: .systemGreen)
        case .unknown:
            deviceChipBadge.update(text: snap.hardwareModel, tint: .secondaryLabelColor)
        }

        if loading {
            pepChipBadge.update(text: "探针中…", tint: .secondaryLabelColor)
        } else if let cc = snap.probes.pepGcc {
            pepChipBadge.update(text: "出口 \(cc)", tint: cc == "CN" ? .systemOrange : .systemGreen)
        } else {
            pepChipBadge.update(text: "出口失败", tint: .systemRed)
        }

        let shortOS = snap.osVersionString.replacingOccurrences(of: "Version ", with: "macOS ")
        overviewSubtitle.stringValue = "\(snap.hardwareModel) · \(shortOS)\n语言：\(snap.primaryLanguage) · 地区：\(snap.systemRegionCode)"
        macGPSQuickButton.title = snap.macGPSInstalledPath != nil ? "打开已安装的 MacGPS" : "下载配套工具 MacGPS"

        renderSelectedScenario()
    }

    private func selectScenario(_ scenario: ScenarioID) {
        selectedScenario = scenario
        for (id, row) in sidebarRows {
            row.isSelectedRow = (id == scenario)
        }
        renderSelectedScenario()
        detailScroll.contentView.scroll(to: .zero)
    }

    private func renderSelectedScenario() {
        detailStack.arrangedSubviews.forEach {
            detailStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        rulePreviewTextView = nil
        guard let eval = evaluations[selectedScenario], let snap = currentSnapshot else { return }

        // 1. Hero Card
        let heroCard = GlassCardView(cornerRadius: 16)
        let heroStack = NSStackView()
        heroStack.translatesAutoresizingMaskIntoConstraints = false
        heroStack.orientation = .vertical
        heroStack.alignment = .leading
        heroStack.spacing = 10
        heroStack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)

        let titleRow = NSStackView()
        titleRow.orientation = .horizontal
        titleRow.alignment = .centerY
        titleRow.spacing = 10

        let iconWrap = NSView()
        iconWrap.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.wantsLayer = true
        iconWrap.layer?.cornerRadius = 11
        iconWrap.layer?.cornerCurve = .continuous
        iconWrap.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
        let iconImg = NSImageView()
        iconImg.translatesAutoresizingMaskIntoConstraints = false
        let cfg = NSImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let sym = NSImage(systemSymbolName: eval.scenario.sfSymbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
        sym?.isTemplate = true
        iconImg.image = sym
        iconImg.contentTintColor = .controlAccentColor
        iconWrap.addSubview(iconImg)
        NSLayoutConstraint.activate([
            iconWrap.widthAnchor.constraint(equalToConstant: 38),
            iconWrap.heightAnchor.constraint(equalToConstant: 38),
            iconImg.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconImg.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
        ])

        let titleCol = NSStackView()
        titleCol.orientation = .vertical
        titleCol.alignment = .leading
        titleCol.spacing = 2
        let h1 = makeLabel(eval.scenario.title, size: 19, weight: .bold, color: .labelColor)
        let hSub = makeWrappingLabel(eval.scenario.subtitle, size: 12, color: .secondaryLabelColor)
        titleCol.addArrangedSubview(h1)
        titleCol.addArrangedSubview(hSub)

        let (readinessText, readinessTint) = readinessAppearance(eval.readiness, loading: probesLoading)
        let readinessPill = GlassBadgePill(text: readinessText, tint: readinessTint, fontSize: 11.5)
        let titleSpacer = NSView()
        titleSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        titleRow.addArrangedSubview(iconWrap)
        titleRow.addArrangedSubview(titleCol)
        titleRow.addArrangedSubview(titleSpacer)
        titleRow.addArrangedSubview(readinessPill)

        let metaRow = NSStackView()
        metaRow.orientation = .horizontal
        metaRow.alignment = .centerY
        metaRow.spacing = 8
        metaRow.addArrangedSubview(GlassBadgePill(text: eval.scenario.needsMacGPSLabel, tint: .controlAccentColor, fontSize: 10.5))
        let sipTint: NSColor = eval.scenario.sipRequirementLabel.contains("无需") ? .systemGreen : .systemOrange
        metaRow.addArrangedSubview(GlassBadgePill(text: eval.scenario.sipRequirementLabel, tint: sipTint, fontSize: 10.5))

        let summaryLabel = makeWrappingLabel(eval.summary, size: 12, color: .labelColor)

        heroStack.addArrangedSubview(titleRow)
        heroStack.addArrangedSubview(metaRow)
        heroStack.addArrangedSubview(summaryLabel)
        heroCard.addSubview(heroStack)
        NSLayoutConstraint.activate([
            heroStack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            heroStack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            heroStack.topAnchor.constraint(equalTo: heroCard.topAnchor),
            heroStack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),
            titleRow.widthAnchor.constraint(equalTo: heroStack.widthAnchor, constant: -36),
            summaryLabel.widthAnchor.constraint(equalTo: heroStack.widthAnchor, constant: -36),
        ])
        detailStack.addArrangedSubview(heroCard)
        heroCard.widthAnchor.constraint(equalTo: detailStack.widthAnchor, constant: -20).isActive = true

        // 2. Live Checks Card
        let checksCard = GlassCardView(cornerRadius: 14)
        let checksStack = NSStackView()
        checksStack.translatesAutoresizingMaskIntoConstraints = false
        checksStack.orientation = .vertical
        checksStack.alignment = .leading
        checksStack.spacing = 10
        checksStack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        checksStack.addArrangedSubview(makeLabel("本机实时体检状态", size: 13.5, weight: .semibold, color: .labelColor))

        for (idx, item) in eval.checks.enumerated() {
            if idx > 0 {
                let div = HairlineView()
                checksStack.addArrangedSubview(div)
                div.widthAnchor.constraint(equalTo: checksStack.widthAnchor, constant: -32).isActive = true
            }
            let row = buildCheckRow(item)
            checksStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: checksStack.widthAnchor, constant: -32).isActive = true
        }
        checksCard.addSubview(checksStack)
        NSLayoutConstraint.activate([
            checksStack.leadingAnchor.constraint(equalTo: checksCard.leadingAnchor),
            checksStack.trailingAnchor.constraint(equalTo: checksCard.trailingAnchor),
            checksStack.topAnchor.constraint(equalTo: checksCard.topAnchor),
            checksStack.bottomAnchor.constraint(equalTo: checksCard.bottomAnchor),
        ])
        detailStack.addArrangedSubview(checksCard)
        checksCard.widthAnchor.constraint(equalTo: detailStack.widthAnchor, constant: -20).isActive = true

        // 3. Step-by-Step Guide Cards
        let stepsHeader = makeLabel("分步操作引导", size: 13.5, weight: .semibold, color: .labelColor)
        detailStack.addArrangedSubview(stepsHeader)

        for step in eval.steps {
            let stepCard = buildStepCard(step)
            detailStack.addArrangedSubview(stepCard)
            stepCard.widthAnchor.constraint(equalTo: detailStack.widthAnchor, constant: -20).isActive = true
        }

        // 4. Tailored Proxy Rules Card (except devAndSafety)
        if eval.scenario != .devAndSafety {
            let proxyCard = buildProxyRuleCard(for: eval.scenario)
            detailStack.addArrangedSubview(proxyCard)
            proxyCard.widthAnchor.constraint(equalTo: detailStack.widthAnchor, constant: -20).isActive = true
        }

        // 5. Pitfalls & Rollback Card
        if !eval.pitfalls.isEmpty {
            let pitfallCard = GlassCardView(cornerRadius: 14)
            let pStack = NSStackView()
            pStack.translatesAutoresizingMaskIntoConstraints = false
            pStack.orientation = .vertical
            pStack.alignment = .leading
            pStack.spacing = 7
            pStack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
            pStack.addArrangedSubview(makeLabel("常见坑点与安全边界", size: 13.5, weight: .semibold, color: .systemOrange))
            for note in eval.pitfalls {
                let lbl = makeWrappingLabel("• \(note)", size: 11.5, color: .secondaryLabelColor)
                pStack.addArrangedSubview(lbl)
                lbl.widthAnchor.constraint(equalTo: pStack.widthAnchor, constant: -32).isActive = true
            }
            pitfallCard.addSubview(pStack)
            NSLayoutConstraint.activate([
                pStack.leadingAnchor.constraint(equalTo: pitfallCard.leadingAnchor),
                pStack.trailingAnchor.constraint(equalTo: pitfallCard.trailingAnchor),
                pStack.topAnchor.constraint(equalTo: pitfallCard.topAnchor),
                pStack.bottomAnchor.constraint(equalTo: pitfallCard.bottomAnchor),
            ])
            detailStack.addArrangedSubview(pitfallCard)
            pitfallCard.widthAnchor.constraint(equalTo: detailStack.widthAnchor, constant: -20).isActive = true
        }
        _ = snap
    }

    private func buildCheckRow(_ item: ScenarioCheckItem) -> NSView {
        let wrap = NSStackView()
        wrap.orientation = .vertical
        wrap.alignment = .leading
        wrap.spacing = 3

        let top = NSStackView()
        top.orientation = .horizontal
        top.alignment = .centerY
        top.spacing = 8

        let (sym, tint): (String, NSColor)
        switch item.status {
        case .pass: (sym, tint) = ("checkmark.circle.fill", .systemGreen)
        case .warning: (sym, tint) = ("exclamationmark.triangle.fill", .systemOrange)
        case .fail: (sym, tint) = ("xmark.circle.fill", .systemRed)
        case .pending: (sym, tint) = ("clock.fill", .secondaryLabelColor)
        case .info: (sym, tint) = ("info.circle.fill", .controlAccentColor)
        }
        let icon = NSImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let img = NSImage(systemSymbolName: sym, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
        img?.isTemplate = true
        icon.image = img
        icon.contentTintColor = tint

        let titleLbl = makeLabel(item.title, size: 12, weight: .semibold, color: .labelColor)
        let valLbl = makeWrappingLabel(item.value, size: 11.5, color: item.status == .fail ? .systemRed : .secondaryLabelColor)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        top.addArrangedSubview(icon)
        top.addArrangedSubview(titleLbl)
        top.addArrangedSubview(spacer)
        top.addArrangedSubview(valLbl)
        wrap.addArrangedSubview(top)
        top.widthAnchor.constraint(equalTo: wrap.widthAnchor).isActive = true

        if let hint = item.hint, !hint.isEmpty {
            let hintLbl = makeWrappingLabel(hint, size: 11, color: .tertiaryLabelColor)
            wrap.addArrangedSubview(hintLbl)
            hintLbl.widthAnchor.constraint(equalTo: wrap.widthAnchor).isActive = true
        }
        return wrap
    }

    private func buildStepCard(_ step: ScenarioStep) -> NSView {
        let card = GlassCardView(cornerRadius: 14)
        let stack = NSStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)

        let head = NSStackView()
        head.orientation = .horizontal
        head.alignment = .centerY
        head.spacing = 8

        let numText = step.completed == true ? "✓" : "\(step.number)"
        let numTint: NSColor = step.completed == true ? .systemGreen : .controlAccentColor
        let numPill = GlassBadgePill(text: numText, tint: numTint, fontSize: 11)
        let titleLbl = makeWrappingLabel(step.title, size: 13, weight: .semibold, color: .labelColor)
        head.addArrangedSubview(numPill)
        head.addArrangedSubview(titleLbl)

        let detailLbl = makeWrappingLabel(step.detail, size: 11.5, color: .secondaryLabelColor)

        stack.addArrangedSubview(head)
        stack.addArrangedSubview(detailLbl)
        head.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true
        detailLbl.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true

        if !step.actions.isEmpty {
            let btnRow = NSStackView()
            btnRow.orientation = .horizontal
            btnRow.alignment = .centerY
            btnRow.spacing = 8
            for act in step.actions {
                btnRow.addArrangedSubview(makeActionButton(act))
            }
            stack.addArrangedSubview(btnRow)
        }

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])
        return card
    }

    private func buildProxyRuleCard(for scenario: ScenarioID) -> NSView {
        let card = GlassCardView(cornerRadius: 14)
        let stack = NSStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)

        let top = NSStackView()
        top.orientation = .horizontal
        top.alignment = .centerY
        top.spacing = 8
        let title = makeLabel("该场景专属代理规则（按客户端生成）", size: 13, weight: .semibold, color: .labelColor)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let seg = NSSegmentedControl(
            labels: ProxyClientKind.allCases.map(\.shortName),
            trackingMode: .selectOne,
            target: self,
            action: #selector(proxyClientSegmentChanged(_:))
        )
        seg.selectedSegment = ProxyClientKind.allCases.firstIndex(of: selectedProxyClient) ?? 0
        seg.controlSize = .small

        let copyBtn = GlassPillButton(title: "复制规则", symbol: "doc.on.doc", style: .primaryAccent, height: 26, fontSize: 11) { [weak self] in
            guard let self else { return }
            let text = ProxyRuleGenerator.generate(client: self.selectedProxyClient, scenarios: [scenario])
            self.copyToPasteboard(text, toast: "已复制 \(self.selectedProxyClient.shortName) 专属代理规则")
        }

        top.addArrangedSubview(title)
        top.addArrangedSubview(spacer)
        top.addArrangedSubview(seg)
        top.addArrangedSubview(copyBtn)

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false

        let tv = NSTextView()
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        tv.textColor = .secondaryLabelColor
        tv.textContainerInset = NSSize(width: 8, height: 8)
        tv.string = ProxyRuleGenerator.generate(client: selectedProxyClient, scenarios: [scenario])
        tv.isHorizontallyResizable = false
        tv.isVerticallyResizable = true
        tv.autoresizingMask = [.width]
        scroll.documentView = tv
        rulePreviewTextView = tv

        let codeWell = NSView()
        codeWell.translatesAutoresizingMaskIntoConstraints = false
        codeWell.wantsLayer = true
        codeWell.layer?.cornerRadius = 10
        codeWell.layer?.cornerCurve = .continuous
        let isDark = window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        codeWell.layer?.backgroundColor = (isDark ? NSColor.black.withAlphaComponent(0.28) : NSColor.black.withAlphaComponent(0.04)).cgColor
        codeWell.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: codeWell.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: codeWell.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: codeWell.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: codeWell.bottomAnchor),
            codeWell.heightAnchor.constraint(equalToConstant: 148),
        ])

        stack.addArrangedSubview(top)
        stack.addArrangedSubview(codeWell)
        top.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true
        codeWell.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])
        return card
    }

    private func makeActionButton(_ action: StepAction) -> GlassPillButton {
        switch action {
        case .launchOrDownloadMacGPS:
            let installed = currentSnapshot?.macGPSInstalledPath != nil
            return GlassPillButton(
                title: installed ? "打开 MacGPS" : "下载 MacGPS",
                symbol: installed ? "location.fill" : "arrow.down.circle",
                style: .primaryAccent,
                height: 28,
                fontSize: 11.5
            ) { [weak self] in
                self?.launchOrDownloadMacGPS()
            }
        case .openURL(let label, let urlString):
            return GlassPillButton(title: label, symbol: "arrow.up.right.square", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                self?.openURL(urlString, toast: "已在浏览器打开链接")
            }
        case .openSystemSettings(let label, let urlString):
            return GlassPillButton(title: label, symbol: "gearshape", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                self?.openURL(urlString, toast: "已打开系统设置")
            }
        case .copyCommand(let label, let command, let toast):
            return GlassPillButton(title: label, symbol: "terminal", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                self?.copyToPasteboard(command, toast: toast)
            }
        case .copyProxyRules(let label, let scenarios):
            return GlassPillButton(title: label, symbol: "doc.on.doc", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                guard let self else { return }
                let text = ProxyRuleGenerator.generate(client: self.selectedProxyClient, scenarios: scenarios)
                self.copyToPasteboard(text, toast: "已复制 \(self.selectedProxyClient.shortName) 专属代理规则")
            }
        case .refreshPCCDaemons:
            return GlassPillButton(title: "刷新 PCC 服务（免 sudo）", symbol: "network", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                self?.refreshPCCDaemons()
            }
        case .copyAIPrompt(let label, let scenario):
            return GlassPillButton(title: label, symbol: "sparkles", style: .secondary, height: 28, fontSize: 11.5) { [weak self] in
                self?.copyAIPrompt(for: scenario)
            }
        }
    }

    // MARK: - Actions

    @objc private func proxyClientSegmentChanged(_ sender: NSSegmentedControl) {
        let idx = sender.selectedSegment
        guard idx >= 0, idx < ProxyClientKind.allCases.count else { return }
        selectedProxyClient = ProxyClientKind.allCases[idx]
        rulePreviewTextView?.string = ProxyRuleGenerator.generate(client: selectedProxyClient, scenarios: [selectedScenario])
    }

    @objc private func refreshClicked() { refreshAllDiagnostics() }
    @objc private func copyAIPromptGlobalClicked() { copyAIPrompt(for: selectedScenario) }
    @objc private func copyReportGlobalClicked() { copyDiagnosticReport() }
    @objc private func openWebGuideClicked() { openURL(LocalSystemInspector.webGuideURL, toast: "已打开网页版交互指南") }
    @objc private func launchOrDownloadMacGPSClicked() { launchOrDownloadMacGPS() }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "Mac外区伴侣（MacOverseas）v\(appVersionString)"
        alert.informativeText = """
        大陆 Mac 外区生态体检与场景引导伴侣。

        • 全程只读读取硬件区码、SIP、语言、countryd 与网络探针（无需管理员密码）
        • 覆盖 Siri AI / Apple 智能、ChatGPT 扩展、Apple News、国际版地图 3D、Spotlight、iCloud+ Private Relay、媒体全家桶与开发调试 8 大场景
        • 与 MacGPS（Mac位置修改）清晰解耦配合，完美替代老旧繁琐的 wloc

        开源仓库：\(LocalSystemInspector.projectHomeURL)
        """
        alert.addButton(withTitle: "好的")
        alert.addButton(withTitle: "打开 GitHub 仓库")
        alert.beginSheetModal(for: window) { [weak self] resp in
            if resp == .alertSecondButtonReturn {
                self?.openURL(LocalSystemInspector.projectHomeURL, toast: "已打开 MacOverseas GitHub 仓库")
            }
        }
    }

    private func launchOrDownloadMacGPS() {
        if let path = LocalSystemInspector.findMacGPSAppPath() {
            let url = URL(fileURLWithPath: path)
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, err in
                DispatchQueue.main.async {
                    if err == nil {
                        self?.showToast("已启动 MacGPS（Mac位置修改）")
                    } else {
                        self?.openURL(LocalSystemInspector.macGPSReleaseURL, toast: "启动失败，已打开 MacGPS 下载页")
                    }
                }
            }
        } else {
            openURL(LocalSystemInspector.macGPSReleaseURL, toast: "未检测到 MacGPS，已打开 GitHub 下载页")
        }
    }

    private func refreshPCCDaemons() {
        showToast("正在刷新用户级 Siri / PCC 中继服务…")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let uid = getuid()
            let services = [
                "gui/\(uid)/com.apple.privatecloudcomputed",
                "gui/\(uid)/com.apple.networkserviceproxy",
                "gui/\(uid)/com.apple.swtransparencyd",
            ]
            var restarted = 0
            for svc in services {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
                proc.arguments = ["kickstart", "-k", svc]
                proc.standardOutput = Pipe()
                proc.standardError = Pipe()
                if (try? proc.run()) != nil {
                    proc.waitUntilExit()
                    if proc.terminationStatus == 0 { restarted += 1 }
                }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.refreshAllDiagnostics()
                if restarted > 0 {
                    self.showToast("已刷新 \(restarted) 项 Siri/PCC 服务（若报限流请稍等勿连点）")
                } else {
                    self.showToast("本机暂未找到可刷新的 PCC 服务")
                }
            }
        }
    }

    private func copyDiagnosticReport() {
        guard let snap = currentSnapshot else { return }
        let report = CompanionPromptGenerator.diagnosticReport(snapshot: snap, appVersion: appVersionString)
        copyToPasteboard(report, toast: "已复制脱敏体检报告（不含个人坐标与 IP）")
    }

    private func copyAIPrompt(for scenario: ScenarioID) {
        guard let snap = currentSnapshot else { return }
        let prompt = CompanionPromptGenerator.aiTroubleshootingPrompt(
            snapshot: snap,
            focusScenario: scenario,
            appVersion: appVersionString
        )
        copyToPasteboard(prompt, toast: "已复制 AI 排障提示词（\(scenario.title)），粘贴给本机 AI Agent 即可")
    }

    private func copyToPasteboard(_ text: String, toast: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast(toast)
    }

    private func openURL(_ urlString: String, toast: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
        showToast(toast)
    }

    private func showToast(_ text: String) {
        toastTimer?.cancel()
        toastLabel.stringValue = text
        toastSurface.alphaValue = 0
        toastSurface.isHidden = false
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            toastSurface.animator().alphaValue = 1
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                self.toastSurface.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                self?.toastSurface.isHidden = true
            })
        }
        toastTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    // MARK: - Helpers

    private func readinessAppearance(_ r: ScenarioReadiness, loading: Bool) -> (String, NSColor) {
        if loading && r != .infoOnly { return ("检测中", .secondaryLabelColor) }
        switch r {
        case .ready: return ("✓ 已就绪", .systemGreen)
        case .almostReady(let n): return ("差 \(n) 项", .systemOrange)
        case .needsSetup(let n): return ("待配 \(n) 项", .systemOrange)
        case .infoOnly: return ("指南", .controlAccentColor)
        }
    }

    private func makeLabel(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSTextField {
        let lbl = NSTextField(labelWithString: text)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.font = .systemFont(ofSize: size, weight: weight)
        lbl.textColor = color
        return lbl
    }

    private func makeWrappingLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor) -> NSTextField {
        let lbl = NSTextField(wrappingLabelWithString: text)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.font = .systemFont(ofSize: size, weight: weight)
        lbl.textColor = color
        lbl.isSelectable = false
        return lbl
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
