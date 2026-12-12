import Darwin
import Foundation
import IOKit
import SystemConfiguration

// MARK: - Core Enums & Models

enum DeviceRegionClass: Equatable {
    case chinaMainland(code: String)
    case overseas(code: String)
    case unknown

    var displayLabel: String {
        switch self {
        case .chinaMainland(let code): return "国行机型（\(code)）"
        case .overseas(let code): return "海外/已伪装区码（\(code)）"
        case .unknown: return "未能读取销售区码"
        }
    }

    var isChinaMainland: Bool {
        if case .chinaMainland = self { return true }
        return false
    }
}

struct SIPStatusInfo: Equatable {
    let rawSummary: String
    let isEnabled: Bool
    let isCustom: Bool
    let kextSigningDisabled: Bool
}

enum ProxyModeKind: Equatable {
    case systemProxyOnly
    case tunActive
    case tunAndSystemProxy
    case directOrRouter

    var label: String {
        switch self {
        case .systemProxyOnly: return "仅系统 HTTP/SOCKS 代理（未开 TUN）"
        case .tunActive: return "已开启 TUN / 增强模式"
        case .tunAndSystemProxy: return "已开 TUN + 系统代理双开"
        case .directOrRouter: return "直连或旁路由透明网关"
        }
    }
}

enum ActiveTileGroupStatus: Equatable {
    case missing
    case chinaAutoNavi
    case international
    case unknown(sizeBytes: Int)

    var label: String {
        switch self {
        case .missing: return "未生成瓦片配置"
        case .chinaAutoNavi: return "高德国内服"
        case .international: return "国际服正常"
        case .unknown(let sz): return "已生成（\(sz)B）"
        }
    }
}

enum ProxyClientKind: String, CaseIterable, Equatable {
    case clashMihomo = "Clash Verge / Mihomo"
    case surge = "Surge for Mac"
    case shadowrocket = "Shadowrocket / Stash / Loon"
    case routerTransparent = "软路由 / 旁路由透明网关"

    var shortName: String {
        switch self {
        case .clashMihomo: return "Clash / Mihomo"
        case .surge: return "Surge Mac"
        case .shadowrocket: return "Shadowrocket / Loon"
        case .routerTransparent: return "旁路由"
        }
    }
}

enum ScenarioID: String, CaseIterable, Equatable {
    case appleIntelligence = "apple_intelligence"
    case chatgptExtension = "chatgpt_extension"
    case appleNews = "apple_news"
    case intlMaps = "intl_maps"
    case spotlightWeather = "spotlight_weather"
    case privateRelay = "private_relay"
    case mediaSuite = "media_suite"
    case devAndSafety = "dev_and_safety"

    var title: String {
        switch self {
        case .appleIntelligence: return "Siri AI / Apple 智能"
        case .chatgptExtension: return "Siri ChatGPT 扩展"
        case .appleNews: return "Apple News & News+"
        case .intlMaps: return "国际版苹果地图 & 3D"
        case .spotlightWeather: return "聚焦搜索与国际天气"
        case .privateRelay: return "iCloud+ 私密代理"
        case .mediaSuite: return "TV+ / 图书 / 播客 / 健身"
        case .devAndSafety: return "开发调试与安全回退"
        }
    }

    var subtitle: String {
        switch self {
        case .appleIntelligence: return "写作工具、Image Playground、照片消除扩图与新版 Siri"
        case .chatgptExtension: return "让 Siri 无缝转交 OpenAI 处理联网查询与深度写作"
        case .appleNews: return "解锁美/英/加/澳区 Apple News，支持保留中文系统界面"
        case .intlMaps: return "去除高德标志，解锁 3D 精美城市、Look Around 街景与全球公交"
        case .spotlightWeather: return "恢复海外版 Spotlight 知识建议、Wiki 卡片与精细气象雷达"
        case .privateRelay: return "在非云上贵州外区 Apple ID 下启用 Safari 双跳隐私中继"
        case .mediaSuite: return "畅享 Apple TV+、外区 Apple Books、播客榜单与 Fitness+"
        case .devAndSafety: return "CoreLocation 定位调试、iPhone 镜像兼容性与系统升级前安全还原"
        }
    }

    var sfSymbol: String {
        switch self {
        case .appleIntelligence: return "sparkles"
        case .chatgptExtension: return "bubble.left.and.text.bubble.right.fill"
        case .appleNews: return "newspaper.fill"
        case .intlMaps: return "map.fill"
        case .spotlightWeather: return "cloud.sun.fill"
        case .privateRelay: return "shield.lefthalf.filled"
        case .mediaSuite: return "play.tv.fill"
        case .devAndSafety: return "wrench.and.screwdriver.fill"
        }
    }

    var needsMacGPSLabel: String {
        switch self {
        case .appleIntelligence, .chatgptExtension: return "推荐 MacGPS 替代 wloc"
        case .appleNews, .intlMaps: return "核心依赖 MacGPS"
        case .spotlightWeather: return "推荐 MacGPS"
        case .privateRelay, .mediaSuite: return "可选辅助"
        case .devAndSafety: return "核心工具 MacGPS"
        }
    }

    var sipRequirementLabel: String {
        switch self {
        case .appleIntelligence, .chatgptExtension: return "仅国行 CH/A 需调 SIP（外版免）"
        case .appleNews, .intlMaps, .spotlightWeather, .privateRelay, .mediaSuite, .devAndSafety:
            return "无需关闭 SIP"
        }
    }
}

enum CheckItemStatus: Equatable {
    case pass
    case warning
    case fail
    case pending
    case info
}

struct ScenarioCheckItem: Equatable {
    let title: String
    let value: String
    let status: CheckItemStatus
    let hint: String?
}

enum StepAction: Equatable {
    case launchOrDownloadMacGPS
    case openURL(label: String, urlString: String)
    case openSystemSettings(label: String, urlString: String)
    case copyCommand(label: String, command: String, toast: String)
    case copyProxyRules(label: String, scenarios: [ScenarioID])
    case refreshPCCDaemons
    case copyAIPrompt(label: String, scenario: ScenarioID)
}

struct ScenarioStep: Equatable {
    let number: Int
    let title: String
    let detail: String
    let completed: Bool?
    let actions: [StepAction]
}

enum ScenarioReadiness: Equatable {
    case ready
    case almostReady(remaining: Int)
    case needsSetup(remaining: Int)
    case infoOnly

    var badgeText: String {
        switch self {
        case .ready: return "已就绪"
        case .almostReady(let n): return "差 \(n) 项"
        case .needsSetup(let n): return "待配置 \(n) 项"
        case .infoOnly: return "指南"
        }
    }
}

struct ScenarioEvaluation: Equatable {
    let scenario: ScenarioID
    let readiness: ScenarioReadiness
    let summary: String
    let checks: [ScenarioCheckItem]
    let steps: [ScenarioStep]
    let pitfalls: [String]
}

// MARK: - Live Snapshot & Parsers

struct NetworkProbeSnapshot: Equatable {
    let pepGcc: String?
    let mapsTileReachable: Bool?
    let siriReachable: Bool?
    let pccRelayReachable: Bool?
    let chatgptReachable: Bool?
    let privateRelayReachable: Bool?
    let fakeIPDetected: Bool
    let proxyMode: ProxyModeKind

    static let empty = NetworkProbeSnapshot(
        pepGcc: nil,
        mapsTileReachable: nil,
        siriReachable: nil,
        pccRelayReachable: nil,
        chatgptReachable: nil,
        privateRelayReachable: nil,
        fakeIPDetected: false,
        proxyMode: .directOrRouter
    )
}

