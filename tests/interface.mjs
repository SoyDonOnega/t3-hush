// One pass over everything this interface changes, in one hidden browser. See run.sh.
import { createRequire } from "node:module";
import fs from "node:fs";
import path from "node:path";

const [, , source, link, origin, web, box, clientSettings] = process.argv;
const { chromium } = createRequire(source + "/apps/web/package.json")("playwright");
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const TYPES = { js: "text/javascript", css: "text/css", html: "text/html", svg: "image/svg+xml", png: "image/png", woff2: "font/woff2", json: "application/json", wasm: "application/wasm", ico: "image/x-icon" };

let browser;
try {
  browser = await chromium.launchPersistentContext(box + "/profile", {
    ...(fs.existsSync(CHROME) ? { executablePath: CHROME } : {}),
    viewport: { width: 1440, height: 900 },
    colorScheme: "dark",
    locale: "en-US",
  });
} catch (error) {
  console.log("no browser:", String(error).slice(0, 300));
  process.exit(2);
}
await browser.grantPermissions(["local-network-access"], { origin }).catch(() => {});
// The files of the interface come from its folder; the rest, from T3 Code.
await browser.route(origin + "/**", async (route) => {
  const request = route.request();
  let name = path.join(web, new URL(request.url()).pathname);
  if (request.isNavigationRequest()) name = path.join(web, "index.html");
  if (request.method() === "GET" && fs.existsSync(name) && fs.statSync(name).isFile())
    return route.fulfill({ body: fs.readFileSync(name), contentType: TYPES[path.extname(name).slice(1)] ?? "application/octet-stream" });
  return route.continue();
});
const settings = JSON.parse(fs.readFileSync(clientSettings, "utf8"));
const p = browser.pages()[0];
const errors = [];
p.on("pageerror", (error) => errors.push(String(error).slice(0, 200)));

const press = (key, times = 1) => (async () => { for (let i = 0; i < times; i++) await p.keyboard.press(key); })();
/** A key as a Spanish keyboard sends it. */
const send = (init) =>
  p.evaluate((init) => document.activeElement.dispatchEvent(new KeyboardEvent("keydown", { bubbles: true, cancelable: true, composed: true, ...init })), init);
/** Where the keyboard is. */
const at = () =>
  p.evaluate(() => {
    const a = document.activeElement;
    if (a.closest("[data-terminal-owner]")) return "terminal";
    if (a.isContentEditable) return "write";
    if (a.matches('[data-workspace-area="sidebar"] input[type=search]')) return "search";
    if (a.dataset.sidebarRow) return "row";
    if (a.dataset.settingsSection) return a.dataset.settingsSection;
    if (a.hasAttribute("data-surface-list")) return "surfaces";
    return a.tagName.toLowerCase() + " " + (a.getAttribute("aria-label") ?? "");
  });
const row = () => p.evaluate(() => document.activeElement.dataset.sidebarRow ?? null);
const route = () => p.evaluate(() => location.pathname);
const count = (selector) => p.evaluate((s) => [...document.querySelectorAll(s)].filter((e) => e.checkVisibility()).length, selector);
const threads = () => count("[data-thread-item] [data-sidebar-row]");
const rotation = (selector) => p.evaluate((s) => getComputedStyle(document.querySelector(s), "::before").rotate, selector);
const box$ = () => p.locator("[contenteditable=true]:visible").first();
const sidebarOpen = () => p.evaluate(() => document.querySelector("[data-sidebar-state]")?.dataset.sidebarState === "expanded");
const open = async (title) => {
  await p.locator('[data-workspace-area="sidebar"]').getByText(title, { exact: true }).first().click();
  await is(at, "write").catch(() => box$().click());
};
/** Waits for a value instead of a fixed time, so a pass takes as little as the machine needs. */
async function is(read, wanted, ms = 6000) {
  const end = Date.now() + ms;
  let value;
  do {
    value = await read();
    if (typeof wanted === "function" ? wanted(value) : value === wanted) return value;
    await p.waitForTimeout(40);
  } while (Date.now() < end);
  throw new Error("got " + JSON.stringify(value) + (typeof wanted === "function" ? "" : ", wanted " + JSON.stringify(wanted)));
}
/** Moves with a key until something is true. */
async function until(key, done, max = 40) {
  for (let i = 0; i < max; i++) {
    if (await done()) return;
    await press(key);
    await p.waitForTimeout(60);
  }
  if (!(await done())) throw new Error("not reached with " + key);
}

