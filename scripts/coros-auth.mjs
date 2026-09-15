// Login y cache de token para la API no oficial de COROS.
// Uso:
//   node scripts/coros-auth.mjs            -> imprime el estado del token
//   node scripts/coros-auth.mjs --login    -> fuerza un login nuevo
//
// Requiere en el entorno (o en un .env cargado por quien lo invoque):
//   COROS_EMAIL, COROS_PASSWORD, COROS_REGION (eu|us, default eu)

import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { resolve } from "node:path";

const REGION_URLS = {
  us: "https://teamapi.coros.com",
  eu: "https://teameuapi.coros.com",
};

const CONFIG_DIR = resolve(homedir(), ".config", "fitness-coach");
const AUTH_FILE = resolve(CONFIG_DIR, "coros-auth.json");

const md5 = (s) => createHash("md5").update(s).digest("hex");

function loadAuth() {
  try {
    return JSON.parse(readFileSync(AUTH_FILE, "utf-8"));
  } catch {
    return null;
  }
}

function storeAuth(auth) {
  mkdirSync(CONFIG_DIR, { recursive: true, mode: 0o700 });
  writeFileSync(AUTH_FILE, JSON.stringify(auth, null, 2), { mode: 0o600 });
}

export async function login() {
  const email = process.env.COROS_EMAIL;
  const password = process.env.COROS_PASSWORD;
  const region = process.env.COROS_REGION || "eu";
  if (!email || !password) {
    throw new Error("Faltan COROS_EMAIL y COROS_PASSWORD en el entorno");
  }
  if (!REGION_URLS[region]) {
    throw new Error(`COROS_REGION invalida: ${region} (usa eu o us)`);
  }

  // La API espera la contrasena en md5, no en claro.
  const res = await fetch(`${REGION_URLS[region]}/account/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ account: email, accountType: 2, pwd: md5(password) }),
  });
  const data = await res.json();
  if (data.result !== "0000") {
    throw new Error(`Login COROS fallo: ${data.message || data.result}`);
  }

  const auth = {
    accessToken: data.data.accessToken,
    userId: data.data.userId,
    region,
    obtainedAt: new Date().toISOString(),
  };
  storeAuth(auth);
  return auth;
}

function headers(auth) {
  return {
    "Content-Type": "application/json",
    accesstoken: auth.accessToken,
    yfheader: JSON.stringify({ userId: auth.userId }),
  };
}

/**
 * Llama a la API con el token cacheado. Si COROS lo rechaza, hace login
 * una sola vez y reintenta. Ese reintento es el unico momento en que
 * corremos un login, porque cada login invalida las demas sesiones.
 */
export async function corosFetch(path, { method = "POST", body } = {}) {
  let auth = loadAuth();
  if (!auth) auth = await login();

  const call = async (a) => {
    const res = await fetch(`${REGION_URLS[a.region]}${path}`, {
      method,
      headers: headers(a),
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    return { status: res.status, data: await res.json() };
  };

  let { status, data } = await call(auth);
  if (status === 401 || (data && data.result === "1001")) {
    auth = await login();
    ({ status, data } = await call(auth));
  }
  if (data.result !== "0000") {
    throw new Error(`COROS API error (${path}): ${data.message || data.result}`);
  }
  return data;
}

// --- CLI ---
if (import.meta.url === `file://${process.argv[1]}`) {
  const force = process.argv.includes("--login");
  try {
    if (force) {
      const auth = await login();
      console.log(`Login OK. userId=${auth.userId} region=${auth.region}`);
      console.log(`Token guardado en ${AUTH_FILE}`);
    } else {
      const auth = loadAuth();
      if (!auth) {
        console.log("Sin token cacheado. Corre: node scripts/coros-auth.mjs --login");
      } else {
        console.log(`Token cacheado en ${AUTH_FILE}`);
        console.log(`userId=${auth.userId} region=${auth.region} obtenido=${auth.obtainedAt}`);
      }
    }
  } catch (err) {
    console.error(err.message);
    process.exit(1);
  }
}