struct SystemEnvironmentSnapshot: Equatable {
    let hardwareModel: String
    let architecture: String
    let isAppleSilicon: Bool
    let osVersionString: String
    let regionClass: DeviceRegionClass
    let sip: SIPStatusInfo
    let hasRegionSpoofKext: Bool
    let amfiBypassDetected: Bool
    let macGPSInstalledPath: String?
    let primaryLanguage: String
    let localeIdentifier: String
    let systemRegionCode: String
    let countrydPresent: Bool
    let countrydLocked: Bool
    let countrydCombined: [String]
    let countrydWiFi: [String]
    let countrydGeoIP: [String]
    let geoServicesCountryCode: String?
    let tileGroupStatus: ActiveTileGroupStatus
    let probes: NetworkProbeSnapshot
}

enum CompanionParsers {
    static let newsSupportedRegions: Set<String> = ["US", "GB", "CA", "AU"]

    static func classifyRegionInfo(_ rawCode: String?) -> DeviceRegionClass {
        guard let rawCode else { return .unknown }
        let cleaned = rawCode
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !cleaned.isEmpty else { return .unknown }
        if cleaned == "CH/A" || cleaned == "CH" || cleaned.hasPrefix("CH/") {
            return .chinaMainland(code: cleaned)
        }
        return .overseas(code: cleaned)
    }

    static func parseCSRUtilOutput(_ output: String) -> SIPStatusInfo {
        let lower = output.lowercased()
        let firstLine = output
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown"
        let isCustom = lower.contains("custom configuration")
        let isDisabled = lower.contains("status: disabled")
        let isEnabled = lower.contains("status: enabled")
        let kextDisabled = isDisabled || lower.contains("kext signing: disabled")
        return SIPStatusInfo(
            rawSummary: firstLine,
            isEnabled: isEnabled,
            isCustom: isCustom,
            kextSigningDisabled: kextDisabled
        )
    }

    static func classifyProxyMode(
        httpEnabled: Bool,
        httpsEnabled: Bool,
        socksEnabled: Bool,
        pacEnabled: Bool,
        activeIPv4UtunCount: Int
    ) -> ProxyModeKind {
        let hasSystemProxy = httpEnabled || httpsEnabled || socksEnabled || pacEnabled
        if activeIPv4UtunCount > 0 {
            return hasSystemProxy ? .tunAndSystemProxy : .tunActive
        }
        if hasSystemProxy { return .systemProxyOnly }
        return .directOrRouter
    }

    static func isFakeIPv4(_ address: String) -> Bool {
        let parts = address.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        guard parts.count == 4,
              let a = Int(parts[0]), let b = Int(parts[1]),
              let c = Int(parts[2]), let d = Int(parts[3]),
              (0...255).contains(c), (0...255).contains(d) else { return false }
        return a == 198 && (b == 18 || b == 19)
    }

    static func extractRegionCode(from localeIdentifier: String) -> String {
        let loc = Locale(identifier: localeIdentifier)
        if #available(macOS 13.0, *) {
            return loc.region?.identifier.uppercased() ?? ""
        } else {
            return (loc.regionCode ?? "").uppercased()
        }
    }

    static func inspectActiveTileGroup(data: Data?) -> ActiveTileGroupStatus {
        guard let data, !data.isEmpty else { return .missing }
        let hasCN = data.range(of: Data("gspe19-cn-ssl".utf8)) != nil
            || data.range(of: Data("gspe21-cn-ssl".utf8)) != nil
            || data.range(of: Data("autonavi".utf8)) != nil
        if hasCN { return .chinaAutoNavi }
        let hasIntl = data.range(of: Data("gspe19-ssl.ls.apple.com".utf8)) != nil
            || data.range(of: Data("gspe35-ssl.ls.apple.com".utf8)) != nil
            || data.range(of: Data("gspe79-ssl.ls.apple.com".utf8)) != nil
        if hasIntl { return .international }
        return .unknown(sizeBytes: data.count)
    }

    static func parseCountrydData(_ data: Data) -> (combined: [String], wifi: [String], geoIP: [String])? {
        guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let root = obj as? [String: Any],
              let objects = root["$objects"] as? [Any] else { return nil }
        func extractUID(_ value: Any?) -> Int? {
            guard let value else { return nil }
            if let dict = value as? [String: Any], let n = dict["CF$UID"] as? Int { return n }
            let s = String(describing: value)
            guard let range = s.range(of: #"value\s*=\s*(\d+)"#, options: .regularExpression) else { return nil }
            return Int(s[range].filter { $0.isASCII && $0.isNumber })
        }
        guard let top = root["$top"] as? [String: Any],
              let rootIdx = extractUID(top["root"]),
              rootIdx >= 0, rootIdx < objects.count,
              let topDict = objects[rootIdx] as? [String: Any] else { return nil }
        func readList(_ key: String) -> [String] {
            guard let arrIdx = extractUID(topDict[key]), arrIdx > 0, arrIdx < objects.count,
                  let arrDict = objects[arrIdx] as? [String: Any],
                  let nsObjs = arrDict["NS.objects"] as? [Any] else { return [] }
            return nsObjs.compactMap { elem -> String? in
                guard let estIdx = extractUID(elem), estIdx > 0, estIdx < objects.count,
                      let est = objects[estIdx] as? [String: Any],
                      let ccIdx = extractUID(est["CountryCode"]), ccIdx > 0, ccIdx < objects.count,
                      let cc = objects[ccIdx] as? String else { return nil }
                return cc
            }
        }
        return (
            combined: readList("CombinedEstimate"),
            wifi: readList("LocalCountryEstimatesWiFiAPs"),
            geoIP: readList("LocalCountryEstimatesGeoIP")
        )
    }

    static func parseGeoServicesDirectStore(_ data: Data) -> String? {
        guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let root = obj as? [String: Any],
              let sourced = root["DeviceCountryCodeSourced"] as? [String: Any],
              let cc = sourced["cc"] as? String else { return nil }
        return cc
    }
}

// MARK: - Read-Only Local Environment Reader (Zero sudo)

enum LocalSystemInspector {
    static let macGPSReleaseURL = "https://github.com/chuupiAye/macgps/releases"
    static let enableMacosAIURL = "https://github.com/SkyBlue997/enableMacosAI"
    static let projectHomeURL = "https://github.com/chuupiAye/mac-overseas"
    static let webGuideURL = "https://chuupiaye.github.io/mac-overseas/"

    static func readSnapshot(probes: NetworkProbeSnapshot) -> SystemEnvironmentSnapshot {
        let model = readIOPlatformString(key: "model") ?? "Mac"
        let regionInfo = readIOPlatformString(key: "region-info")
        let regionClass = CompanionParsers.classifyRegionInfo(regionInfo)

        #if arch(arm64)
        let arch = "Apple Silicon (arm64)"
        let isArm64 = true
        #else
        let arch = "Intel (x86_64)"
        let isArm64 = false
        #endif

        let sipOutput = runReadOnlyCommand("/usr/bin/csrutil", args: ["status"]) ?? ""
        let sip = CompanionParsers.parseCSRUtilOutput(sipOutput)

        let bootArgs = runReadOnlyCommand("/usr/sbin/nvram", args: ["boot-args"]) ?? ""
        let amfiBypass = bootArgs.contains("amfi_get_out_of_my_way=1")

        let hasSpoofKext = FileManager.default.fileExists(atPath: "/Library/Extensions/RegionSpoof.kext")
        let macGPSPath = findMacGPSAppPath()

        let globalDomain = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)
        let globalLocale = globalDomain?["AppleLocale"] as? String
        let localeID = (globalLocale?.isEmpty == false ? globalLocale! : Locale.current.identifier)
        let regionCode = CompanionParsers.extractRegionCode(from: localeID)
        let primaryLang = (globalDomain?["AppleLanguages"] as? [String])?.first ?? Locale.preferredLanguages.first ?? ""