/** Presses a key that a slow machine can miss while something still opens. */
async function firmly(key, read, wanted) {
  for (let left = 2; left > 0; left--) {
    await press(key);
    try {
      return await is(read, wanted, 2000);
    } catch {}
  }
  await press(key);
  await is(read, wanted);
}

const failures = [];
let passed = 0;
async function check(name, run) {
  const began = Date.now();
  try {
    // A second chance from a known place: something broken fails both times, a slow moment does not.
    await run().catch(async (error) => {
      console.log("again: " + name + ": " + String(error.message ?? error).split("\n")[0].slice(0, 220));
      await home();
      await run();
    });
    passed++;
    console.log("ok   " + name + " (" + (Date.now() - began) + " ms)");
  } catch (error) {
    failures.push(name);
    console.log("FAIL " + name + ": " + String(error.message ?? error).split("\n")[0].slice(0, 220));
    await p.screenshot({ path: box + "/shots/" + name.replace(/\W+/g, "-") + ".png" }).catch(() => {});
    await home().catch(() => {});
  }
}
/** A known place to go on from after a failure. */
async function home() {
  await p.goto(origin + "/");
  await p.waitForSelector("[data-thread-item]", { timeout: 20000 });
  if (!(await sidebarOpen())) await press("Meta+Shift+L");
  // Without threads there is nothing to open: they come back one by one.
  for (let i = 0; i < 6 && (await threads()) < 3; i++) {
    await box$().click();
    await press("Control+Z");
    await p.waitForTimeout(400);
  }
  await open("Hilo Uno");
}

try {
  await p.addInitScript((mine) => {
    const key = "t3code:client-settings:v1";
    if (localStorage.getItem(key + ":test")) return;
    localStorage.setItem(key + ":test", "1");
    localStorage.setItem(key, JSON.stringify(mine));
  }, settings);
  // The app can move on to another page while this one opens. If it did not get in, home() fails below.
  await p.goto(link).catch((error) => {
    if (!String(error).includes("ERR_ABORTED")) throw error;
  });
  await p.waitForTimeout(2500);
  const start = p.getByRole("button", { name: "Start", exact: true });
  if (await start.count()) await start.click();
  // T3 Code goes to its first page by itself, which can cut this one short.
  await home().catch(() => p.waitForTimeout(1000).then(home)).catch(() => p.waitForTimeout(3000).then(home));
} catch (error) {
  await p.screenshot({ path: box + "/shots/start.png" }).catch(() => {});
  console.log("FAIL opens: " + String(error).split("\n")[0], errors.join(" | "));
  await browser.close();
  process.exit(1);
}

