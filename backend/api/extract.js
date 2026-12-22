/**
 * Vercel Serverless Function: POST /api/extract
 *
 * Receives { text, language } from the VoiceRescue Flutter app,
 * calls the Gemini API with a strict JSON schema, and returns a
 * structured rescue card. If anything is missing, Gemini MUST write "unknown".
 *
 * Environment variables (set in Vercel dashboard or backend/.env):
 *   GEMINI_API_KEY  (required)
 *   GEMINI_MODEL    (optional, defaults to "gemini-2.5-flash")
 *
 * Note: Triage COLOURS (green/orange/red/grey) are NEVER decided here.
 * They are computed deterministically inside the Flutter app's triage_rules.dart.
 */

const SYSTEM_PROMPT = `You extract structured emergency rescue facts from a survivor's short message (English, Hindi, or Hinglish).

STRICT RULES:
1. NEVER guess, invent, or assume facts.
2. If a field is not clearly stated, write "unknown" (or empty array [] for lists, or null for unknown numbers).
3. For each person mentioned, copy their condition description and choose reported_status strictly from:
   - "unconscious" ONLY if the message explicitly says unconscious / unresponsive / not waking / passed out / बेहोश.
   - "conscious_needs_help" ONLY if the message explicitly says injured, bleeding, trapped, fracture, pain, needs help, घायल, फंसा, मदद.
   - "stable" ONLY if the message explicitly says stable, fine, okay, unhurt, safe, ठीक, सुरक्षित.
   - "unknown" in ALL other cases (do NOT guess!).
4. Suggest an urgency_score from 1 (low) to 5 (critical) with short factual urgency_reasons grounded ONLY in the message.
5. List key missing_info rescuers still need to ask about (e.g., exact address, injuries, condition of a person, floor number).
6. Return valid JSON matching the requested schema.`;

const RESPONSE_SCHEMA = {
  type: "OBJECT",
  properties: {
    number_of_people: { type: "STRING", description: 'Exact count as string, e.g. "3", or "unknown".' },
    location_text: { type: "STRING", description: 'Place/landmark named in the message, or "unknown".' },
    people: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          label: { type: "STRING", description: 'Short label like "Person 1" or "Elderly woman".' },
          reported_status: {
            type: "STRING",
            enum: ["stable", "conscious_needs_help", "unconscious", "unknown"],
          },
          condition_note: { type: "STRING", description: 'Quoted/short fact from message, or "unknown".' },
        },
        required: ["label", "reported_status", "condition_note"],
      },
    },
    injuries: { type: "STRING", description: 'Injuries reported, or "unknown".' },
    vulnerable_people: { type: "STRING", description: 'Children, elderly, pregnant, disabled, or "unknown".' },
    hazards: { type: "STRING", description: 'Fire, flood, gas leak, collapse, fallen wire, or "unknown".' },
    missing_info: {
      type: "ARRAY",
      items: { type: "STRING" },
    },
    ai_suggested_urgency: { type: "INTEGER", description: "1 to 5 urgency suggestion." },
    ai_urgency_reasons: {
      type: "ARRAY",
      items: { type: "STRING" },
    },
  },
  required: [
    "number_of_people",
    "location_text",
    "people",
    "injuries",
    "vulnerable_people",
    "hazards",
    "missing_info",
    "ai_suggested_urgency",
    "ai_urgency_reasons",
  ],
};

function safeString(value) {
  if (typeof value !== "string") return "unknown";
  const trimmed = value.trim();
  return trimmed.length === 0 ? "unknown" : trimmed;
}

function safeList(value) {
  if (!Array.isArray(value)) return [];
  return value.map((item) => String(item).trim()).filter(Boolean);
}

function normalizeCard(raw) {
  const obj = raw && typeof raw === "object" ? raw : {};
  const allowedStatus = new Set(["stable", "conscious_needs_help", "unconscious", "unknown"]);
  const people = Array.isArray(obj.people)
    ? obj.people.map((p, idx) => ({
        label: safeString(p && p.label) === "unknown" ? `Person ${idx + 1}` : safeString(p.label),
        reported_status:
          p && allowedStatus.has(p.reported_status) ? p.reported_status : "unknown",
        condition_note: safeString(p && p.condition_note),
      }))
    : [];

  const urgencyNum = Number(obj.ai_suggested_urgency);
  const clampedUrgency = Number.isFinite(urgencyNum)
    ? Math.max(1, Math.min(5, Math.round(urgencyNum)))
    : null;

  return {
    number_of_people: safeString(obj.number_of_people),
    location_text: safeString(obj.location_text),
    people,
    injuries: safeString(obj.injuries),
    vulnerable_people: safeString(obj.vulnerable_people),
    hazards: safeString(obj.hazards),
    missing_info: safeList(obj.missing_info),
    ai_suggested_urgency: clampedUrgency,
    ai_urgency_reasons: safeList(obj.ai_urgency_reasons),
  };
}

async function extractWithGemini(text, language) {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey || apiKey === "your_gemini_api_key_here") {
    const err = new Error("GEMINI_API_KEY is not configured on the backend.");
    err.statusCode = 503;
    throw err;
  }

  const model = process.env.GEMINI_MODEL || "gemini-2.5-flash";
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model
  )}:generateContent?key=${encodeURIComponent(apiKey)}`;

  const payload = {
    system_instruction: { parts: [{ text: SYSTEM_PROMPT }] },
    contents: [
      {
        role: "user",
        parts: [
          {
            text: `Language hint: ${language || "unknown"}\nSurvivor message:\n"""${text}"""`,
          },
        ],
      },
    ],
    generationConfig: {
      temperature: 0.1,
      responseMimeType: "application/json",
      responseSchema: RESPONSE_SCHEMA,
    },
  };

  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });

  if (!response.ok) {
    const details = await response.text();
    const err = new Error(`Gemini API error (${response.status}): ${details.slice(0, 300)}`);
    err.statusCode = 502;
    throw err;
  }

  const data = await response.json();
  const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text || "{}";

  let parsed = {};
  try {
    parsed = JSON.parse(rawText);
  } catch {
    parsed = {};
  }

  return {
    source: "gemini",
    model,
    card: normalizeCard(parsed),
  };
}

function setCors(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type");
}

async function handler(req, res) {
  setCors(res);

  if (req.method === "OPTIONS") {
    res.statusCode = 204;
    res.end();
    return;
  }

  if (req.method !== "POST") {
    res.statusCode = 405;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: "Use POST /api/extract" }));
    return;
  }

  const body = req.body && typeof req.body === "object" ? req.body : {};
  const text = typeof body.text === "string" ? body.text.trim() : "";
  const language = typeof body.language === "string" ? body.language.trim() : "en-IN";

  if (!text) {
    res.statusCode = 400;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: "Missing required field: text" }));
    return;
  }

  if (text.length > 4000) {
    res.statusCode = 400;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: "Message is too long (max 4000 characters)." }));
    return;
  }

  try {
    const result = await extractWithGemini(text, language);
    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify(result));
  } catch (err) {
    res.statusCode = err.statusCode || 500;
    res.setHeader("Content-Type", "application/json");
    res.end(
      JSON.stringify({
        error: err.message || "Extraction failed",
      })
    );
  }
}

module.exports = handler;
module.exports.extractWithGemini = extractWithGemini;
module.exports.normalizeCard = normalizeCard;
