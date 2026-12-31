// The web page's behaviour. It runs in the visitor's browser, not on the server, and it talks
// to the app through the same addresses that anyone could call (see app/main.py).
//
// The page works the same from the server (labs 1 to 3) and from S3 (labs 4 and 5).
// Only config.json changes: "auth" is "key" or "cognito".
const $ = (id) => document.getElementById(id);
const pageUrl = location.origin + location.pathname;
let config, code;

// The sign-in token is kept only in this browser tab, and is gone when the tab closes.
const token = () => sessionStorage.getItem("token");
const say = (text = "") => { $("message").textContent = text; };

// Call an /api/ address. Adds the class key or sign-in token, and turns errors into plain words.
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
    // The load balancer refuses a bad token itself, and does not explain why. So we do.
    if (reply.status === 401 && config.auth === "cognito") {
      throw new Error("Your sign-in has expired. Please sign in again.");
    }
    throw new Error(typeof body.detail === "string" ? body.detail
      : reply.status === 422 ? "Enter a full address that starts with http:// or https://"
      : `The server replied with an error (${reply.status})`);
  }
  return body;
}

// Run something when a button is clicked. The button is off meanwhile, so nobody clicks twice.
async function run(button, task) {
  say();
  button.disabled = true;
  try { await task(); } catch (error) { say(error.message); }
  button.disabled = false;
}

// ---- Cognito sign-in (authorization code flow with PKCE) ----
// The password is typed on Cognito's page and never reaches this one. In short:
//   1. signIn        make a secret (the "verifier"), then go to Cognito with a scrambled copy
//   2. Cognito       checks the password and sends the visitor back with a one-time code
//   3. finishSignIn  trade the code AND the original secret for a token
// A stolen code is useless without the secret. That is what PKCE adds.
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
  // Only do something if Cognito has just sent us back here.
  const query = new URLSearchParams(location.search);
  if (!query.has("code") && !query.has("error")) return;
  history.replaceState(null, "", location.pathname);
  // "state" proves that this reply belongs to a sign-in that this tab started.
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

// Show the class key box, the sign-in button or the sign-out button, whichever fits.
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

// Ask how a link is served (the "+" address), time it, and add a row to the table.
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

// Connect the buttons to the functions above.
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

// Start here when the page loads: read the settings, finish any sign-in, show the right form.
(async () => {
  try {
    config = await (await fetch("config.json", { cache: "no-store" })).json();
    if (config.auth === "cognito") await finishSignIn();
  } catch (error) { say(error.message); }
  if (config) showSignIn();
})();