// The list of threads
await check("Tab chooses in the list and Tab goes back", async () => {
  await press("Tab");
  await is(at, "row");
  await is(() => rotation(":focus"), "-45deg");
  const first = await row();
  // The open thread is the last one, so the others are above it.
  await press("ArrowUp");
  await is(row, (key) => key !== first && key !== null);
  await press("Tab");
  await is(at, "write");
  await press("Tab");
  await is(at, "row");
  await press("Escape");
  await is(at, "write");
});
await check("up from the first row reaches the search", async () => {
  await press("Tab");
  await is(at, "row");
  await until("ArrowUp", async () => (await at()) === "search");
  await press("ArrowDown");
  await is(at, "row");
  await press("ArrowUp");
  await is(at, "search");
  await press("Escape");
  await is(at, "write");
});
await check("Cmd+E searches the threads and Enter opens one", async () => {
  await press("Meta+E");
  await is(at, "search");
  await p.keyboard.type("Tres");
  await is(() => count("#sidebar-thread-search-results [role=option]"), (n) => n > 0);
  await until("ArrowDown", () => p.evaluate(() => !!document.querySelector("#sidebar-thread-search-results [aria-selected=true]")), 3);
  await press("Enter");
  await is(() => p.title(), (title) => title.includes("Tres"));
  await is(at, "write");
  await is(() => p.locator('[data-workspace-area="sidebar"] input[type=search]').inputValue(), "");
});
await check("Enter in the list opens the thread, ready to write", async () => {
  await press("Tab");
  await is(at, "row");
  await until("ArrowDown", () => p.evaluate(() => document.activeElement.textContent.includes("Hilo Dos")), 12).catch(() =>
    until("ArrowUp", () => p.evaluate(() => document.activeElement.textContent.includes("Hilo Dos")), 12));
  await press("Enter");
  await is(() => p.title(), (title) => title.includes("Dos"));
  await is(at, "write");
});
await check("a closed sidebar opens to choose and closes after", async () => {
  await press("Meta+Shift+L");
  await is(sidebarOpen, false);
  await press("Tab");
  await is(at, "row");
  await is(sidebarOpen, true);
  await press("Escape");
  await is(sidebarOpen, false);
  await is(at, "write");
  await press("Meta+Shift+L");
  await is(sidebarOpen, true);
});

// Closing and starting threads
await check("Ctrl+Space settles and Ctrl+Z brings back, one after another", async () => {
  await open("Hilo Dos");
  const all = await threads();
  await press("Control+Space");
  await is(threads, all - 1);
  await open("Hilo Tres");
  await press("Control+Space");
  await is(threads, all - 2);
  await press("Control+Z");
  await is(() => p.title(), (title) => title.includes("Tres"));
  await press("Control+Z");
  await is(() => p.title(), (title) => title.includes("Dos"));
  await is(threads, all);
});
await check("Delete in the list settles", async () => {
  await open("Hilo Dos");
  const all = await threads();
  await press("Tab");
  await is(at, "row");
  await press("Delete");
  await is(threads, all - 1);
  await press("Escape");
  await is(at, "write");
  await press("Control+Z");
  await is(threads, all);
});
await check("Option+Space starts a thread and Ctrl+Space drops the draft", async () => {
  await open("Hilo Uno");
  await press("Alt+Space");
  await is(route, (at) => at.startsWith("/draft/"));
  await is(at, "write");
  await is(() => p.getByText("or start without a project").count(), 0);
  await press("Control+Space");
  await is(route, (at) => !at.startsWith("/draft/"));
  await is(at, "write");
});
await check("Option+Shift+Space asks for the project", async () => {
  await press("Alt+Shift+Space");
  await is(() => count("[data-slot=command-item], [role=option]"), (n) => n > 0);
  await until("Escape", async () => (await at()) === "write", 4);
});
await check("Option+Shift+N starts without a project", async () => {
  await press("Alt+Shift+N");
  await is(route, (at) => at.startsWith("/draft/"));
  await press("Control+Space");
  await is(route, (at) => !at.startsWith("/draft/"));
  await open("Hilo Uno");
});
await check("Ctrl+Option+Space opens the snooze menu", async () => {
  await press("Control+Alt+Space");
  await is(() => count("[role=menuitem], [role=option]"), (n) => n > 1);
  await press("Escape");
  await is(() => count("[role=menuitem], [role=option]"), 0);
  await box$().click();
});

await check("the search of the threads is a magnifier without a word", async () => {
  const search = p.locator('[data-workspace-area="sidebar"] input[type=search]');
  const looks = () => search.evaluate((e) => {
    const icon = e.closest("div.flex-1").querySelector("svg");
    return [icon.checkVisibility({ opacityProperty: true }), e.placeholder].join();
  });
  await is(looks, "true,");
  await p.screenshot({ path: box + "/shots/search.png" });
  await press("Meta+E");
  await is(at, "search");
  await is(looks, "true,");
  await press("Escape");
  await is(at, "write");
});

