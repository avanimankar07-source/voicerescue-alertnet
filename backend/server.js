/**
 * Zero-dependency local proxy server for VoiceRescue.
 * Run:
 *   cp backend/.env.example backend/.env
 *   # add GEMINI_API_KEY in backend/.env
 *   node backend/server.js
 */

const fs = require("fs");
const http = require("http");
const path = require("path");
const extractHandler = require("./api/extract");

// Minimal .env loader (avoids needing the dotenv package).
function loadEnvFile() {
  const envPath = path.join(__dirname, ".env");
  if (!fs.existsSync(envPath)) return;
  const lines = fs.readFileSync(envPath, "utf8").split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const eqIndex = trimmed.indexOf("=");
    if (eqIndex <= 0) continue;
    const key = trimmed.slice(0, eqIndex).trim();
    const val = trimmed.slice(eqIndex + 1).trim();
    if (!(key in process.env)) {
      process.env[key] = val;
    }
  }
}

loadEnvFile();

const PORT = Number(process.env.PORT || 3000);

const server = http.createServer((req, res) => {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type");

  if (req.method === "OPTIONS") {
    res.statusCode = 204;
    res.end();
    return;
  }

  if (req.url === "/health" && req.method === "GET") {
    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(
      JSON.stringify({
        ok: true,
        geminiConfigured:
          Boolean(process.env.GEMINI_API_KEY) &&
          process.env.GEMINI_API_KEY !== "your_gemini_api_key_here",
        model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
      })
    );
    return;
  }

  if (req.url === "/api/extract") {
    let raw = "";
    req.on("data", (chunk) => {
      raw += chunk;
      if (raw.length > 32000) {
        req.destroy();
      }
    });
    req.on("end", () => {
      try {
        req.body = raw ? JSON.parse(raw) : {};
      } catch {
        res.statusCode = 400;
        res.setHeader("Content-Type", "application/json");
        res.end(JSON.stringify({ error: "Invalid JSON body" }));
        return;
      }
      extractHandler(req, res);
    });
    return;
  }

  res.statusCode = 404;
  res.setHeader("Content-Type", "application/json");
  res.end(JSON.stringify({ error: "Not found. Try GET /health or POST /api/extract" }));
});

server.listen(PORT, () => {
  console.log(`VoiceRescue proxy running at http://localhost:${PORT}`);
  console.log(
    `Gemini key configured: ${
      Boolean(process.env.GEMINI_API_KEY) &&
      process.env.GEMINI_API_KEY !== "your_gemini_api_key_here"
    }`
  );
});
