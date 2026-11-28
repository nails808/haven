/**
 * Haven Key Bridge — Cloudflare Worker
 * Sessions live in KV under key `sess:<id>` for 15 minutes.
 */

const SESSION_TTL_SECONDS = 15 * 60;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...CORS },
  });
}

function html(body) {
  return new Response(body, {
    headers: { "Content-Type": "text/html; charset=utf-8", ...CORS },
  });
}

function randomId() {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  return [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function formPage(sessionId, notice) {
  const noticeBlock = notice
    ? `<div class="notice">${notice}</div>`
    : "";
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Haven — enter API key</title>
  <style>
    :root { color-scheme: dark; --bg:#0f1115; --card:#1a1d24; --accent:#7c5cff; --text:#e8e8ed; --muted:#9aa0b0; --ok:#3ecf8e; --err:#ff6b6b; }
    * { box-sizing: border-box; }
    body { margin:0; font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif; background:var(--bg); color:var(--text); min-height:100vh; display:flex; justify-content:center; padding:24px 16px; }
    .wrap { width:100%; max-width:480px; }
    h1 { font-size:1.4rem; margin:0 0 4px; }
    p.sub { color:var(--muted); margin:0 0 20px; font-size:0.95rem; }
    .card { background:var(--card); border-radius:16px; padding:20px; margin-bottom:16px; border:1px solid #2a2f3a; }
    label { display:block; font-size:0.85rem; color:var(--muted); margin-bottom:6px; }
    input, select { width:100%; padding:12px 14px; border-radius:10px; border:1px solid #343a46; background:#12151b; color:var(--text); font-size:1rem; margin-bottom:14px; }
    input:focus, select:focus { outline:2px solid var(--accent); border-color:transparent; }
    button { width:100%; padding:14px; border:0; border-radius:12px; background:var(--accent); color:#fff; font-weight:600; font-size:1rem; cursor:pointer; }
    button:disabled { opacity:0.5; cursor:not-allowed; }
    details { margin-top:8px; }
    summary { cursor:pointer; color:var(--accent); font-size:0.95rem; }
    .guide { font-size:0.9rem; color:var(--muted); line-height:1.5; margin-top:10px; }
    .guide ol { padding-left:1.2rem; }
    .guide a { color:#9db7ff; }
    .notice { background:#1e2a1e; border:1px solid var(--ok); color:var(--ok); padding:12px 14px; border-radius:12px; margin-bottom:16px; }
    .err { background:#2a1a1a; border:1px solid var(--err); color:var(--err); }
    footer { text-align:center; color:var(--muted); font-size:0.8rem; margin-top:12px; }
  </style>
</head>
<body>
  <div class="wrap">
    <h1>Haven key entry</h1>
    <p class="sub">Keys stay on this device session only and are pulled once by the app, then deleted.</p>
    ${noticeBlock}
    <form class="card" method="POST" action="/k/${sessionId}">
      <label for="provider">Provider</label>
      <select id="provider" name="provider" required>
        <option value="wallhaven">Wallhaven</option>
        <option value="unsplash">Unsplash</option>
      </select>
      <label for="key">API / Access key</label>
      <input id="key" name="key" type="text" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="Paste key here" required />
      <button type="submit">Send to app</button>
    </form>
    <div class="card">
      <details open>
        <summary>How to get a Wallhaven API key</summary>
        <div class="guide">
          <ol>
            <li>Open <a href="https://wallhaven.cc/register" target="_blank" rel="noopener">wallhaven.cc</a> and create an account (or log in).</li>
            <li>Go to <a href="https://wallhaven.cc/settings/account" target="_blank" rel="noopener">Settings → Account</a>.</li>
            <li>Find <strong>API Key</strong> and click generate if empty.</li>
            <li>Copy the key and paste it above. Choose provider <em>Wallhaven</em>.</li>
          </ol>
          <p>Required for Sketchy and NSFW results. SFW works without a key.</p>
        </div>
      </details>
      <details style="margin-top:12px">
        <summary>How to get an Unsplash Access Key</summary>
        <div class="guide">
          <ol>
            <li>Open <a href="https://unsplash.com/oauth/applications" target="_blank" rel="noopener">unsplash.com/oauth/applications</a> and sign in.</li>
            <li>Click <strong>New Application</strong>, accept the API terms.</li>
            <li>Name it e.g. “Haven”, create it.</li>
            <li>Copy the <strong>Access Key</strong> (not the Secret). Paste above and choose provider <em>Unsplash</em>.</li>
          </ol>
        </div>
      </details>
    </div>
    <footer>Session ${sessionId.slice(0, 8)}… · expires in 15 minutes</footer>
  </div>
</body>
</html>`;
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    // Create session
    if (path === "/session" && request.method === "POST") {
      const sessionId = randomId();
      const record = {
        status: "pending",
        provider: null,
        key: null,
        createdAt: Date.now(),
      };
      await env.SESSIONS.put(`sess:${sessionId}`, JSON.stringify(record), {
        expirationTtl: SESSION_TTL_SECONDS,
      });
      const formUrl = `${url.origin}/k/${sessionId}`;
      return json({
        sessionId,
        url: formUrl,
        expiresAt: Date.now() + SESSION_TTL_SECONDS * 1000,
      });
    }

    // Form page
    const formMatch = path.match(/^\/k\/([a-f0-9]{32})$/);
    if (formMatch && request.method === "GET") {
      const sessionId = formMatch[1];
      const raw = await env.SESSIONS.get(`sess:${sessionId}`);
      if (!raw) {
        return html(formPage(sessionId, '<div class="notice err">Session expired or unknown. Generate a new QR in the app.</div>').replace(
          /<form[\s\S]*<\/form>/,
          ""
        ));
      }
      return html(formPage(sessionId, null));
    }

    // Form submit
    if (formMatch && request.method === "POST") {
      const sessionId = formMatch[1];
      const raw = await env.SESSIONS.get(`sess:${sessionId}`);
      if (!raw) {
        return html(formPage(sessionId, '<div class="notice err">Session expired. Close this page and scan a new QR.</div>').replace(
          /<form[\s\S]*<\/form>/,
          ""
        ));
      }
      let provider = "wallhaven";
      let key = "";
      const ct = request.headers.get("content-type") || "";
      if (ct.includes("application/json")) {
        const body = await request.json();
        provider = (body.provider || "wallhaven").toString();
        key = (body.key || "").toString().trim();
      } else {
        const form = await request.formData();
        provider = (form.get("provider") || "wallhaven").toString();
        key = (form.get("key") || "").toString().trim();
      }
      if (!key || key.length < 8) {
        return html(formPage(sessionId, '<div class="notice err">Key looks too short. Paste the full API / Access key.</div>'));
      }
      if (provider !== "wallhaven" && provider !== "unsplash") {
        provider = "wallhaven";
      }
      const record = {
        status: "ready",
        provider,
        key,
        createdAt: Date.now(),
      };
      await env.SESSIONS.put(`sess:${sessionId}`, JSON.stringify(record), {
        expirationTtl: SESSION_TTL_SECONDS,
      });
      return html(formPage(sessionId, '<div class="notice">Key sent. Return to the Haven app — it will pick this up automatically. You can close this tab.</div>').replace(
        /<form[\s\S]*<\/form>/,
        ""
      ));
    }

    // Poll API
    const apiMatch = path.match(/^\/api\/session\/([a-f0-9]{32})$/);
    if (apiMatch && request.method === "GET") {
      const sessionId = apiMatch[1];
      const raw = await env.SESSIONS.get(`sess:${sessionId}`);
      if (!raw) {
        return json({ status: "expired" }, 404);
      }
      const record = JSON.parse(raw);
      if (record.status !== "ready") {
        return json({ status: "pending" });
      }
      // Single-read: delete after successful delivery
      await env.SESSIONS.delete(`sess:${sessionId}`);
      return json({
        status: "ready",
        provider: record.provider,
        key: record.key,
      });
    }

    if (path === "/" || path === "/health") {
      return json({ ok: true, service: "haven-key-bridge" });
    }

    return json({ error: "not found" }, 404);
  },
};