// The message box
await check("the message box is bare: no hint, microphone or send button", async () => {
  await is(at, "write");
  const names = await p.evaluate(() => {
    const surface = [...document.querySelectorAll("[data-chat-composer-main-surface]")].find((e) => e.checkVisibility());
    return [...surface.querySelectorAll("button")].filter((e) => e.checkVisibility()).map((e) => e.getAttribute("aria-label") ?? e.textContent).join(" | ");
  });
  if (/send|dictat|micro|voice|attach/i.test(names)) throw new Error("buttons: " + names);
  await is(() => p.evaluate(() => getComputedStyle(document.activeElement).caretColor), "rgba(0, 0, 0, 0)");
  await is(() => p.getByText(/^Ask anything/).count(), 0);
});
await check("Cmd+N attaches files", async () => {
  const chooser = p.waitForEvent("filechooser", { timeout: 4000 });
  await press("Meta+N");
  await chooser;
});
await check("Cmd+M chooses the model", async () => {
  await box$().click();
  await press("Meta+M");
  await is(() => p.getByText(/Opus|Sonnet|Haiku/).count(), (n) => n > 2);
  await press("Escape");
  await is(at, "write");
});

// Pages and windows
await check("Cmd+J opens the filter of the list, not the terminal", async () => {
  await press("Meta+J");
  await is(() => count("[role=menu], [role=listbox], [role=dialog]"), (n) => n > 0);
  await is(() => count("[data-terminal-owner]"), 0);
  await press("Escape");
  await is(() => count("[role=menu], [role=listbox], [role=dialog]"), 0);
  await box$().click();
});
for (const [key, page] of [["I", "/issues"], ["Y", "/pull-requests"]])
  await check("Cmd+" + key + " opens " + page + " and Esc goes back to write", async () => {
    await press("Meta+" + key);
    await is(route, (at) => at.startsWith(page));
    await p.waitForTimeout(400);
    await press("Escape");
    await is(route, (at) => !at.startsWith(page));
    await is(at, "write");
  });
await check("Cmd+U opens the usage", async () => {
  await press("Meta+U");
  await is(() => count("[role=dialog]"), 1);
  await press("Escape");
  await is(() => count("[role=dialog]"), 0);
  await is(at, "write");
});
await check("Settings open in their search and the arrows go down the list", async () => {
  await send({ key: ",", code: "Comma", metaKey: true });
  await is(route, (at) => at.startsWith("/settings"));
  await is(at, "input Search settings");
  // The page holds the search focused for some frames while it opens.
  await p.waitForTimeout(400);
  await firmly("ArrowDown", at, "/settings/general");
  await press("ArrowDown");
  await is(at, "/settings/appearance");
  await is(() => rotation(":focus"), "-45deg");
  await press("ArrowUp", 2);
  await is(at, "input Search settings");
});
await check("Settings have the shortcuts", async () => {
  if (!(await route()).startsWith("/settings")) {
    await send({ key: ",", code: "Comma", metaKey: true });
    await is(at, "input Search settings");
  }
  await p.keyboard.type("shortcuts");
  await p.waitForTimeout(300);
  await firmly("Enter", route, "/settings/shortcuts");
  await is(() => count("[data-shortcut-row]"), (n) => n > 15);
  await until("Escape", async () => !(await route()).startsWith("/settings"), 4);
  await is(at, "write");
});

