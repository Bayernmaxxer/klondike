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
    let ready;
    const started = new Promise((done) => (ready = done));
    page.on("pageerror", (e) => problems.push(String(e)));
    page.on("console", (m) => {
      if (m.text().includes("KLONDIKE_READY")) ready(true);
      if (m.type() === "error") problems.push(m.text());
    });
    await page.goto(`http://127.0.0.1:${server.address().port}/`);
    const ok = await Promise.race([started, new Promise((r) => setTimeout(() => r(false), 60000))]);
    await page.waitForTimeout(1500);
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
    if (!ok) problems.push("Spiel hat sich nicht innerhalb von 60 s gemeldet");
    if (colors < 10) problems.push(`Bild wirkt leer (${colors} Farben)`);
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
