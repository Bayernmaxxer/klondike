// Öffnet build/web in Chromium und prüft: Spiel startet, keine Fehler, Bild ist nicht leer.
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const ROOT = path.resolve(__dirname, "../build/web");
const SHOT = path.resolve(__dirname, "../build/smoke.png");
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };

// Bewusst ohne besondere Header, genau wie GitHub Pages.
const server = http.createServer((req, res) => {
  const name = decodeURIComponent(new URL(req.url, "http://x").pathname);
  if (name === "/version.json") {
    // Tut so, als wäre schon die nächste Version online.
    res.writeHead(200, { "Content-Type": "application/json" }).end('{"version": "99.0.0", "text": "Test"}');
    return;
  }
  const file = path.join(ROOT, name === "/" ? "index.html" : name);
  if (!file.startsWith(ROOT + path.sep) || !fs.existsSync(file)) {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, { "Content-Type": TYPES[path.extname(file)] || "application/octet-stream" });
  fs.createReadStream(file).pipe(res);
});

async function main() {
  await new Promise((done) => server.listen(0, "127.0.0.1", done));
  const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
  try {
    const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
    const problems = [];
    const seen = [];
    const until = async (word, seconds, times = 1) => {
      for (let i = 0; i < seconds * 5; i++) {
        if (seen.filter((t) => t.includes(word)).length >= times) return;
        await page.waitForTimeout(200);
      }
      problems.push(`${word} kam nicht innerhalb von ${seconds} s`);
    };
    page.on("pageerror", (e) => problems.push(String(e)));
    page.on("console", (m) => {
      seen.push(m.text());
      if (m.type() === "error") problems.push(m.text());
    });
    await page.goto(`http://127.0.0.1:${server.address().port}/`);
    await until("KLONDIKE_READY", 60);
    await page.waitForTimeout(1000);
    // „Neues Spiel“ hat den Fokus.
    await page.keyboard.press("Enter");
    // Figur gestalten: „Aufbrechen“ hat den Fokus.
    await page.waitForTimeout(3000);
    await page.keyboard.press("Enter");
    await until("KLONDIKE_WORLD_READY", 90);
    await page.keyboard.down("w");
    await page.waitForTimeout(4000);
    await page.keyboard.up("w");
    const png = await page.screenshot({ path: SHOT });
    const colors = await page.evaluate(async (b64) => {
      const img = new Image();
      img.src = "data:image/png;base64," + b64;
      await img.decode();
      const c = document.createElement("canvas");
      c.width = img.width;
      c.height = img.height;
      const g = c.getContext("2d");
      g.drawImage(img, 0, 0);
      const d = g.getImageData(0, 0, c.width, c.height).data;
      const seen = new Set();
      for (let i = 0; i < d.length; i += 4) seen.add((d[i] << 16) | (d[i + 1] << 8) | d[i + 2]);
      return seen.size;
    }, png.toString("base64"));
    if (colors < 1000) problems.push(`Bild wirkt leer (${colors} Farben)`);
    // Reise an den Chilkoot-Pass: lädt die Landschaft nach.
    const fetched = [];
    page.on("request", (r) => r.url().includes("/regions/") && fetched.push(r.url()));
    await page.evaluate(() => window.klondikeJourney("chilkoot"));
    await until("KLONDIKE_WORLD_READY", 90, 2);
    await page.waitForTimeout(2000);
    await page.screenshot({ path: SHOT.replace(".png", "_pass.png") });
    if (fetched.length !== 7) problems.push(`${fetched.length} statt 7 Landschaftsdateien geladen`);
    // Und weiter in den hohen Norden.
    await page.evaluate(() => window.klondikeJourney("north"));
    await until("KLONDIKE_WORLD_READY", 90, 3);
    await page.waitForTimeout(2000);
    await page.screenshot({ path: SHOT.replace(".png", "_north.png") });
    if (fetched.length !== 14) problems.push(`${fetched.length} statt 14 Landschaftsdateien geladen`);
    // Neue Version: U speichert und lädt die Seite neu.
    await page.keyboard.press("u");
    await until("KLONDIKE_READY", 60, 2);
    if (problems.length) throw new Error(problems.join("\n"));
    console.log(`Browser-Start in Ordnung (${colors} Farben, Bild: ${SHOT})`);
  } finally {
    await browser.close();
    server.close();
  }
}

main().catch((e) => {
  console.error("FEHLER:", e.message);
  process.exit(1);
});