// Panels
await check("no panel buttons at the top right of a thread, one in the issues", async () => {
  const buttons = () => count("[data-panel-layout-controls] button");
  await is(buttons, 0);
  await press("Meta+I");
  await is(buttons, 1);
  await press("Escape");
  await is(at, "write");
  await is(buttons, 0);
});
await check("Cmd+Shift+P lists what to open, without letters", async () => {
  await press("Meta+Shift+P");
  await is(at, "surfaces");
  await is(() => count("[data-surface-list] kbd"), 0);
  const now = () => p.locator("[data-surface-option=current]").innerText();
  const first = await now();
  await press("ArrowDown");
  await is(now, (text) => text !== first);
  await is(() => p.locator("[data-surface-list]").innerText(), (text) => /Incognito/i.test(text));
  await press("Meta+Shift+P");
  await is(() => count("[data-surface-list]"), 0);
  await is(at, "write");
});
await check("Cmd+Shift+B shows the instructions of the project", async () => {
  await press("Meta+Shift+B");
  await is(() => p.getByText("Instructions", { exact: true }).count(), (n) => n > 0);
  await press("Escape");
  await is(at, "write");
  await press("Meta+Shift+B").catch(() => {});
  if (await p.getByText("Instructions", { exact: true }).count()) await press("Meta+Shift+B");
  await box$().click();
});
await check("notes of the thread and of the project are kept, each in its place", async () => {
  const notes = p.locator("textarea[data-details-note]");
  const details = async () => {
    await press("Meta+Shift+B");
    await is(() => p.evaluate(() => document.activeElement.textContent.startsWith("Notes")), true);
  };
  const close = async () => {
    await press("Escape");
    await is(() => p.getByText("Notes", { exact: true }).count(), 0);
    await is(at, "write");
  };
  await open("Hilo Uno");
  await details();
  await press("Enter");
  await is(() => p.evaluate(() => document.activeElement.hasAttribute("data-details-note")), true);
  await is(() => notes.first().evaluate((e) => e.readOnly), false);
  await p.keyboard.type("nota del hilo");
  await press("ArrowDown");
  await is(() => notes.nth(1).evaluate((e) => e === document.activeElement), true);
  await p.keyboard.type("nota del proyecto");
  await close();
  const folder = path.join(box, "data/worktrees/.notes");
  const saved = () => ["threads", "projects"].map((kind) => fs.existsSync(path.join(folder, kind)) ? fs.readdirSync(path.join(folder, kind)).map((name) => fs.readFileSync(path.join(folder, kind, name), "utf8")).join() : "").join(" + ");
  await is(saved, "nota del hilo + nota del proyecto");
  // Another thread of the project has its note, not the one of the first thread.
  await open("Hilo Dos");
  await details();
  await is(() => notes.nth(1).inputValue(), "nota del proyecto");
  await is(() => notes.first().inputValue(), "");
  await close();
  await open("Hilo Tres");
  await details();
  await is(() => notes.count(), 0);
  await close();
  // After a reload they come from the disk.
  await p.reload();
  await p.waitForSelector("[data-thread-item]", { timeout: 20000 });
  await open("Hilo Uno");
  await details();
  await is(() => notes.first().inputValue(), "nota del hilo");
  await is(() => notes.nth(1).inputValue(), "nota del proyecto");
  await p.screenshot({ path: box + "/shots/notes.png" });
  await close();
});
await check("Cmd+Shift+. opens and closes the terminal, also as :", async () => {
  await press("Meta+Shift+Period");
  await is(() => count("[data-terminal-owner]"), (n) => n > 0);
  await is(at, "terminal");
  await press("Meta+Shift+Period");
  await is(() => count("[data-terminal-owner]"), 0);
  await is(at, "write");
  await send({ key: ":", code: "Period", metaKey: true, shiftKey: true });
  await is(() => count("[data-terminal-owner]"), (n) => n > 0);
  await is(at, "terminal");
  await send({ key: ":", code: "Period", metaKey: true, shiftKey: true });
  await is(() => count("[data-terminal-owner]"), 0);
});