        let countrydPath = "/private/var/db/com.apple.countryd/countryCodeCache.plist"
        var st = stat()
        let present = lstat(countrydPath, &st) == 0 && (st.st_mode & S_IFMT) == S_IFREG
        let locked = present && (st.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE)) != 0
        var combined: [String] = []
        var wifi: [String] = []
        var geoIP: [String] = []
        if present, let data = try? Data(contentsOf: URL(fileURLWithPath: countrydPath)),
           let parsed = CompanionParsers.parseCountrydData(data) {
            combined = parsed.combined
            wifi = parsed.wifi
            geoIP = parsed.geoIP
        }

        let geoBase = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Caches/GeoServices")
        let geoCC = (try? Data(contentsOf: URL(fileURLWithPath: (geoBase as NSString).appendingPathComponent("DirectReadConfigStore.plist"))))
            .flatMap(CompanionParsers.parseGeoServicesDirectStore)
        let tileStatus = CompanionParsers.inspectActiveTileGroup(
            data: try? Data(contentsOf: URL(fileURLWithPath: (geoBase as NSString).appendingPathComponent("ActiveTileGroup.pbd")))
        )

        return SystemEnvironmentSnapshot(
            hardwareModel: model,
            architecture: arch,
            isAppleSilicon: isArm64,
            osVersionString: ProcessInfo.processInfo.operatingSystemVersionString,
            regionClass: regionClass,
            sip: sip,
            hasRegionSpoofKext: hasSpoofKext,
            amfiBypassDetected: amfiBypass,
            macGPSInstalledPath: macGPSPath,
            primaryLanguage: primaryLang,
            localeIdentifier: localeID,
            systemRegionCode: regionCode,
            countrydPresent: present,
            countrydLocked: locked,
            countrydCombined: combined,
            countrydWiFi: wifi,
            countrydGeoIP: geoIP,
            geoServicesCountryCode: geoCC,
            tileGroupStatus: tileStatus,
            probes: probes
        )
    }

    static func findMacGPSAppPath() -> String? {
        let candidates = [
            "/Applications/Mac位置修改.app",
            "/Applications/MacGPS.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Mac位置修改.app"),
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/MacGPS.app"),
        ]
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            return path
        }
        return nil
    }

    static func detectProxyMode() -> ProxyModeKind {
        var httpOn = false
        var httpsOn = false
        var socksOn = false
        var pacOn = false
        if let dict = SCDynamicStoreCopyProxies(nil) as? [String: Any] {
            httpOn = (dict[kSCPropNetProxiesHTTPEnable as String] as? Int ?? 0) != 0
            httpsOn = (dict[kSCPropNetProxiesHTTPSEnable as String] as? Int ?? 0) != 0
            socksOn = (dict[kSCPropNetProxiesSOCKSEnable as String] as? Int ?? 0) != 0
            pacOn = (dict[kSCPropNetProxiesProxyAutoConfigEnable as String] as? Int ?? 0) != 0
        }

        var proxyUtunCount = 0
        var primaryIfName: String?
        if let store = SCDynamicStoreCreate(nil, "MacOverseas" as CFString, nil, nil),
           let ipv4Dict = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
           let primary = ipv4Dict["PrimaryInterface"] as? String {
            primaryIfName = primary
            if primary.hasPrefix("utun") { proxyUtunCount += 1 }
        }
        var addrs: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&addrs) == 0, let first = addrs {
            defer { freeifaddrs(addrs) }
            var cursor: UnsafeMutablePointer<ifaddrs>? = first
            while let ptr = cursor {
                let ifa = ptr.pointee
                let flags = Int32(ifa.ifa_flags)
                let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
                if isUp, let namePtr = ifa.ifa_name, let sa = ifa.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) {
                    let name = String(cString: namePtr)
                    if name.hasPrefix("utun") && name != primaryIfName {
                        var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                        var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        if inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                            let ipStr = String(cString: buf)
                            if CompanionParsers.isFakeIPv4(ipStr) {
                                proxyUtunCount += 1
                            }
                        }
                    }
                }
                cursor = ifa.ifa_next
            }
        }
        return CompanionParsers.classifyProxyMode(
            httpEnabled: httpOn,
            httpsEnabled: httpsOn,
            socksEnabled: socksOn,
            pacEnabled: pacOn,
            activeIPv4UtunCount: proxyUtunCount
        )
    }

    private static func readIOPlatformString(key: String) -> String? {
        let matching = IOServiceMatching("IOPlatformExpertDevice")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let prop = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        if let str = prop as? String {
            return str.replacingOccurrences(of: "\0", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let data = prop as? Data {
            let trimmed = data.prefix(while: { $0 != 0 })
            return String(decoding: trimmed, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    private static func runReadOnlyCommand(_ path: String, args: [String]) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let out = Pipe()
        proc.standardOutput = out
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            return String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        } catch {
            return nil
        }
    }
}

// MARK: - Tailored Proxy Rule Generator

enum ProxyRuleGenerator {
    static func generate(
        client: ProxyClientKind,
        scenarios: [ScenarioID],
        proxyGroup: String = "PROXY"
    ) -> String {
        let set = Set(scenarios.isEmpty ? ScenarioID.allCases : scenarios)
        let group = proxyGroup.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "PROXY" : proxyGroup
        var domainLines: [(section: String, rules: [String])] = []

        if set.contains(.appleNews) || set.contains(.intlMaps) || set.contains(.appleIntelligence) || set.contains(.spotlightWeather) {
            domainLines.append((
                "Apple 地图 / 定位 / 地理配置（去高德标 & 防黑格）",
                ["DOMAIN-SUFFIX,ls.apple.com,\(group)"]
            ))
        }
        if set.contains(.appleNews) {
            domainLines.append((
                "Apple News & News+",
                [
                    "DOMAIN-SUFFIX,news-edge.apple.com,\(group)",
                    "DOMAIN-SUFFIX,news-events.apple.com,\(group)",
                    "DOMAIN-SUFFIX,apple.news,\(group)",
                ]
            ))
        }
        if set.contains(.appleIntelligence) || set.contains(.chatgptExtension) || set.contains(.spotlightWeather) {
            domainLines.append((
                "Siri / Spotlight 联网建议 / Apple Intelligence PCC 私有云中继",
                [
                    "DOMAIN,guzzoni.apple.com,\(group)",
                    "DOMAIN-SUFFIX,smoot.apple.com,\(group)",
                    "DOMAIN-SUFFIX,siri.apple.com,\(group)",
                    "DOMAIN-SUFFIX,cp4.cloudflare.com,\(group)",
                    "DOMAIN-SUFFIX,apple-relay.apple.com,\(group)",
                    "DOMAIN-SUFFIX,apple-relay.cloudflare.com,\(group)",
                    "DOMAIN-SUFFIX,apple-relay.fastly-edge.com,\(group)",
                    "DOMAIN-SUFFIX,apple-relay.mask.apple-dns.net,\(group)",
                ]
            ))
        }
        if set.contains(.privateRelay) || set.contains(.appleIntelligence) {
            domainLines.append((
                "iCloud Private Relay / OHTTP 隐私中继",
                [
                    "DOMAIN-SUFFIX,mask.icloud.com,\(group)",
                    "DOMAIN-SUFFIX,mask-h2.icloud.com,\(group)",
                    "DOMAIN-SUFFIX,mask-api.icloud.com,\(group)",
                    "DOMAIN-SUFFIX,mask-api.fe.apple-dns.net,\(group)",
                    "DOMAIN-SUFFIX,mask.apple-dns.net,\(group)",
                    "DOMAIN-SUFFIX,mask-t.apple-dns.net,\(group)",
                ]
            ))
        }
        if set.contains(.chatgptExtension) {
            domainLines.append((
                "Siri ChatGPT 扩展（OpenAI，需避开香港/大陆节点）",
                [
                    "DOMAIN-SUFFIX,openai.com,\(group)",
                    "DOMAIN-SUFFIX,chatgpt.com,\(group)",
                    "DOMAIN-SUFFIX,oaiusercontent.com,\(group)",
                ]
            ))
        }
        if set.contains(.mediaSuite) {
            domainLines.append((
                "Apple TV+ / Books / Podcasts / Fitness+",
                [
                    "DOMAIN-SUFFIX,tv.apple.com,\(group)",
                    "DOMAIN-SUFFIX,uts-api.itunes.apple.com,\(group)",
                    "DOMAIN-SUFFIX,books.apple.com,\(group)",
                    "DOMAIN-SUFFIX,podcasts.apple.com,\(group)",
                    "DOMAIN-SUFFIX,fitness.apple.com,\(group)",
                ]
            ))
        }

        let processes = [
            "PROCESS-NAME,assistantd,\(group)",
            "PROCESS-NAME,Siri,\(group)",
            "PROCESS-NAME,SiriPreferenceExtension,\(group)",
            "PROCESS-NAME,BlackPowderInferenceExtension,\(group)",
            "PROCESS-NAME,generativeexperiencesd,\(group)",
            "PROCESS-NAME,modelmanagerd,\(group)",
        ]

        var out: [String] = []
        switch client {
        case .clashMihomo:
            out.append("# Mac外区伴侣 · Clash Verge Rev / Mihomo 规则片段")
            out.append("# 1. 放到所有 DIRECT / Apple-CN / GEOSITE,apple-cn / IP-CIDR,17.0.0.0/8 / GEOIP,CN 之前")
            out.append("# 2. 开启 TUN 模式，节点开启 udp: true，且关闭任何旧版 wloc 残留的 Apple MITM 解密")
            out.append("rules:")
            for block in domainLines {
                out.append("  # \(block.section)")
                for r in block.rules { out.append("  - \(r)") }
            }
            if set.contains(.appleIntelligence) || set.contains(.chatgptExtension) {
                out.append("  # 系统 AI 守护进程（防直连 17.0.0.0/8）")
                for p in processes { out.append("  - \(p)") }
                out.append("")
                out.append("# 如开启 fake-ip 且 Siri/PCC 超时，可在 dns.fake-ip-filter 中追加：")
                out.append("# - '*.apple-relay.*'")
                out.append("# - 'cp4.cloudflare.com'")
                out.append("# - '*.icloud.com'")
                out.append("# - 'guzzoni.apple.com'")
                out.append("# - 'smoot.apple.com'")
            }

        case .surge:
            out.append("# Mac外区伴侣 · Surge for Mac 规则片段")
            out.append("# 重要：社区实测建议只开启「增强模式 (Enhanced Mode)」，关闭「设为系统代理 (System Proxy)」")
            out.append("# 开启 udp-relay = true，且不要对 Apple 域名开启 MITM 解密")
            out.append("[Rule]")
            for block in domainLines {
                out.append("# \(block.section)")
                for r in block.rules { out.append(r) }
            }
            if set.contains(.appleIntelligence) || set.contains(.chatgptExtension) {
                out.append("# 系统 AI 守护进程")
                for p in processes { out.append(p) }
            }

        case .shadowrocket:
            out.append("# Mac外区伴侣 · Shadowrocket / Stash / Loon 规则片段")
            out.append("# 放到所有 Apple-CN / DIRECT / GEOIP,CN 规则之前，开启 UDP 转发并关闭 Apple MITM")
            for block in domainLines {
                out.append("# \(block.section)")
                for r in block.rules { out.append(r) }
            }

        case .routerTransparent:
            out.append("# Mac外区伴侣 · 软路由 / 旁路由透明网关规则片段（OpenClash / ShellCrash / PassWall）")
            out.append("# 放到直连与 Apple-CN 规则之前，确认旁路由已放行 UDP 443（QUIC / OHTTP）")
            for block in domainLines {
                out.append("# \(block.section)")
                for r in block.rules { out.append(r) }
            }
        }
        return out.joined(separator: "\n")
    }
}

// MARK: - 8-Scenario Live Evaluator

enum ScenarioEvaluator {
    static func evaluateAll(snapshot: SystemEnvironmentSnapshot, probesLoading: Bool) -> [ScenarioEvaluation] {
        ScenarioID.allCases.map { evaluate($0, snapshot: snapshot, probesLoading: probesLoading) }
    }

    static func evaluate(_ scenario: ScenarioID, snapshot: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        switch scenario {
        case .appleIntelligence: return evaluateAppleIntelligence(snapshot, probesLoading: probesLoading)
        case .chatgptExtension: return evaluateChatGPTExtension(snapshot, probesLoading: probesLoading)
        case .appleNews: return evaluateAppleNews(snapshot, probesLoading: probesLoading)
        case .intlMaps: return evaluateIntlMaps(snapshot, probesLoading: probesLoading)
        case .spotlightWeather: return evaluateSpotlightWeather(snapshot, probesLoading: probesLoading)
        case .privateRelay: return evaluatePrivateRelay(snapshot, probesLoading: probesLoading)
        case .mediaSuite: return evaluateMediaSuite(snapshot, probesLoading: probesLoading)
        case .devAndSafety: return evaluateDevAndSafety(snapshot, probesLoading: probesLoading)
        }
    }

    private static func readinessFromChecks(_ checks: [ScenarioCheckItem]) -> ScenarioReadiness {
        let issues = checks.filter { $0.status == .fail || $0.status == .warning }.count
        if issues == 0 { return .ready }
        if issues <= 2 { return .almostReady(remaining: issues) }
        return .needsSetup(remaining: issues)
    }

    // 1. Siri AI / Apple Intelligence
    private static func evaluateAppleIntelligence(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let isEnglish = s.primaryLanguage.lowercased().hasPrefix("en")
        let hardwareOK = s.isAppleSilicon
        let regionOK = !s.regionClass.isChinaMainland
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let tunOK = s.probes.proxyMode != .systemProxyOnly
        let pccOK = (s.probes.siriReachable == true) && (s.probes.pccRelayReachable == true)

        var checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "芯片架构",
                value: s.architecture,
                status: hardwareOK ? .pass : .fail,
                hint: hardwareOK ? nil : "Apple 智能需要 Apple Silicon（M1 及以上）芯片。"
            ),
            ScenarioCheckItem(
                title: "硬件销售区码（IORegistry）",
                value: s.regionClass.displayLabel + (s.hasRegionSpoofKext ? " · 已装 RegionSpoof.kext" : ""),
                status: regionOK ? .pass : .fail,
                hint: regionOK ? "已通过硬件区码资格门。" : "国行 CH/A 需用开源项目 enableMacosAI 在 IORegistry 伪装为 LL/A；外版机无需关 SIP。"
            ),
            ScenarioCheckItem(
                title: "全局系统语言（新 Siri 白名单）",
                value: s.primaryLanguage.isEmpty ? "未知" : s.primaryLanguage,
                status: isEnglish ? .pass : .warning,
                hint: isEnglish ? "已为英文，符合新 Siri 资格要求。" : "新 Siri 目前仅认英文（en-*）；要中文界面请保持全局 English 并使用 enableMacosAI 的 perapp-zh 逐 App 汉化。"
            ),
            ScenarioCheckItem(
                title: "AMFI 启动参数（PCC 证明前提）",
                value: s.amfiBypassDetected ? "含 amfi_get_out_of_my_way=1（会破坏 PCC！）" : "正常（未绕过 AMFI）",
                status: s.amfiBypassDetected ? .fail : .pass,
                hint: s.amfiBypassDetected ? "必须移除 boot-args 中的 amfi_get_out_of_my_way=1，否则端侧 AI 可用但云端 Siri 必报错。" : nil
            ),
            ScenarioCheckItem(
                title: "定位与 countryd 国家码",
                value: s.countrydCombined.isEmpty ? "未读取到" : "\(s.countrydCombined.joined(separator: ","))（\(s.countrydLocked ? "已锁定" : "未锁定")）",
                status: countrydOK ? .pass : .warning,
                hint: countrydOK ? nil : "周边国内 Wi-Fi 广播 CN 易触发地区限制，推荐用 MacGPS 定位海外并锁定 countryd（彻底替代繁琐的 wloc）。"
            ),
            ScenarioCheckItem(
                title: "代理模式与 Siri/PCC 中继",
                value: probesLoading ? "正在检测网络探针…" : "\(s.probes.proxyMode.label) · Siri=\(boolLabel(s.probes.siriReachable)) · PCC=\(boolLabel(s.probes.pccRelayReachable))",
                status: probesLoading ? .pending : ((tunOK && pccOK && !s.probes.fakeIPDetected) ? .pass : .warning),
                hint: s.probes.proxyMode == .tunAndSystemProxy
                    ? "若使用 Surge，请只开「增强模式」并关闭「设为系统代理」。"
                    : "务必开 TUN/增强模式 + 节点 UDP 转发，关闭 wloc 残留 MITM。"
            ),
        ]
        if s.regionClass.isChinaMainland {
            checks.insert(
                ScenarioCheckItem(
                    title: "SIP / 第三方 kext 策略",
                    value: s.sip.kextSigningDisabled ? "已允许第三方 kext（\(s.sip.rawSummary)）" : "当前未放行 kext（\(s.sip.rawSummary)）",
                    status: s.sip.kextSigningDisabled ? .pass : .warning,
                    hint: s.sip.kextSigningDisabled ? nil : "国行需在恢复模式先开「降低安全性 → 允许第三方内核扩展」，再运行 csrutil enable --without kext。"
                ),
                at: 2
            )
        }

        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: s.regionClass.isChinaMainland ? "国行前置：通过 enableMacosAI 伪装设备区码（LL/A）" : "硬件资格已满足（无需关 SIP 或装 kext！）",
                detail: s.regionClass.isChinaMainland
                    ? "1) 备份重要数据；2) 关机长按电源键进恢复模式：启动安全性实用工具选「降低安全性 → 允许用户管理内核扩展」；3) 在同一次恢复模式打开终端运行 csrutil enable --without kext（顺序不能反）；4) 重启后运行 SkyBlue997/enableMacosAI 的 sudo ./install.sh，在隐私与安全性点击允许并重启。"
                    : "检测到你的 Mac 当前区码不是 CH/A，原生具备硬件资格，完全不需要关闭 SIP 或安装第三方 kext！直接从第 2 步开始即可。",
                completed: regionOK,
                actions: s.regionClass.isChinaMainland ? [
                    .openURL(label: "打开 enableMacosAI 项目", urlString: LocalSystemInspector.enableMacosAIURL),
                    .copyCommand(label: "复制体检命令", command: "sudo ./install.sh status && sudo ./install.sh pcc", toast: "已复制 enableMacosAI 体检与 PCC 分类命令"),
                ] : []
            ),
            ScenarioStep(
                number: 2,
                title: "登录外区 Apple ID，并统一系统语言与 Siri 语言为 English (US)",
                detail: "「系统设置 → Apple 账户 → 媒体与购买项目」切到美国/支持区；将系统语言与 Siri 语言都设为 English (United States)。如需中文 App 界面，不要改全局语言，改用 enableMacosAI 里的 perapp-zh 逐 App 汉化。",
                completed: isEnglish,
                actions: [
                    .openSystemSettings(label: "语言与地区设置", urlString: "x-apple.systempreferences:com.apple.Localization-Settings.extension"),
                    .openSystemSettings(label: "Apple 智能与 Siri 设置", urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension"),
                ]
            ),
            ScenarioStep(
                number: 3,
                title: "用 MacGPS 定位至海外并同步 countryd（完美替代视频中的 wloc）",
                detail: "无需像旧教程那样给代理装 CA 证书、开 MITM 解密或反复关 Wi-Fi 碰运气：打开 MacGPS 选美区坐标（如 Apple Park），保持「海外地区同步 (Beta)」开启并应用 + 重启 Mac，一步解决定位与周边 Wi-Fi 广播 CN 干扰。",
                completed: countrydOK && s.tileGroupStatus == .international,
                actions: [.launchOrDownloadMacGPS]
            ),
            ScenarioStep(
                number: 4,
                title: "配置代理 TUN / 增强模式与 PCC 中继规则，畅通云端 Siri",
                detail: "在代理软件开启 TUN/增强模式 + 节点 UDP 转发（Surge 只开增强模式、勿同时开系统代理），把 Siri 与 PCC 中继规则放在所有 Apple 直连与 GEOIP,CN 之前，并确认关闭任何旧版 wloc 残留的 MITM 解密。若端侧 AI 正常但云端 Siri 报错，先点下方「刷新 PCC 服务」。",
                completed: !probesLoading && tunOK && pccOK,
                actions: [
                    .copyProxyRules(label: "复制 Siri/PCC 代理规则", scenarios: [.appleIntelligence, .intlMaps]),
                    .refreshPCCDaemons,
                    .copyAIPrompt(label: "复制 AI 排障提示词", scenario: .appleIntelligence),
                ]
            ),
        ]

        return ScenarioEvaluation(
            scenario: .appleIntelligence,
            readiness: readinessFromChecks(checks),
            summary: regionOK
                ? "你的设备区码已通过资格门，重点核对语言（English US）、MacGPS 海外定位与代理 TUN / PCC 连通性。"
                : "检测到国行 CH/A 设备：需要「资格层（enableMacosAI）」+「定位层（MacGPS 替代 wloc）」+「代理层（TUN + PCC 规则）」三层齐备。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "国行启用第三方 kext 后，本地启动策略变为 Permissive，Mac 上将无法打开 iPhone/iPad 版 iOS App（如小火箭 iOS 版）。",
                "报错时切勿疯狂连点重试！一旦触发 Apple 后端 32001 (RATE_LIMITED) 限流，需停手等待数小时才会恢复。",
                "如果曾照旧视频配过 wloc，务必彻底关掉对 Apple 域名的 HTTPS MITM 解密，否则 PCC 证书固定必失败。",
                "若同时使用国行 iPhone，修改区码后「iPhone 镜像」可能受区码不一致影响。",
            ]
        )
    }

    // 2. Siri ChatGPT Extension
    private static func evaluateChatGPTExtension(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let gptOK = s.probes.chatgptReachable == true
        let siriOK = s.probes.siriReachable == true
        let tunOK = s.probes.proxyMode != .systemProxyOnly
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "OpenAI 接口与地区放行（api.openai.com）",
                value: probesLoading ? "正在检测…" : (gptOK ? "可达且未被地区屏蔽" : "不可达或返回 403 地区受限"),
                status: probesLoading ? .pending : (gptOK ? .pass : .fail),
                hint: gptOK ? nil : "OpenAI 独立校验出口 IP，请切到美/日/新等支持节点（避开香港与大陆）。"
            ),
            ScenarioCheckItem(
                title: "Siri 后端与代理模式",
                value: probesLoading ? "正在检测…" : "\(s.probes.proxyMode.label) · Siri=\(boolLabel(s.probes.siriReachable))",
                status: probesLoading ? .pending : ((tunOK && siriOK) ? .pass : .warning),
                hint: "SiriPreferenceExtension 鉴权进程不走普通 HTTP 代理，必须开 TUN 且放行进程规则。"
            ),
            ScenarioCheckItem(
                title: "Apple 智能前置资格",
                value: s.regionClass.isChinaMainland ? "国行 CH/A（需先完成 Apple 智能解锁）" : "区码就绪（\(s.regionClass.displayLabel)）",
                status: s.regionClass.isChinaMainland ? .warning : .pass,
                hint: nil
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "把 OpenAI 域名与 SiriPreferenceExtension 进程置顶到美区节点",
                detail: "确保 openai.com、chatgpt.com、oaiusercontent.com 与进程 Siri / SiriPreferenceExtension / assistantd 排在所有 Apple 直连与 GEOIP,CN 之前，走美区/支持区节点。",
                completed: !probesLoading && gptOK && tunOK,
                actions: [.copyProxyRules(label: "复制 ChatGPT + Siri 规则", scenarios: [.chatgptExtension, .appleIntelligence])]
            ),
            ScenarioStep(
                number: 2,
                title: "10 秒排障法：临时全局 + 重新开关「使用 ChatGPT」",
                detail: "若提示「ChatGPT is unavailable at this time」：先将代理临时切到全局（Global）+ TUN，进「系统设置 → Apple 智能与 Siri → ChatGPT」关闭开关再重新开启（或登录账号）刷新鉴权，生效后再切回规则模式。",
                completed: nil,
                actions: [
                    .openSystemSettings(label: "打开 Siri 与 ChatGPT 设置", urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension"),
                    .refreshPCCDaemons,
                    .copyAIPrompt(label: "复制 AI 排障提示词", scenario: .chatgptExtension),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .chatgptExtension,
            readiness: readinessFromChecks(checks),
            summary: "ChatGPT 扩展由 OpenAI 侧独立判区，必须让 OpenAI 域名和 SiriPreferenceExtension 进程同时走 TUN 下的支持地区节点。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "即使 Image Playground 和图库 AI 正常，只要 SiriPreferenceExtension 被分流规则漏掉或走了香港节点，就会报 ChatGPT unavailable。",
                "写作工具在完全空白的内容上直接调用 ChatGPT 属于系统已知 Bug，先输入几个字再调用即可。",
            ]
        )
    }

    // 3. Apple News & News+
    private static func evaluateAppleNews(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let localeOK = CompanionParsers.newsSupportedRegions.contains(s.systemRegionCode)
        let pepOK = (s.probes.pepGcc != nil && s.probes.pepGcc != "CN")
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let tileOK = s.tileGroupStatus == .international

        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "系统地区（AppleLocale）",
                value: "\(s.localeIdentifier)（地区：\(s.systemRegionCode.isEmpty ? "未知" : s.systemRegionCode)）",
                status: localeOK ? .pass : .fail,
                hint: localeOK ? "已处于 Apple News 支持地区（US/GB/CA/AU）。" : "可在 MacGPS 诊断页点「一键切美区（保中文）」，不改中文系统界面。"
            ),
            ScenarioCheckItem(
                title: "Apple 出口国家（pep/gcc）",
                value: probesLoading ? "正在检测…" : (s.probes.pepGcc ?? "检测失败"),
                status: probesLoading ? .pending : (pepOK ? .pass : .fail),
                hint: pepOK ? nil : "需在代理规则中将 ls.apple.com 指向美/英/加/澳节点。"
            ),
            ScenarioCheckItem(
                title: "countryd 国家码与地图国际服",
                value: "countryd=\(s.countrydCombined.isEmpty ? "无" : s.countrydCombined.joined(separator: ",")) · 地图=\(s.tileGroupStatus.label)",
                status: (countrydOK && tileOK) ? .pass : .warning,
                hint: (countrydOK && tileOK) ? "已彻底摆脱高德国内服，News 可直接加载。" : "只要苹果地图还带着高德标或 countryd 含 CN，Apple News 就会提示当前地区不可用。"
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "完全不需要关闭 SIP！打开 MacGPS 定位至美/英/加/澳区",
                detail: "在 MacGPS 选一个海外坐标（如 Apple Park），保持「海外地区同步 (Beta)」开启；点击「应用位置」后在确认弹窗勾选「同时将系统地区改为 US（保留中文界面）」→ 授权并重启 Mac。",
                completed: localeOK && countrydOK,
                actions: [.launchOrDownloadMacGPS]
            ),
            ScenarioStep(
                number: 2,
                title: "配置代理规则并登录外区 Apple ID",
                detail: "在代理软件中启用 TUN 模式，将 ls.apple.com、news-edge.apple.com、news-events.apple.com 指向海外节点，重启后直接打开「股市 / News」或聚焦搜索 Apple News 即可畅读。",
                completed: !probesLoading && pepOK && tileOK,
                actions: [
                    .copyProxyRules(label: "复制 Apple News 代理规则", scenarios: [.appleNews, .intlMaps]),
                    .copyAIPrompt(label: "复制 AI 排障提示词", scenario: .appleNews),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .appleNews,
            readiness: readinessFromChecks(checks),
            summary: "解锁 Apple News 不需要关 SIP，也不需要改英文界面！核心是「MacGPS 海外定位 + 锁定 countryd + AppleLocale 切 US/GB/CA/AU + 代理放行」。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "如果打开 News 提示「当前地区无法使用」，90% 是周围中国 Wi-Fi 广播把 countryd 冲回 CN，导致地图残留高德标；用 MacGPS 锁定 countryd 并重启即可根治。",
                "如果文字能加载但图片全空白，检查代理规则是否漏了 news-edge.apple.com / news-events.apple.com 或未开 TUN。",
            ]
        )
    }

    // 4. International Apple Maps & 3D / Look Around
    private static func evaluateIntlMaps(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let mapsNetOK = s.probes.mapsTileReachable == true
        let pepOK = (s.probes.pepGcc != nil && s.probes.pepGcc != "CN")
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let tileOK = s.tileGroupStatus == .international
        let tunOK = s.probes.proxyMode != .systemProxyOnly

        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "国际版地图服务器（gspe19-ssl）",
                value: probesLoading ? "正在检测…" : (mapsNetOK ? "连通正常" : "不可达（锁海外后可能黑格）"),
                status: probesLoading ? .pending : (mapsNetOK ? .pass : .fail),
                hint: mapsNetOK ? nil : "请先在代理中让 *.ls.apple.com 走海外节点并开启 TUN 模式。"
            ),
            ScenarioCheckItem(
                title: "当前地图瓦片来源（ActiveTileGroup.pbd）",
                value: s.tileGroupStatus.label,
                status: tileOK ? .pass : (s.tileGroupStatus == .chinaAutoNavi ? .fail : .warning),
                hint: tileOK ? "左下角「法律」跳转 gspe21-ssl.ls.apple.com 即为纯国际服，可体验 3D 城市与 Look Around 街景。" : "如仍为高德国内服，用 MacGPS 锁定海外 countryd 后清理 GeoServices 缓存并重启地图。"
            ),
            ScenarioCheckItem(
                title: "countryd 锁定与代理 TUN 模式",
                value: "countryd=\(s.countrydCombined.joined(separator: ","))（\(s.countrydLocked ? "已锁" : "未锁")）· \(s.probes.proxyMode.label)",
                status: (countrydOK && tunOK) ? .pass : .warning,
                hint: tunOK ? nil : "地图后台进程 geod 不走普通 HTTP 系统代理，必须开启 TUN / 增强模式防止黑格。"
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "用 MacGPS 选海外城市并开启「海外地区同步」",
                detail: "完全无需关 SIP。打开 MacGPS 选旧金山、东京或伦敦，开启「海外地区同步」点击应用，MacGPS 会先自动预检国际服连通性（防止地图变黑格），再备份锁定 countryd 并清理旧缓存。",
                completed: countrydOK && pepOK,
                actions: [.launchOrDownloadMacGPS]
            ),
            ScenarioStep(
                number: 2,
                title: "确保代理开启 TUN 模式并放行 *.ls.apple.com",
                detail: "重启 Mac 后打开本机苹果「地图」：查看旧金山/东京/伦敦的 3D 建筑建模与右上角「双筒望远镜（Look Around 环视街景）」，点击左下角「法律」跳转 gspe21-ssl.ls.apple.com 且无高德标志即大功告成。",
                completed: !probesLoading && mapsNetOK && tileOK,
                actions: [
                    .copyProxyRules(label: "复制国际地图代理规则", scenarios: [.intlMaps]),
                    .copyAIPrompt(label: "复制 AI 排障提示词", scenario: .intlMaps),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .intlMaps,
            readiness: readinessFromChecks(checks),
            summary: "彻底去掉高德标志，解锁 Apple Maps 国际服（3D 精细城市建筑、Look Around 街景、海外完整公交与骑行导航），全程无需关 SIP。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "如果打开地图出现黑色网格且比例尺在 0-100ft 反复跳动，一定是 geod 没走 TUN 模式导致拉不到国际瓦片！开启 TUN 后在 MacGPS 诊断页点「重置地图缓存」即可秒好。",
                "Look Around 街景仅覆盖海外支持城市（旧金山、纽约、东京、伦敦、巴黎、台北等），中国大陆境内受测绘法规限制无街景。",
            ]
        )
    }

    // 5. Spotlight & International Weather
    private static func evaluateSpotlightWeather(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let regionOK = s.systemRegionCode != "CN" && !s.systemRegionCode.isEmpty
        let countrydOK = !s.countrydCombined.contains("CN")
        let tunOK = s.probes.proxyMode != .systemProxyOnly
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "系统地区与 countryd",
                value: "地区=\(s.systemRegionCode) · countryd=\(s.countrydCombined.isEmpty ? "无" : s.countrydCombined.joined(separator: ","))",
                status: (regionOK && countrydOK) ? .pass : .warning,
                hint: "地区为海外且 countryd 非 CN 时，Spotlight 联网建议和天气数据源会自动切换为国际标准。"
            ),
            ScenarioCheckItem(
                title: "代理 TUN 与 smoot.apple.com",
                value: probesLoading ? "正在检测…" : "\(s.probes.proxyMode.label) · Siri/搜索=\(boolLabel(s.probes.siriReachable))",
                status: probesLoading ? .pending : ((tunOK && s.probes.siriReachable == true) ? .pass : .warning),
                hint: "Spotlight 国际建议走 *.smoot.apple.com，建议配合 TUN 模式使用。"
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "切换系统地区并放行 *.smoot.apple.com",
                detail: "通过 MacGPS 将系统地区设为 US/JP/GB 等海外区并同步 countryd，再在代理规则里放行 *.smoot.apple.com，重启后按 ⌘+空格 搜英文电影/名人/词条即可看到海外版丰富知识卡片，天气 App 也会切换国际气象源与 AQI 标准。",
                completed: regionOK && countrydOK,
                actions: [
                    .launchOrDownloadMacGPS,
                    .copyProxyRules(label: "复制 Spotlight 代理规则", scenarios: [.spotlightWeather]),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .spotlightWeather,
            readiness: readinessFromChecks(checks),
            summary: "解除国内 Spotlight 联网建议阉割，恢复海外 Siri 知识卡片、维基百科/影视详情以及国际天气数据源，无需关 SIP。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "如果代理规则把 *.smoot.apple.com 设为直连，Spotlight 联网搜索建议可能回退或超时。",
            ]
        )
    }

    // 6. iCloud+ Private Relay
    private static func evaluatePrivateRelay(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let relayOK = s.probes.privateRelayReachable == true
        let regionOK = s.systemRegionCode != "CN" && !s.systemRegionCode.isEmpty
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "Private Relay 中继可达性（mask.icloud.com）",
                value: probesLoading ? "正在检测…" : (relayOK ? "连通正常" : "不可达"),
                status: probesLoading ? .pending : (relayOK ? .pass : .warning),
                hint: relayOK ? nil : "需确保代理放行 mask.icloud.com、mask-h2.icloud.com、mask-api.icloud.com 及 *.apple-dns.net。"
            ),
            ScenarioCheckItem(
                title: "系统地区状态",
                value: "\(s.localeIdentifier)（\(s.systemRegionCode)）",
                status: regionOK ? .pass : .warning,
                hint: "云上贵州（国区 Apple ID）账户无法开启 Private Relay，必须登录外区 iCloud+ 账号。"
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "登录非云上贵州（外区）iCloud+ 账户",
                detail: "在「系统设置 → Apple 账户 → iCloud → 私密代理」开启。注意：Private Relay 与代理软件的 TUN 接管可能存在流量叠加，一般配合外区节点放行 mask.icloud.com 使用。",
                completed: nil,
                actions: [
                    .openSystemSettings(label: "打开 Apple 账户设置", urlString: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings"),
                    .copyProxyRules(label: "复制 Private Relay 规则", scenarios: [.privateRelay]),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .privateRelay,
            readiness: readinessFromChecks(checks),
            summary: "iCloud+ 私密代理（双跳加密 Safari 浏览流量）和隐藏邮件主要由外区 iCloud 账户与代理放行控制，无需关 SIP。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "国区云上贵州账号会直接隐藏或置灰「私密代理」开关，仅改 MacGPS 定位无法让国区账号突破此限制。",
                "若同时开 Clash/Surge 代理且把所有流量走外区，Safari 本身已走代理，Private Relay 按需开启即可。",
            ]
        )
    }

    // 7. Apple TV+ / Books / Podcasts / Music / Fitness+
    private static func evaluateMediaSuite(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let pepOK = s.probes.pepGcc != nil && s.probes.pepGcc != "CN"
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "网络出口状态（pep/gcc）",
                value: probesLoading ? "正在检测…" : (s.probes.pepGcc ?? "不可用"),
                status: probesLoading ? .pending : (pepOK ? .pass : .warning),
                hint: "Apple TV+、Books 商店、Podcasts 外区榜单与 Fitness+ 需对应外区代理出口。"
            ),
            ScenarioCheckItem(
                title: "MacGPS 定位辅助（Fitness+ 等）",
                value: s.macGPSInstalledPath != nil ? "已安装 MacGPS" : "未检测到 MacGPS（可选）",
                status: .info,
                hint: "大部分媒体服务只认「媒体与购买项目」Apple ID 地区；仅 Fitness+ 偶有定位校验可配合 MacGPS。"
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "切换「媒体与购买项目」为外区 Apple ID（无需退 iCloud！）",
                detail: "在 App Store 或「系统设置 → 你的名字 → 媒体与购买项目」登出后改登美区/日区/港区 Apple ID，即可保留原 iCloud 照片与备忘录，同时解锁 Apple TV+、外区 Apple Books 原版书店、完整播客榜单与 Apple Music 曲库。",
                completed: nil,
                actions: [
                    .openSystemSettings(label: "打开账户与媒体设置", urlString: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings"),
                    .copyProxyRules(label: "复制媒体服务代理规则", scenarios: [.mediaSuite]),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .mediaSuite,
            readiness: readinessFromChecks(checks),
            summary: "Apple TV+、Apple Books 商店、外区播客与 Music 主要看「媒体与购买项目」的 Apple ID 区域 + 代理分流，完全无需改系统底层或关 SIP。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "切「媒体与购买项目」账号不影响主 iCloud 同步，但切换前已下载的 Apple Music 离线曲库会被清空重新同步。",
                "FaceTime Audio（纯音频通话）受国行硬件/运营商策略影响，Mac 上仅能保证 FaceTime 视频通话；外版机配外区 ID 可完整使用。",
            ]
        )
    }

    // 8. Developer Debugging, Pitfalls & Safe Rollback
    private static func evaluateDevAndSafety(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: "MacGPS 安装状态",
                value: s.macGPSInstalledPath ?? "未在 /Applications 检测到",
                status: s.macGPSInstalledPath != nil ? .pass : .info,
                hint: "可用于 CoreLocation / MapKit 开发调试、高德/Apple/Google 分享链接解析与多城市定位切换。"
            ),
            ScenarioCheckItem(
                title: "countryd 锁定状态（升级 macOS 前必查）",
                value: s.countrydLocked ? "已锁定 (uchg) · 系统大版本更新前建议先恢复" : "未锁定（可放心系统升级）",
                status: s.countrydLocked ? .warning : .pass,
                hint: s.countrydLocked ? "准备升级 macOS 大版本前，先在 MacGPS 点一次「恢复定位」自动解锁并还原备份。" : nil
            ),
            ScenarioCheckItem(
                title: "SIP / RegionSpoof.kext 状态",
                value: s.hasRegionSpoofKext ? "已安装 RegionSpoof.kext（卸载运行 sudo ./install.sh uninstall）" : "未安装第三方解锁 kext",
                status: .info,
                hint: nil
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                number: 1,
                title: "开发调试与多地区验收（精准大陆多边形纠偏）",
                detail: "MacGPS 已内置中国大陆 / 香港 / 澳门 / 台湾精准多边形边界，深圳/珠海坐标自动 GCJ-02 纠偏，港澳台与首尔/东京/欧美零误偏；可收藏常用测试坐标常驻胶囊，随时一键切换。",
                completed: s.macGPSInstalledPath != nil,
                actions: [.launchOrDownloadMacGPS]
            ),
            ScenarioStep(
                number: 2,
                title: "安全回退与系统大版本升级前检查清单",
                detail: "1) 打开 MacGPS 点「恢复定位」→ 自动还原 locationd、解锁并还原 countryd、恢复 AppleLocale 与清理 GeoServices 缓存 → 重启 Mac；2) 如曾装过 enableMacosAI，可在其目录运行 sudo ./install.sh uninstall 并在恢复模式重新启用 SIP。",
                completed: !s.countrydLocked,
                actions: [
                    .copyCommand(
                        label: "复制一键只读体检命令",
                        command: "ioreg -ard1 -c IOPlatformExpertDevice | plutil -p - | grep region-info; csrutil status; ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist; curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc; echo",
                        toast: "已复制终端一键只读体检命令"
                    ),
                    .copyAIPrompt(label: "复制全栈 AI 排障提示词", scenario: .devAndSafety),
                ]
            ),
        ]
        return ScenarioEvaluation(
            scenario: .devAndSafety,
            readiness: .infoOnly,
            summary: "集中汇总 MacGPS 开发调试能力、国行改区常见副作用（iPhone 镜像 / iOS App 兼容性）以及系统升级前的完整安全回退方法。",
            checks: checks,
            steps: steps,
            pitfalls: [
                "严禁手动删除 /var/db/mac-location-preferences-probe/ 目录——那是 MacGPS 用来一键还原原始配置的唯一备份。",
                "验证模拟定位请看本机苹果「地图」蓝点；另一台 iPhone「查找 (Find My)」显示「在你身边 (With You)」属于蓝牙近场感应，不代表模拟定位失效。",
                "macOS 大版本升级前请先点「恢复定位」解锁 countryd；升级完成后如仍需使用再重新应用即可。",
            ]
        )
    }

    private static func boolLabel(_ v: Bool?) -> String {
        guard let v else { return "待测" }
        return v ? "连通" : "不通"
    }
}

