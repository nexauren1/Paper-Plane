(() => {
  const languageNames = {
    af: "Afrikaans", am: "አማርኛ", ar: "العربية", ast: "Asturianu",
    az: "Azərbaycanca", ba: "Башҡортса", be: "Беларуская", bn: "বাংলা",
    br: "Brezhoneg",
    bs: "Bosanski", bg: "Български", ca: "Català", ceb: "Cebuano", cs: "Čeština",
    cy: "Cymraeg", da: "Dansk", de: "Deutsch", el: "Ελληνικά",
    en: "English", es: "Español", et: "Eesti", fa: "فارسی",
    fi: "Suomi", fr: "Français", ff: "Fulfulde", fy: "Frysk",
    ga: "Gaeilge", gd: "Gàidhlig", gl: "Galego",
    gu: "ગુજરાતી", ha: "Hausa", he: "עברית", hi: "हिन्दी",
    hr: "Hrvatski", ht: "Kreyòl ayisyen",
    hu: "Magyar", hy: "Հայերեն", id: "Bahasa Indonesia", ig: "Igbo",
    ilo: "Ilokano", is: "Íslenska", it: "Italiano",
    ja: "日本語", jv: "Basa Jawa", ka: "ქართული", kk: "Қазақша",
    km: "ខ្មែរ", kn: "ಕನ್ನಡ", ko: "한국어", lb: "Lëtzebuergesch",
    lg: "Luganda", ln: "Lingála", lo: "ລາວ",
    lt: "Lietuvių", lv: "Latviešu", mk: "Македонски", mg: "Malagasy",
    ml: "മലയാളം",
    mn: "Монгол", mr: "मराठी", ms: "Bahasa Melayu", my: "မြန်မာ",
    ne: "नेपाली", nl: "Nederlands", no: "Norsk", ns: "Sepedi",
    oc: "Occitan", or: "ଓଡ଼ିଆ", pa: "ਪੰਜਾਬੀ",
    pl: "Polski", ps: "پښتو", pt: "Português", ro: "Română",
    ru: "Русский", sd: "سنڌي", si: "සිංහල", sk: "Slovenčina",
    sl: "Slovenščina", so: "Soomaali",
    sq: "Shqip", sr: "Српски", ss: "siSwati", su: "Basa Sunda",
    sv: "Svenska", sw: "Kiswahili",
    ta: "தமிழ்", th: "ไทย", tl: "Filipino", tn: "Setswana", tr: "Türkçe",
    uk: "Українська", ur: "اردو", uz: "Oʻzbekcha", vi: "Tiếng Việt",
    wo: "Wolof", xh: "isiXhosa", yi: "ייִדיש", yo: "Yorùbá",
    zh: "中文", zu: "isiZulu"
  };
  const supported = Object.keys(languageNames);
  const sourceTargets = [];
  let activeLanguage = "pt";
  let busy = false;

  function trimEdges(raw, translated) {
    const leading = (raw.match(/^\s*/) || [""])[0];
    const trailing = (raw.match(/\s*$/) || [""])[0];
    return leading + translated + trailing;
  }

  function addTarget(read, write, original) {
    if (!original || !original.trim() || original.trim().length > 1000) return;
    sourceTargets.push({ read, write, original });
  }

  function collectTargets() {
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const node = walker.currentNode;
      const parent = node.parentElement;
      if (!parent || parent.closest("script,style,noscript,svg,code,pre,.brand,.language-picker,.site-translation-status")) continue;
      const original = node.nodeValue || "";
      if (original.trim().length < 2) continue;
      addTarget(() => node.nodeValue || "", value => { node.nodeValue = value; }, original);
    }

    for (const element of document.querySelectorAll("input[placeholder],textarea[placeholder],[aria-label],[title]")) {
      for (const attribute of ["placeholder", "aria-label", "title"]) {
        const original = element.getAttribute(attribute);
        if (!original) continue;
        addTarget(
          () => element.getAttribute(attribute) || "",
          value => element.setAttribute(attribute, value),
          original
        );
      }
    }

    if (document.title) {
      addTarget(() => document.title, value => { document.title = value; }, document.title);
    }
    for (const selector of ['meta[name="description"]', 'meta[property="og:description"]']) {
      const meta = document.querySelector(selector);
      const original = meta?.getAttribute("content");
      if (meta && original) {
        addTarget(() => meta.getAttribute("content") || "", value => meta.setAttribute("content", value), original);
      }
    }
  }

  function addPicker() {
    const nav = document.querySelector(".nav");
    if (!nav || nav.querySelector(".language-picker")) return;
    const label = document.createElement("label");
    label.className = "language-picker";
    label.setAttribute("aria-label", "Selecionar idioma");
    const select = document.createElement("select");
    select.setAttribute("aria-label", "Selecionar idioma");
    for (const code of supported) {
      const option = document.createElement("option");
      option.value = code;
      option.textContent = languageNames[code];
      select.appendChild(option);
    }
    const saved = (localStorage.getItem("paper-plane-site-language") || navigator.language || "pt")
      .toLowerCase().split("-")[0];
    select.value = supported.includes(saved) ? saved : "pt";
    select.addEventListener("change", () => applyLanguage(select.value));
    label.appendChild(select);
    nav.appendChild(label);

    const navLinks = nav.querySelector(".navlinks");
    if (navLinks && !navLinks.querySelector('a[href="/privacy"]')) {
      const privacy = document.createElement("a");
      privacy.href = "/privacy";
      privacy.textContent = "Privacidade";
      navLinks.appendChild(privacy);
    }
  }

  async function translateBatch(texts, language) {
    const response = await fetch("/v1/site/translate", {
      method: "POST",
      headers: { "Content-Type": "application/json", "Accept": "application/json" },
      body: JSON.stringify({ sourceLanguage: "pt", language, texts })
    });
    if (!response.ok) throw new Error("translation-request-failed");
    const payload = await response.json();
    if (!Array.isArray(payload.translations) || payload.translations.length !== texts.length) {
      throw new Error("invalid-translation-response");
    }
    return payload.translations;
  }

  async function applyLanguage(language) {
    if (!supported.includes(language) || busy) return;
    activeLanguage = language;
    localStorage.setItem("paper-plane-site-language", language);
    document.documentElement.lang = language;
    const select = document.querySelector(".language-picker select");
    if (select) select.value = language;
    for (const target of sourceTargets) target.write(target.original);
    const status = document.querySelector(".site-translation-status");
    if (language === "pt") {
      if (status) status.textContent = "";
      return;
    }

    busy = true;
    if (status) status.textContent = "A traduzir o site…";
    if (select) select.disabled = true;
    document.body.classList.add("translating");
    const batches = [];
    for (let i = 0; i < sourceTargets.length; i += 45) batches.push(sourceTargets.slice(i, i + 45));
    try {
      for (const batch of batches) {
        if (activeLanguage !== language) return;
        const values = await translateBatch(batch.map(item => item.original.trim()), language);
        batch.forEach((item, index) => {
          const raw = item.original;
          const translated = String(values[index] ?? "").trim();
          if (translated) item.write(trimEdges(raw, translated));
        });
      }
      if (status) status.textContent = "";
    } catch (error) {
      console.warn("Paper Plane website translation unavailable:", error);
      // Avoid a half-translated page when a later batch fails.
      for (const target of sourceTargets) target.write(target.original);
      if (status) status.textContent = "A tradução não está disponível agora. O texto original foi mantido.";
    } finally {
      busy = false;
      if (select) select.disabled = false;
      document.body.classList.remove("translating");
    }
  }

  function start() {
    addPicker();
    const preferred = (localStorage.getItem("paper-plane-site-language") || navigator.language || "pt")
      .toLowerCase().split("-")[0];
    const initial = supported.includes(preferred) ? preferred : "pt";

    if ((location.pathname === "/privacy" || location.pathname === "/terms") &&
        !document.querySelector(".machine-translation-note")) {
      const note = document.createElement("p");
      note.className = "meta machine-translation-note";
      note.textContent = "Tradução automática para conveniência. Em caso de diferença, prevalece a versão original em português.";
      document.querySelector("main")?.prepend(note);
    }

    if (!document.querySelector(".site-translation-status")) {
      const status = document.createElement("p");
      status.className = "meta site-translation-status";
      status.setAttribute("role", "status");
      status.setAttribute("aria-live", "polite");
      status.textContent = "A carregar idioma…";
      document.querySelector(".nav")?.append(status);
    }

    collectTargets();
    const select = document.querySelector(".language-picker select");
    if (select) select.value = initial;
    applyLanguage(initial);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start, { once: true });
  } else {
    start();
  }
})();