// Details
await check("the picture keeps one size and leaves the message box alone", async () => {
  await box$().click();
  const picture = () =>
    p.evaluate(() => {
      const a = document.querySelector("img[data-easter-egg]")?.getBoundingClientRect();
      const b = [...document.querySelectorAll("[data-chat-composer-main-surface]")].find((e) => e.checkVisibility()).getBoundingClientRect();
      return a && [Math.round(a.width), Math.round(a.height), a.left >= b.right || a.top >= b.bottom || a.bottom <= b.top].join();
    });
  await send({ key: "ñ", code: "Semicolon", metaKey: true });
  await p.waitForTimeout(600);
  const size = await is(picture, (value) => value?.endsWith("true"));
  await press("Alt+Space");
  await is(route, (at) => at.startsWith("/draft/"));
  await p.waitForTimeout(500);
  await is(picture, size);
  await send({ key: "ñ", code: "Semicolon", metaKey: true });
  await is(() => count("img[data-easter-egg]"), 0);
  await press("Control+Space");
  await is(route, (at) => !at.startsWith("/draft/"));
});
await check("no names appear under the pointer", async () => {
  await p.locator('[data-workspace-area="sidebar"]').locator("xpath=ancestor-or-self::*[@data-slot='sidebar']").first().locator("button:visible").last().hover();
  await p.waitForTimeout(900);
  await is(() => count("[role=tooltip], [data-slot=tooltip-popup]"), 0);
  await p.mouse.move(800, 300);
});
await check("the sidebar offers no update", async () => {
  await is(() => p.locator('[data-slot="sidebar"]').getByRole("button", { name: /update/i }).evaluateAll((all) => all.map((e) => e.getAttribute("aria-label") ?? e.textContent).join(" | ")), "");
});

await check("the conversation never gets a frame around it", async () => {
  const frame = await p.evaluate(() => {
    const area = document.querySelector('[data-workspace-area="conversation"]');
    const before = document.activeElement;
    return [area, area.querySelector(".messages-timeline-scroll")].filter(Boolean).map((e) => {
      e.setAttribute("data-workspace-keyboard-focus", "");
      e.focus();
      const styles = [e, area].map((x) => getComputedStyle(x).outlineStyle).join();
      e.removeAttribute("data-workspace-keyboard-focus");
      before.focus();
      return styles;
    }).join();
  });
  if (/solid/.test(frame)) throw new Error(frame);
});
await check("the conversation does not show under the message box", async () => {
  await open("Hilo Uno");
  const box = await p.evaluate(() => {
    // Painted, so that any of it that shows can be told apart from the page.
    document.querySelector(".messages-timeline-scroll").style.background = "rgb(255, 0, 0)";
    const line = document.querySelector('[data-chat-composer-main-surface="true"]').getBoundingClientRect();
    const end = document.querySelector('[data-chat-composer-overlay="true"]').getBoundingClientRect().bottom;
    return { x: line.x, y: line.y - 40, width: line.width, height: end - line.y + 40 };
  });
  const png = (await p.screenshot({ clip: box })).toString("base64");
  const [above, under] = await p.evaluate(async (png) => {
    document.querySelector(".messages-timeline-scroll").style.background = "";
    const image = new Image();
    image.src = "data:image/png;base64," + png;
    await image.decode();
    const canvas = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height });
    const context = canvas.getContext("2d");
    context.drawImage(image, 0, 0);
    const red = (y, height) => {
      const { data } = context.getImageData(4, y, image.width - 8, height);
      let count = 0;
      for (let i = 0; i < data.length; i += 4) if (data[i] > 200 && data[i + 1] < 60) count++;
      return count;
    };
    return [red(0, 30), red(44, image.height - 44)];
  }, png);
  await is(async () => above > 0, true);
  await is(async () => under, 0);
});
await check("no scroll bars anywhere", async () => {
  await open("Hilo Uno");
  const bars = () =>
    p.evaluate(() =>
      [...document.querySelectorAll("*")]
        .filter((e) => e.tagName !== "IFRAME")
        .filter((e) => getComputedStyle(e).scrollbarWidth !== "none" || (e.dataset.slot === "scroll-area-scrollbar" && e.getClientRects().length > 0))
        .map((e) => e.tagName + "." + e.className)
        .slice(0, 3)
        .join(),
    );
  await is(bars, "");
  await press("Meta+Comma");
  await p.waitForTimeout(500);
  await is(bars, "");
  await press("Escape");
});
await check("the update button waits for this interface", async () => {
  const page = await browser.newPage();
  let published = false;
  let told = false;
  await page.route("https://api.github.com/**", (route) =>
    route.fulfill({ json: { assets: published ? [{ name: "for-t3-code-99.0.0.interface" }] : [] }, headers: { "access-control-allow-origin": "*" } }));
  // Only the part that listens for new versions of T3 Code gets one; the rest goes on as in a browser.
  await page.route(origin + "/assets/*.js", (route) => {
    const name = path.join(web, new URL(route.request().url()).pathname);
    let body = fs.readFileSync(name, "utf8");
    const end = body.indexOf("desktop:update-state");
    const start = body.lastIndexOf("window.desktopBridge}", end);
    if (end > 0 && start > 0) {
      told = true;
      body = body.slice(0, start) + "window.newVersion}" + body.slice(start + "window.desktopBridge}".length);
    }
    return route.fulfill({ body, contentType: TYPES.js });
  });
  await page.addInitScript(() => {
    const state = { enabled: true, status: "available", channel: "latest", currentVersion: "0.1.0", hostArch: "arm64", appArch: "arm64", runningUnderArm64Translation: false, availableVersion: "99.0.0", downloadedVersion: null, releaseNotes: [], omittedReleaseCount: 0, downloadPercent: null, checkedAt: null, message: null, errorContext: null, canRetry: false };
    window.newVersion = { getUpdateState: async () => state, onUpdateState: () => () => {} };
  });
  const button = () => page.locator("[data-sidebar-update]").count();
  try {
    const asked = page.waitForRequest("https://api.github.com/**", { timeout: 20000 });
    asked.catch(() => {});
    await page.goto(origin);
    await page.waitForSelector("[data-thread-item]", { timeout: 20000 });
    if (!told) return console.log("could not try the update button");
    await asked;
    await page.waitForTimeout(500);
    await is(button, 0);
    published = true;
    await page.reload();
    await is(button, 1, 20000);
    await page.screenshot({ path: box + "/shots/update.png" });
  } catch (error) {
    await page.screenshot({ path: box + "/shots/update-failed.png" });
    throw error;
  } finally {
    await page.close();
  }
});

