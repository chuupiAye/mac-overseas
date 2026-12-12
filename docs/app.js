const SCENARIOS = [
  {
    id: "apple_intelligence",
    title: "Siri AI / Apple 智能",
    short: "写作工具、图乐园、照片消除扩图与新版 Siri",
    gates: "硬件区码（国行 CH/A 需伪装 LL/A）+ 定位与 countryd + 外区 ID + 全局英文 + TUN / PCC 中继",
    macgps: "推荐替代 wloc",
    sip: "仅国行需调 SIP（外版免）",
    sipRequiredForCH: true,
  },
  {
    id: "chatgpt_extension",
    title: "Siri ChatGPT 扩展",
    short: "Siri 无缝转交 OpenAI 处理联网查询与深度写作",
    gates: "依赖 Apple 智能前置 + OpenAI 支持节点（避开香港/大陆）+ SiriPreferenceExtension 走 TUN",
    macgps: "联动 Apple 智能",
    sip: "仅国行需调 SIP（外版免）",
    sipRequiredForCH: true,
  },
  {
    id: "apple_news",
    title: "Apple News & News+",
    short: "解锁美/英/加/澳区新闻聚合，可保留中文系统界面",
    gates: "MacGPS 海外定位 + 锁定 countryd + 系统地区 US/GB/CA/AU（AppleLocale）+ 代理放行",
    macgps: "核心必需",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
  {
    id: "intl_maps",
    title: "国际版苹果地图 & 3D",
    short: "去高德标，解锁 3D 精美城市、Look Around 街景与全球公交",
    gates: "MacGPS 定位海外 + 锁定 countryd 抵御国内 Wi-Fi + 清理 GeoServices + 代理 TUN 接管 ls.apple.com",
    macgps: "核心必需",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
  {
    id: "spotlight_weather",
    title: "聚焦搜索与国际天气",
    short: "恢复海外 Spotlight 知识卡片、Wiki 建议与国际气象雷达",
    gates: "系统地区非 CN + countryd 非 CN + 代理放行 *.smoot.apple.com",
    macgps: "推荐",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
  {
    id: "private_relay",
    title: "iCloud+ 私密代理",
    short: "非云上贵州外区 Apple ID 启用 Safari 双跳隐私中继",
    gates: "外区 iCloud+ 账号 + 代理放行 mask.icloud.com 与 *.apple-dns.net",
    macgps: "可选辅助",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
  {
    id: "media_suite",
    title: "TV+ / 图书 / 播客 / 健身",
    short: "Apple TV+、外区 Books 商店、播客榜单、Music 与 Fitness+",
    gates: "「媒体与购买项目」切外区 Apple ID（无需退主 iCloud）+ 对应媒体域名代理",
    macgps: "Fitness+ 可选",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
  {
    id: "dev_and_safety",
    title: "开发调试与安全回退",
    short: "CoreLocation 定位调试、精准大陆多边形纠偏与升级前一键还原",
    gates: "MacGPS 收藏与分享链接解析；升级 macOS 前一键恢复定位与解锁 countryd",
    macgps: "核心工具",
    sip: "无需关闭 SIP",
    sipRequiredForCH: false,
  },
];

const state = {
  region: "ch",
  proxy: "clash",
  proxyGroup: "PROXY",
  selected: new Set(["apple_intelligence", "chatgpt_extension", "apple_news", "intl_maps"]),
};

function showToast(msg) {
  const el = document.getElementById("toast");
  el.textContent = msg;
  el.classList.add("show");
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => el.classList.remove("show"), 2600);
}

async function copyText(text, toastMsg) {
  try {
    await navigator.clipboard.writeText(text);
    showToast(toastMsg || "已复制到剪贴板");
  } catch {
    const ta = document.createElement("textarea");
    ta.value = text;
    document.body.appendChild(ta);
    ta.select();
    document.execCommand("copy");
    ta.remove();
    showToast(toastMsg || "已复制到剪贴板");
  }
}

function renderMatrix() {
  const tbody = document.getElementById("matrix-body");
  tbody.innerHTML = SCENARIOS.map((s) => {
    const sipClass = s.sipRequiredForCH ? "orange" : "green";
    return `<tr>
      <td><strong>${s.title}</strong><br/><span style="color:var(--subtle);font-size:12px">${s.short}</span></td>
      <td>${s.gates}</td>
      <td><span class="badge accent">${s.macgps}</span></td>
      <td><span class="badge ${sipClass}">${s.sip}</span></td>
    </tr>`;
  }).join("");
}

function renderScenarioCards() {
  const wrap = document.getElementById("scenario-cards");
  wrap.innerHTML = SCENARIOS.map((s) => {
    const sel = state.selected.has(s.id) ? "selected" : "";
    return `<button type="button" class="sc-card ${sel}" data-sc="${s.id}">
      <strong>${state.selected.has(s.id) ? "✓ " : ""}${s.title}</strong>
      <span>${s.short}</span>
    </button>`;
  }).join("");

  wrap.querySelectorAll(".sc-card").forEach((btn) => {
    btn.addEventListener("click", () => {
      const id = btn.dataset.sc;
      if (state.selected.has(id) && state.selected.size > 1) {
        state.selected.delete(id);
      } else {
        state.selected.add(id);
      }
      renderAll();
    });
  });
}

function buildSteps() {
  const s = state.selected;
  const wantsAI = s.has("apple_intelligence") || s.has("chatgpt_extension");
  const isCH = state.region === "ch" || state.region === "unknown";
  const needsSIP = wantsAI && isCH;
  const needsMacGPS = s.has("apple_intelligence") || s.has("chatgpt_extension") || s.has("apple_news") || s.has("intl_maps") || s.has("spotlight_weather") || s.has("dev_and_safety");

  const steps = [];
  if (needsSIP) {
    steps.push({
      title: "国行前置：通过 enableMacosAI 在 IORegistry 伪装设备区码（LL/A）",
      desc: "仅 Apple Silicon（M1+）国行 CH/A 需要。先用时间机器备份；进入恢复模式 → 启动安全性实用工具勾选「降低安全性 → 允许用户管理内核扩展」→ 同一次恢复模式终端运行 <code>csrutil enable --without kext</code>（顺序不能反）→ 重启后运行 SkyBlue997/enableMacosAI 的 <code>sudo ./install.sh</code> 并在隐私与安全性点击允许后重启。",
      links: [{ label: "打开 enableMacosAI", href: "https://github.com/SkyBlue997/enableMacosAI" }],
      cmd: "sudo ./install.sh status && sudo ./install.sh pcc",
    });
  } else if (wantsAI) {
    steps.push({
      title: "外版 Mac 无需关 SIP 或装 kext！",
      desc: "你的 Mac 本身已通过设备区码资格门，千万不要额外关闭 SIP。直接进行账号、语言、MacGPS 与代理配置即可。",
    });
  }

  if (wantsAI || s.has("media_suite") || s.has("private_relay") || s.has("apple_news")) {
    const langNote = wantsAI
      ? "将系统语言与 Siri 语言统一设为 <strong>English (United States)</strong>（新 Siri 白名单仅认英文；需要中文 App 界面请保持全局英文并用 <code>enableMacosAI</code> 的 <code>perapp-zh</code> 逐 App 汉化）。"
      : "不需要把系统改成英文！保留中文界面即可（解锁 Apple News 时由 MacGPS 只切换地区为 <code>zh-Hans_US</code>）。";
    const idNote = s.has("private_relay")
      ? "iCloud+ 私密代理需要主 iCloud 账户也为非云上贵州外区 Apple ID。"
      : "在「系统设置 → 你的名字 → 媒体与购买项目」切换外区 Apple ID（美国/日本/英国等），不影响原主 iCloud 数据。";
    steps.push({
      title: "配置外区 Apple ID 与系统语言 / 地区",
      desc: `${idNote} ${langNote}`,
    });
  }

  if (needsMacGPS) {
    const extra = s.has("apple_news")
      ? "点「应用位置」时勾选「同时将系统地区改为 US（保留中文界面，解锁 Apple News）」。"
      : "点「应用位置」并重启 Mac 生效。";
    steps.push({
      title: "用 MacGPS 定位海外并锁定 countryd（彻底替代老旧 wloc）",
      desc: `打开 <strong>MacGPS（Mac位置修改）</strong> 选择海外坐标（如 Apple Park / 旧金山 / 东京），保持「海外地区同步 (Beta)」开启以锁定 <code>countryCodeCache.plist</code> 抵御周边国内 Wi-Fi 干扰。${extra}`,
      links: [{ label: "下载 MacGPS 最新版", href: "https://github.com/chuupiAye/macgps/releases" }],
    });
  }

  const proxyHint = state.proxy === "surge"
    ? "在 Surge Mac 中<strong>只开启「增强模式 (Enhanced Mode)」，务必关闭「设为系统代理 (System Proxy)」</strong>，开启 <code>udp-relay = true</code>，并将下方规则放到 <code>[Rule]</code> 最顶部。"
    : state.proxy === "clash"
      ? "在 Clash Verge / Mihomo 中开启 <strong>TUN 模式</strong>，节点开启 <code>udp: true</code>，把下方规则放到所有 Apple-CN / DIRECT / <code>17.0.0.0/8</code> / <code>GEOIP,CN</code> 之前。"
      : "在你的代理客户端/软路由中开启全局 TUN 或 UDP 443 转发，将下方规则置顶于所有直连规则之前。";
  steps.push({
    title: "应用下方专属代理规则（并彻底关闭 wloc MITM）",
    desc: `${proxyHint} 若曾照旧教程配过 <code>wloc</code>，务必关闭对 Apple 域名的 HTTPS MITM 解密。`,
  });

  if (s.has("chatgpt_extension")) {
    steps.push({
      title: "激活并验证 Siri ChatGPT 扩展",
      desc: "确保 OpenAI 域名与 <code>SiriPreferenceExtension</code> 走美/日/新等支持节点（避开香港）。如提示 <code>ChatGPT is unavailable</code>，临时切全局模式 + TUN，在「系统设置 → Apple 智能与 Siri → ChatGPT」关闭再重开开关刷新鉴权。",
    });
  }

  steps.push({
    title: "重启 Mac 并用只读体检 / 原生伴侣 App 验收",
    desc: "重启后打开本机苹果「地图」（左下角「法律」跳转 <code>gspe21-ssl.ls.apple.com</code> 即为纯国际服，无高德标；勿以 iPhone 查找 With You 误判）。如云端 Siri 报连接异常，可运行免 sudo 刷新 PCC 服务命令，不要连点触发 32001 限流。",
    cmd: "launchctl kickstart -k gui/$(id -u)/com.apple.privatecloudcomputed && launchctl kickstart -k gui/$(id -u)/com.apple.networkserviceproxy && launchctl kickstart -k gui/$(id -u)/com.apple.swtransparencyd",
  });

  return { steps, needsSIP };
}

function buildProxyRules() {
  const s = state.selected;
  const g = (state.proxyGroup || "PROXY").trim() || "PROXY";
  const blocks = [];

  if (s.has("apple_news") || s.has("intl_maps") || s.has("apple_intelligence") || s.has("spotlight_weather")) {
    blocks.push({
      title: "Apple 地图 / 定位 / 地理配置（去高德标 & 防黑格）",
      rules: [`DOMAIN-SUFFIX,ls.apple.com,${g}`],
    });
  }
  if (s.has("apple_news")) {
    blocks.push({
      title: "Apple News & News+",
      rules: [
        `DOMAIN-SUFFIX,news-edge.apple.com,${g}`,
        `DOMAIN-SUFFIX,news-events.apple.com,${g}`,
        `DOMAIN-SUFFIX,apple.news,${g}`,
      ],
    });
  }
  if (s.has("apple_intelligence") || s.has("chatgpt_extension") || s.has("spotlight_weather")) {
    blocks.push({
      title: "Siri / Spotlight 联网建议 / Apple Intelligence PCC 中继",
      rules: [
        `DOMAIN,guzzoni.apple.com,${g}`,
        `DOMAIN-SUFFIX,smoot.apple.com,${g}`,
        `DOMAIN-SUFFIX,siri.apple.com,${g}`,
        `DOMAIN-SUFFIX,cp4.cloudflare.com,${g}`,
        `DOMAIN-SUFFIX,apple-relay.apple.com,${g}`,
        `DOMAIN-SUFFIX,apple-relay.cloudflare.com,${g}`,
        `DOMAIN-SUFFIX,apple-relay.fastly-edge.com,${g}`,
        `DOMAIN-SUFFIX,apple-relay.mask.apple-dns.net,${g}`,
      ],
    });
  }
  if (s.has("private_relay") || s.has("apple_intelligence")) {
    blocks.push({
      title: "iCloud Private Relay / OHTTP 隐私中继",
      rules: [
        `DOMAIN-SUFFIX,mask.icloud.com,${g}`,
        `DOMAIN-SUFFIX,mask-h2.icloud.com,${g}`,
        `DOMAIN-SUFFIX,mask-api.icloud.com,${g}`,
        `DOMAIN-SUFFIX,mask-api.fe.apple-dns.net,${g}`,
        `DOMAIN-SUFFIX,mask.apple-dns.net,${g}`,
        `DOMAIN-SUFFIX,mask-t.apple-dns.net,${g}`,
      ],
    });
  }
  if (s.has("chatgpt_extension")) {
    blocks.push({
      title: "Siri ChatGPT 扩展（OpenAI，避开香港/大陆节点）",
      rules: [
        `DOMAIN-SUFFIX,openai.com,${g}`,
        `DOMAIN-SUFFIX,chatgpt.com,${g}`,
        `DOMAIN-SUFFIX,oaiusercontent.com,${g}`,
      ],
    });
  }
  if (s.has("media_suite")) {
    blocks.push({
      title: "Apple TV+ / Books / Podcasts / Fitness+",
      rules: [
        `DOMAIN-SUFFIX,tv.apple.com,${g}`,
        `DOMAIN-SUFFIX,uts-api.itunes.apple.com,${g}`,
        `DOMAIN-SUFFIX,books.apple.com,${g}`,
        `DOMAIN-SUFFIX,podcasts.apple.com,${g}`,
        `DOMAIN-SUFFIX,fitness.apple.com,${g}`,
      ],
    });
  }

  const procs = [
    `PROCESS-NAME,assistantd,${g}`,
    `PROCESS-NAME,Siri,${g}`,
    `PROCESS-NAME,SiriPreferenceExtension,${g}`,
    `PROCESS-NAME,BlackPowderInferenceExtension,${g}`,
    `PROCESS-NAME,generativeexperiencesd,${g}`,
    `PROCESS-NAME,modelmanagerd,${g}`,
  ];
  const needsProc = s.has("apple_intelligence") || s.has("chatgpt_extension");

  const lines = [];
  if (state.proxy === "clash") {
    lines.push("# Mac外区伴侣 · Clash Verge Rev / Mihomo 规则片段");
    lines.push("# 放到所有 Apple-CN / DIRECT / IP-CIDR,17.0.0.0/8 / GEOIP,CN 之前，开启 TUN + 节点 udp: true");
    lines.push("rules:");
    for (const b of blocks) {
      lines.push(`  # ${b.title}`);
      for (const r of b.rules) lines.push(`  - ${r}`);
    }
    if (needsProc) {
      lines.push("  # 系统 AI 守护进程（防直连 17.0.0.0/8）");
      for (const p of procs) lines.push(`  - ${p}`);
      lines.push("");
      lines.push("# 若开启 fake-ip 且 Siri/PCC 超时，在 dns.fake-ip-filter 追加：");
      lines.push("# - '*.apple-relay.*'");
      lines.push("# - 'cp4.cloudflare.com'");
      lines.push("# - '*.icloud.com'");
      lines.push("# - 'guzzoni.apple.com'");
      lines.push("# - 'smoot.apple.com'");
    }
  } else if (state.proxy === "surge") {
    lines.push("# Mac外区伴侣 · Surge for Mac 规则片段");
    lines.push("# 重要：只开启「增强模式 (Enhanced Mode)」，关闭「设为系统代理 (System Proxy)」，开启 udp-relay = true");
    lines.push("[Rule]");
    for (const b of blocks) {
      lines.push(`# ${b.title}`);
      for (const r of b.rules) lines.push(r);
    }
    if (needsProc) {
      lines.push("# 系统 AI 守护进程");
      for (const p of procs) lines.push(p);
    }
  } else if (state.proxy === "shadowrocket") {
    lines.push("# Mac外区伴侣 · Shadowrocket / Stash / Loon 规则片段");
    lines.push("# 放到所有 Apple-CN / DIRECT / GEOIP,CN 之前，开启 UDP 转发并关闭 Apple MITM");
    for (const b of blocks) {
      lines.push(`# ${b.title}`);
      for (const r of b.rules) lines.push(r);
    }
  } else {
    lines.push("# Mac外区伴侣 · 软路由 / 旁路由透明网关规则片段");
    lines.push("# 放到直连规则之前，并确保旁路由放行 UDP 443（QUIC / OHTTP）");
    for (const b of blocks) {
      lines.push(`# ${b.title}`);
      for (const r of b.rules) lines.push(r);
    }
  }
  return lines.join("\n");
}

function buildAIPrompt() {
  const chosen = SCENARIOS.filter((x) => state.selected.has(x.id)).map((x) => x.title).join("、");
  const regionText = state.region === "ch" ? "国行 Mac（CH/A）" : state.region === "overseas" ? "海外版 Mac" : "未确认销售区码";
  const proxyLabel = { clash: "Clash Verge / Mihomo", surge: "Surge for Mac", shadowrocket: "Shadowrocket / Loon / Stash", router: "软路由 / 旁路由" }[state.proxy];

  return [
    `我正在这台 Mac（${regionText}，代理：${proxyLabel}）上使用 MacGPS / Mac外区伴侣解锁以下外区功能：${chosen}。`,
    "请你作为运行在我这台 Mac 上的 AI 排障专家，先通过只读命令核查真实环境，再帮我定位根因并给出/执行安全修复方案（同时输出一份脱敏环境汇总方便发给工具作者）。",
    "",
    "1. 请先执行只读核查（如你不能直接运行终端命令，请发给我运行后再把输出贴给你）：",
    "   - ioreg -ard1 -c IOPlatformExpertDevice | plutil -p - | grep region-info",
    "   - sw_vers && uname -m && defaults read -g AppleLanguages | head -n 4 && defaults read -g AppleLocale",
    "   - csrutil status; nvram boot-args 2>/dev/null || true",
    "   - ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist 2>&1",
    "   - curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc && echo",
    "   - scutil --proxy && scutil <<< 'show State:/Network/Global/IPv4'",
    "   - dig +short guzzoni.apple.com apple-relay.mask.apple-dns.net api.openai.com",
    "2. 重点核查我的代理客户端实际配置：",
    "   - 是否开启 TUN / 增强模式与节点 UDP 转发（Surge 请只开增强模式、关闭系统代理）；",
    "   - 是否已彻底关闭旧版 wloc 残留的对 Apple 域名的 MITM 解密；",
    "   - ls.apple.com、guzzoni.apple.com、smoot.apple.com、apple-relay.*、cp4.cloudflare.com、mask.icloud.com、openai.com、chatgpt.com 与 assistantd/Siri/SiriPreferenceExtension 进程是否排在 Apple-CN / DIRECT / 17.0.0.0/8 之前。",
    "   - 若装有 enableMacosAI（RegionSpoof.kext），核查全局语言是否为 English (US) 并可运行只读命令 sudo ./install.sh pcc（遇 32001 限流勿连点，不要删证明库）。",
    "3. 安全红线：严禁删除 /var/db/mac-location-preferences-probe/ 下的 MacGPS 原始备份；任何修改配置或 sudo 操作前须先备份并征得我确认。",
    "4. 输出要求：大白话说明根因 + 修复步骤 + 一段不含密码、订阅链接、经纬度或真实 IP 的脱敏汇总。"
  ].join("\n");
}

function renderAll() {
  renderScenarioCards();

  document.getElementById("region-check-tip").classList.toggle("hidden", state.region !== "unknown");

  const { steps, needsSIP } = buildSteps();
  const sipBadge = document.getElementById("roadmap-sip-badge");
  sipBadge.textContent = needsSIP ? "国行 AI 需调整 SIP" : "全程无需关闭 SIP";
  sipBadge.className = `badge ${needsSIP ? "orange" : "green"}`;

  const selectedNames = SCENARIOS.filter((s) => state.selected.has(s.id)).map((s) => s.title);
  document.getElementById("roadmap-summary").textContent = `已选 ${selectedNames.length} 个场景 · 共 ${steps.length} 步`;

  const ol = document.getElementById("roadmap-steps");
  ol.innerHTML = steps.map((st, idx) => {
    let actionsHTML = "";
    if (st.links || st.cmd) {
      const parts = [];
      for (const l of st.links || []) {
        parts.push(`<a class="mini-copy" style="text-decoration:none" href="${l.href}" target="_blank" rel="noopener">${l.label} ↗</a>`);
      }
      if (st.cmd) {
        parts.push(`<button type="button" class="mini-copy" data-copy="${st.cmd.replace(/"/g, "&quot;")}">复制终端命令</button>`);
      }
      actionsHTML = `<div class="step-actions">${parts.join("")}</div>`;
    }
    return `<li class="step-item">
      <div class="step-item-head">
        <span class="step-num">${idx + 1}</span>
        <strong>${st.title}</strong>
      </div>
      <p>${st.desc}</p>
      ${actionsHTML}
    </li>`;
  }).join("");

  const proxyNames = { clash: "Clash Verge / Mihomo", surge: "Surge for Mac", shadowrocket: "Shadowrocket / Loon / Stash", router: "软路由 / 旁路由" };
  document.getElementById("rules-subtitle").textContent = `当前适配：${proxyNames[state.proxy]} · 策略组：${state.proxyGroup || "PROXY"}`;
  document.getElementById("rules-output").textContent = buildProxyRules();
  document.getElementById("ai-prompt-output").textContent = buildAIPrompt();

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.onclick = () => copyText(btn.dataset.copy, "已复制命令到剪贴板");
  });
}

document.querySelectorAll("#region-options .chip").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll("#region-options .chip").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    state.region = btn.dataset.region;
    renderAll();
  });
});

document.querySelectorAll("#proxy-options .chip").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll("#proxy-options .chip").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    state.proxy = btn.dataset.proxy;
    renderAll();
  });
});

document.getElementById("proxy-group-input").addEventListener("input", (e) => {
  state.proxyGroup = e.target.value.trim() || "PROXY";
  renderAll();
});

document.querySelectorAll(".preset-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    const p = btn.dataset.preset;
    if (p === "news_maps") {
      state.selected = new Set(["apple_news", "intl_maps", "spotlight_weather"]);
    } else if (p === "siri_ai") {
      state.selected = new Set(["apple_intelligence", "chatgpt_extension", "intl_maps"]);
    } else {
      state.selected = new Set(SCENARIOS.map((s) => s.id));
    }
    renderAll();
    showToast("已切换场景预设");
  });
});

document.getElementById("copy-rules-btn").addEventListener("click", () => {
  copyText(buildProxyRules(), "已复制专属代理规则");
});

document.getElementById("copy-ai-prompt-btn").addEventListener("click", () => {
  copyText(buildAIPrompt(), "已复制 AI 排障提示词，粘贴给本机 AI Agent 即可");
});

renderMatrix();
renderAll();
