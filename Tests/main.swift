import Foundation

var passed = 0
func expect(_ cond: Bool, _ msg: String) {
    if !cond {
        fputs("FAIL: \(msg)\n", stderr)
        exit(1)
    }
}

func test(_ name: String, _ body: () -> Void) {
    body()
    passed += 1
    print("PASS: \(name)")
}

func makeSnapshot(
    region: DeviceRegionClass = .chinaMainland(code: "CH/A"),
    isArm64: Bool = true,
    kextDisabled: Bool = false,
    hasSpoofKext: Bool = false,
    amfiBypass: Bool = false,
    macGPS: String? = "/Applications/Mac位置修改.app",
    primaryLanguage: String = "en-US",
    locale: String = "zh-Hans_US",
    regionCode: String = "US",
    countrydCombined: [String] = ["US"],
    countrydLocked: Bool = true,
    tileStatus: ActiveTileGroupStatus = .international,
    probes: NetworkProbeSnapshot = NetworkProbeSnapshot(
        pepGcc: "US",
        mapsTileReachable: true,
        siriReachable: true,
        pccRelayReachable: true,
        chatgptReachable: true,
        privateRelayReachable: true,
        fakeIPDetected: false,
        proxyMode: .tunActive
    )
) -> SystemEnvironmentSnapshot {
    SystemEnvironmentSnapshot(
        hardwareModel: "Mac15,9",
        architecture: isArm64 ? "Apple Silicon (arm64)" : "Intel (x86_64)",
        isAppleSilicon: isArm64,
        osVersionString: "Version 27.3",
        regionClass: region,
        sip: SIPStatusInfo(rawSummary: kextDisabled ? "Custom" : "Enabled", isEnabled: !kextDisabled, isCustom: kextDisabled, kextSigningDisabled: kextDisabled),
        hasRegionSpoofKext: hasSpoofKext,
        amfiBypassDetected: amfiBypass,
        macGPSInstalledPath: macGPS,
        primaryLanguage: primaryLanguage,
        localeIdentifier: locale,
        systemRegionCode: regionCode,
        countrydPresent: true,
        countrydLocked: countrydLocked,
        countrydCombined: countrydCombined,
        countrydWiFi: countrydCombined,
        countrydGeoIP: countrydCombined,
        geoServicesCountryCode: countrydCombined.first,
        tileGroupStatus: tileStatus,
        probes: probes
    )
}

test("Region-info classifier accurately distinguishes CH/A mainland vs LL/A, ZP/A, and unknown") {
    expect(CompanionParsers.classifyRegionInfo("CH/A\0\0") == .chinaMainland(code: "CH/A"), "CH/A is China mainland")
    expect(CompanionParsers.classifyRegionInfo("ch/a") == .chinaMainland(code: "CH/A"), "case insensitive CH/A")
    expect(CompanionParsers.classifyRegionInfo("LL/A") == .overseas(code: "LL/A"), "LL/A is overseas")
    expect(CompanionParsers.classifyRegionInfo("ZP/A") == .overseas(code: "ZP/A"), "ZP/A is overseas")
    expect(CompanionParsers.classifyRegionInfo("") == .unknown, "empty -> unknown")
    expect(CompanionParsers.classifyRegionInfo(nil) == .unknown, "nil -> unknown")
}

test("csrutil parser detects enabled, disabled, and custom kext-signing-disabled states") {
    let enabled = CompanionParsers.parseCSRUtilOutput("System Integrity Protection status: enabled.")
    expect(enabled.isEnabled && !enabled.kextSigningDisabled, "enabled SIP blocks kext")

    let custom = CompanionParsers.parseCSRUtilOutput("""
    System Integrity Protection status: unknown (Custom Configuration).
    Configuration:
        Kext Signing: disabled
        Filesystem Protections: enabled
    """)
    expect(custom.isCustom && custom.kextSigningDisabled, "custom SIP with Kext Signing disabled allows kext")

    let disabled = CompanionParsers.parseCSRUtilOutput("System Integrity Protection status: disabled.")
    expect(!disabled.isEnabled && disabled.kextSigningDisabled, "disabled SIP allows kext")
}

test("Proxy mode classifier and Fake-IP detector cover all 4 proxy states accurately") {
    expect(CompanionParsers.classifyProxyMode(httpEnabled: true, httpsEnabled: false, socksEnabled: false, pacEnabled: false, activeIPv4UtunCount: 0) == .systemProxyOnly, "HTTP only")
    expect(CompanionParsers.classifyProxyMode(httpEnabled: false, httpsEnabled: false, socksEnabled: false, pacEnabled: false, activeIPv4UtunCount: 1) == .tunActive, "TUN only")
    expect(CompanionParsers.classifyProxyMode(httpEnabled: true, httpsEnabled: true, socksEnabled: false, pacEnabled: false, activeIPv4UtunCount: 1) == .tunAndSystemProxy, "TUN + SystemProxy dual mode")
    expect(CompanionParsers.classifyProxyMode(httpEnabled: false, httpsEnabled: false, socksEnabled: false, pacEnabled: false, activeIPv4UtunCount: 0) == .directOrRouter, "direct or router")

    expect(CompanionParsers.isFakeIPv4("198.18.0.12") && CompanionParsers.isFakeIPv4("198.19.255.1"), "198.18/15 is Fake-IP")
    expect(!CompanionParsers.isFakeIPv4("17.248.10.1") && !CompanionParsers.isFakeIPv4("198.20.0.1"), "non-Fake-IP excluded")
}