await check("with no threads, Tab opens the hidden sidebar and Tab or Esc closes it", async () => {
  await open("Hilo Uno");
  const all = await threads();
  for (let left = all; left > 0; left--) {
    await p.locator("[data-thread-item] [data-sidebar-row]:visible").first().click();
    await box$().click();
    await press("Control+Space");
    await is(threads, left - 1);
  }
  await press("Meta+Shift+L");
  await is(sidebarOpen, false);
  await box$().click();
  for (const key of ["Tab", "Escape", "Alt+Tab"]) {
    await firmly(key === "Alt+Tab" ? key : "Tab", sidebarOpen, true);
    await p.waitForTimeout(300);
    await firmly(key, sidebarOpen, false);
    await is(at, "write");
  }
  await press("Meta+Shift+L");
  await is(sidebarOpen, true);
  await press("Control+Z", all);
  await is(threads, all);
});

await check("our logo shows while the interface loads", async () => {
  const loading = await browser.newPage();
  // Without its scripts the page stays on that first screen.
  await loading.route("**/*.js", (route) => route.abort());
  await loading.goto(origin, { waitUntil: "domcontentloaded" });
  const logo = await loading.evaluate(() => {
    const e = document.querySelector("#boot-shell-logo");
    return e.tagName + " " + (e.getBoundingClientRect().width > 40);
  });
  await loading.screenshot({ path: box + "/shots/loading.png" });
  await loading.close();
  if (logo !== "svg true") throw new Error(logo);
});

await check("no errors in the page", async () => {
  if (errors.length) throw new Error([...new Set(errors)].join(" | "));
});
console.log(passed + " ok, " + failures.length + " failed");
await browser.close();
process.exit(failures.length ? 1 : 0);