// MARK: - Sanitized Report & AI Agent Troubleshooting Prompt

enum CompanionPromptGenerator {
    static func diagnosticReport(snapshot s: SystemEnvironmentSnapshot, appVersion: String) -> String {
        let p = s.probes
        func st(_ v: Bool?) -> String { v.map { $0 ? "OK" : "FAIL" } ?? "pending" }
        let comb = s.countrydCombined.isEmpty ? "none" : s.countrydCombined.joined(separator: ",")
        let wifi = s.countrydWiFi.isEmpty ? "none" : s.countrydWiFi.joined(separator: ",")
        let geoip = s.countrydGeoIP.isEmpty ? "none" : s.countrydGeoIP.joined(separator: ",")
        return """
        Mac外区伴侣（MacOverseas \(appVersion)）脱敏体检报告（不含个人坐标、IP、密码或订阅链接）
        - Hardware: \(s.hardwareModel) | \(s.architecture) | \(s.regionClass.displayLabel)
        - macOS: \(s.osVersionString)
        - SIP: \(s.sip.rawSummary) | kextSigningDisabled=\(s.sip.kextSigningDisabled) | RegionSpoof.kext=\(s.hasRegionSpoofKext) | AMFI_Bypass=\(s.amfiBypassDetected)
        - MacGPS: \(s.macGPSInstalledPath != nil ? "installed" : "not_detected")
        - Language & Locale: PrimaryLanguage=\(s.primaryLanguage) | AppleLocale=\(s.localeIdentifier) (region=\(s.systemRegionCode))
        - Proxy: \(p.proxyMode.label) | Fake-IP=\(p.fakeIPDetected ? "yes (198.18.x.x)" : "no")
        - Apple pep/gcc: \(p.pepGcc ?? "unavailable")
        - Probes: IntlMaps=\(st(p.mapsTileReachable)) | Siri=\(st(p.siriReachable)) | PCC=\(st(p.pccRelayReachable)) | ChatGPT=\(st(p.chatgptReachable)) | PrivateRelay=\(st(p.privateRelayReachable))
        - countryd: present=\(s.countrydPresent), locked=\(s.countrydLocked), combined=\(comb), wifi=\(wifi), geoIP=\(geoip)
        - GeoServices: tileGroup=\(s.tileGroupStatus.label), DirectStore=\(s.geoServicesCountryCode ?? "cleared")
        """
    }