test("Apple Intelligence evaluator distinguishes CH/A vs overseas, AMFI bypass, and global language") {
    let readyOverseas = makeSnapshot(region: .overseas(code: "LL/A"), hasSpoofKext: true, primaryLanguage: "en-US")
    let evReady = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: readyOverseas, probesLoading: false)
    expect(evReady.readiness == .ready, "healthy overseas/spoofed Mac is ready")
    expect(evReady.steps[0].actions.isEmpty, "overseas Mac does not push enableMacosAI SIP actions")

    let chMac = makeSnapshot(region: .chinaMainland(code: "CH/A"), amfiBypass: true, primaryLanguage: "zh-Hans-CN", countrydCombined: ["CN"], countrydLocked: false)
    let evCH = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: chMac, probesLoading: false)
    if case .needsSetup(let n) = evCH.readiness {
        expect(n >= 3, "CH/A with AMFI bypass & CN language flags multiple issues")
    } else {
        expect(false, "CH/A unconfigured should need setup")
    }
    expect(evCH.checks.contains { $0.title.contains("AMFI") && $0.status == .fail }, "AMFI bypass flagged as fail")
    expect(evCH.checks.contains { $0.title.contains("SIP") }, "CH/A surfaces SIP kext check")
}

test("Apple News, International Maps, ChatGPT, and Private Relay evaluators accurately evaluate live signals") {
    let blockedProbes = NetworkProbeSnapshot(
        pepGcc: "CN", mapsTileReachable: false, siriReachable: false,
        pccRelayReachable: false, chatgptReachable: false, privateRelayReachable: false,
        fakeIPDetected: true, proxyMode: .systemProxyOnly
    )
    let blocked = makeSnapshot(locale: "zh_CN", regionCode: "CN", countrydCombined: ["CN"], countrydLocked: false, tileStatus: .chinaAutoNavi, probes: blockedProbes)

    let newsEv = ScenarioEvaluator.evaluate(.appleNews, snapshot: blocked, probesLoading: false)
    expect(newsEv.readiness != .ready, "CN locale + CN pep/gcc + AutoNavi is not ready for News")

    let mapsEv = ScenarioEvaluator.evaluate(.intlMaps, snapshot: blocked, probesLoading: false)
    expect(mapsEv.checks.contains { $0.status == .fail && $0.value.contains("高德") }, "AutoNavi detected as fail for Intl Maps")

    let gptEv = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: blocked, probesLoading: false)
    expect(gptEv.checks.contains { $0.status == .fail && $0.title.contains("OpenAI") }, "ChatGPT 403/unreachable flagged")

    let ready = makeSnapshot(region: .overseas(code: "ZP/A"))
    expect(ScenarioEvaluator.evaluate(.appleNews, snapshot: ready, probesLoading: false).readiness == .ready, "News ready on US locale + intl tiles")
    expect(ScenarioEvaluator.evaluate(.intlMaps, snapshot: ready, probesLoading: false).readiness == .ready, "Maps ready on intl tiles + TUN")
    expect(ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: ready, probesLoading: false).readiness == .ready, "ChatGPT ready when OpenAI & Siri pass")
    expect(ScenarioEvaluator.evaluate(.privateRelay, snapshot: ready, probesLoading: false).readiness == .ready, "Private Relay ready when mask.icloud.com reachable")
}

test("ProxyRuleGenerator produces tailored Clash, Surge, Shadowrocket, and Router rules per scenario") {
    let clashGPT = ProxyRuleGenerator.generate(client: .clashMihomo, scenarios: [.chatgptExtension, .appleIntelligence])
    expect(clashGPT.contains("rules:") && clashGPT.contains("DOMAIN-SUFFIX,openai.com,PROXY") && clashGPT.contains("PROCESS-NAME,SiriPreferenceExtension,PROXY"), "Clash rules include OpenAI & SiriPreferenceExtension")
    expect(!clashGPT.contains("tv.apple.com"), "unselected mediaSuite excluded")

    let surgeAI = ProxyRuleGenerator.generate(client: .surge, scenarios: [.appleIntelligence])
    expect(surgeAI.contains("[Rule]") && surgeAI.contains("增强模式") && surgeAI.contains("关闭「设为系统代理"), "Surge rules include dual-proxy warning")

    let newsOnly = ProxyRuleGenerator.generate(client: .shadowrocket, scenarios: [.appleNews])
    expect(newsOnly.contains("news-edge.apple.com") && newsOnly.contains("ls.apple.com") && !newsOnly.contains("openai.com"), "News-only rules scoped tightly")
}

test("Diagnostic report and AI Agent troubleshooting prompt remain sanitized and complete") {
    let snap = makeSnapshot(region: .chinaMainland(code: "CH/A"), amfiBypass: true)
    let report = CompanionPromptGenerator.diagnosticReport(snapshot: snap, appVersion: "1.0.0")
    expect(report.contains("MacOverseas 1.0.0") && report.contains("CH/A") && report.contains("AMFI_Bypass=true"), "report includes hardware & AMFI state")

    let prompt = CompanionPromptGenerator.aiTroubleshootingPrompt(snapshot: snap, focusScenario: .appleIntelligence, appVersion: "1.0.0")
    expect(prompt.contains("wloc") && prompt.contains("Surge") && prompt.contains("32001") && prompt.contains("install.sh pcc") && prompt.contains("/var/db/mac-location-preferences-probe/"), "AI prompt contains full safety & troubleshooting guide")
    expect(prompt.contains("发回给工具开发者的环境汇总"), "AI prompt asks for sanitized developer summary")
}

print("\(passed) CompanionCore tests passed.")
