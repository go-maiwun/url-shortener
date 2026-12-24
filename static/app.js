// The page works the same from the server (labs 1 to 3) and from S3 (labs 4 and 5).
// Only config.json changes: "auth" is "key" or "cognito".
const $ = (id) => document.getElementById(id);
const pageUrl = location.origin + location.pathname;
let config, code;

const token = () => sessionStorage.getItem("token");
const say = (text = "") => { $("message").textContent = text; };

async function api(path, options = {}) {
  const headers = { "Content-Type": "application/json" };
  if (config.auth === "key") headers["X-Class-Key"] = $("key").value;
  else headers.Authorization = `Bearer ${token()}`;
  const reply = await fetch(path, { ...options, headers });
  const body = await reply.json().catch(() => ({}));
  if (reply.status === 401 && config.auth === "cognito") {
    sessionStorage.removeItem("token");
    showSignIn();
  }
  if (!reply.ok) {
    throw new Error(typeof body.detail === "string" ? body.detail
      : reply.status === 422 ? "Enter a full address that starts with http:// or https://"
      : `The server replied with an error (${reply.status})`);
  }
  return body;
}

async function run(button, task) {
  say();
  button.disabled = true;
  try { await task(); } catch (error) { say(error.message); }
  button.disabled = false;
}

// ---- Cognito sign-in (authorization code flow with PKCE) ----
const base64url = (bytes) => btoa(String.fromCharCode(...new Uint8Array(bytes)))
  .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

async function signIn() {
  const verifier = base64url(crypto.getRandomValues(new Uint8Array(32)));
  const state = base64url(crypto.getRandomValues(new Uint8Array(16)));
  sessionStorage.setItem("verifier", verifier);
  sessionStorage.setItem("state", state);
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier));
  location.assign(`${config.cognitoDomain}/oauth2/authorize?` + new URLSearchParams({
    response_type: "code", client_id: config.clientId, redirect_uri: pageUrl,
    scope: "openid", state, code_challenge: base64url(hash), code_challenge_method: "S256",
  }));
}

async function finishSignIn() {
  const query = new URLSearchParams(location.search);
  if (!query.has("code") && !query.has("error")) return;
  history.replaceState(null, "", location.pathname);
  const state = sessionStorage.getItem("state"), verifier = sessionStorage.getItem("verifier");
  sessionStorage.removeItem("state");
  sessionStorage.removeItem("verifier");
  if (query.has("error") || !state || query.get("state") !== state) {
    throw new Error("Sign-in did not finish. Please try again.");
  }
  const reply = await fetch(`${config.cognitoDomain}/oauth2/token`, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "authorization_code", client_id: config.clientId,
      code: query.get("code"), redirect_uri: pageUrl, code_verifier: verifier,
    }),
  });
  if (!reply.ok) throw new Error("Sign-in did not finish. Please try again.");
  sessionStorage.setItem("token", (await reply.json()).access_token);
}

function signOut() {
  sessionStorage.removeItem("token");
  location.assign(`${config.cognitoDomain}/logout?` + new URLSearchParams({
    client_id: config.clientId, logout_uri: pageUrl,
  }));
}

function showSignIn() {
  const cognito = config.auth === "cognito", signedIn = Boolean(token());
  $("key-row").hidden = cognito;
  $("key").required = !cognito;
  $("submit").hidden = cognito && !signedIn;
  $("sign-in").hidden = !cognito || signedIn;
  $("sign-out").hidden = !cognito || !signedIn;
}

// ---- Links ----
async function refreshClicks() {
  $("clicks").textContent = (await api(`/api/links/${code}/stats`)).clicks;
}

async function lookUp() {
  const started = performance.now();
  const reply = await fetch(`/${code}+`);
  const ms = Math.round(performance.now() - started);
  if (!reply.ok) throw new Error(`Look-up failed (${reply.status})`);
  const info = await reply.json();
  const row = document.createElement("tr");
  for (const text of [info.instance, info.zone, info.cache, info.storage, `${ms} ms`]) {
    row.insertCell().textContent = text;
  }
  $("rows").prepend(row);
  while ($("rows").rows.length > 8) $("rows").lastChild.remove();
}

$("create").addEventListener("submit", (event) => {
  event.preventDefault();
  run($("submit"), async () => {
    const link = await api("/api/links", {
      method: "POST", body: JSON.stringify({ url: $("url").value }),
    });
    code = link.code;
    $("short").href = $("short").textContent = link.short_url;
    $("clicks").textContent = "0";
    $("rows").replaceChildren();
    $("result").hidden = false;
  });
});
$("refresh").addEventListener("click", () => run($("refresh"), refreshClicks));
$("lookup").addEventListener("click", () => run($("lookup"), lookUp));
$("sign-in").addEventListener("click", () => run($("sign-in"), signIn));
$("sign-out").addEventListener("click", signOut);

(async () => {
  try {
    config = await (await fetch("config.json", { cache: "no-store" })).json();
    if (config.auth === "cognito") await finishSignIn();
  } catch (error) { say(error.message); }
  if (config) showSignIn();
})();