    static func aiTroubleshootingPrompt(
        snapshot s: SystemEnvironmentSnapshot,
        focusScenario: ScenarioID,
        appVersion: String
    ) -> String {
        let report = diagnosticReport(snapshot: s, appVersion: appVersion)
        let eval = ScenarioEvaluator.evaluate(focusScenario, snapshot: s, probesLoading: false)
        let issueLines = eval.checks
            .filter { $0.status == .fail || $0.status == .warning }
            .map { "- \($0.title)：\($0.value)" + ($0.hint.map { "（\($0)）" } ?? "") }
        let issuesText = issueLines.isEmpty ? "- 当前自动体检未发现明显红灯，可能卡在代理分流细节、账号地区或服务端状态。" : issueLines.joined(separator: "\n")

        return """
        我正在这台 Mac 上使用「Mac外区伴侣（MacOverseas \(appVersion)）」配合 MacGPS 解锁海外设备功能，当前想解决的场景是：**\(focusScenario.title)**（\(focusScenario.subtitle)）。请你作为运行在我这台 Mac 上的 AI 排障专家，先通过只读命令核查真实环境，再帮我定位根因并给出/执行安全修复方案。

        ## 1. 当前场景待解决项
        \(issuesText)

        ## 2. 本机实时脱敏体检报告（不含精确经纬度、IP、密码或订阅链接）
        \(report)

        ## 3. 请按以下安全步骤排查
        1. **先执行只读检查**（先核查再动配置）：
           - `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`
           - `scutil --proxy && scutil <<< "show State:/Network/Global/IPv4"`
           - `ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`
           - `nvram boot-args 2>/dev/null || true`
           - 检查本机运行的代理客户端（Clash Verge / Mihomo / Surge / Shadowrocket / Stash / Loon / V2Ray 等）真实规则：
             - 是否开启 TUN/增强模式与节点 UDP 转发（**Surge 用户只开增强模式，关闭「设为系统代理」**）；
             - 是否彻底关闭了旧版 `wloc` 教程残留的对 Apple 域名的 HTTPS MITM 解密；
             - 是否将 `*.ls.apple.com`、`guzzoni.apple.com`、`smoot.apple.com`、`apple-relay.*`、`cp4.cloudflare.com`、`mask.icloud.com`、`openai.com`、`chatgpt.com`、`oaiusercontent.com` 以及 `assistantd`/`Siri`/`SiriPreferenceExtension`/`BlackPowderInferenceExtension`/`generativeexperiencesd` 进程放在所有 Apple 直连与 `GEOIP,CN` 之前。
           - 若涉及国行 `enableMacosAI`（`RegionSpoof.kext`）：核查全局语言是否为英文（`perapp-zh` 汉化），可运行只读命令 `sudo ./install.sh pcc` / `sudo ./install.sh diagnose`；遇到 `32001 / RATE_LIMITED` 务必停止连点并等待、不要删除证明库。
        2. **安全红线**：
           - 严禁删除 `/var/db/mac-location-preferences-probe/` 下的 MacGPS 原始备份；
           - 修改任何代理配置或执行 `sudo` 前必须先备份并征得我确认；
           - 验证定位以本机苹果「地图」蓝点为准，勿以 iPhone 查找 `With You` 误判。
        3. **请输出**：
           - 用大白话告诉我最可能的 1～2 个根因与具体修复步骤（或经我同意后直接帮我改好代理规则）；
           - 附一段**已脱敏的「发回给工具开发者的环境汇总」**（不含订阅链接、节点域名、密码、坐标或真实 IP），方便我反馈。
        """
    }
}
