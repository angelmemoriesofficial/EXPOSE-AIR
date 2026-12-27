import { createRemoteJWKSet, jwtVerify } from "npm:jose@5.9.6";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function pemToBytes(pem: string): Uint8Array {
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const raw = atob(body);
  return Uint8Array.from(raw, (c) => c.charCodeAt(0));
}

async function googleAccessToken(serviceAccount: {
  client_email: string;
  private_key: string;
  token_uri?: string;
}) {
  const now = Math.floor(Date.now() / 1000);
  const header = btoa(JSON.stringify({ alg: "RS256", typ: "JWT" }))
    .replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
  const claims = btoa(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore",
    aud: serviceAccount.token_uri || "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
  const unsigned = header + "." + claims;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  ));
  const sig = btoa(String.fromCharCode(...signature))
    .replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
  const assertion = unsigned + "." + sig;
  const tokenResponse = await fetch(serviceAccount.token_uri || "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const tokenData = await tokenResponse.json();
  if (!tokenResponse.ok) throw new Error("Google OAuth failed: " + JSON.stringify(tokenData));
  return tokenData.access_token as string;
}

const firebaseKeys = createRemoteJWKSet(
  new URL("https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"),
);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);

  try {
    const projectId = Deno.env.get("FIREBASE_PROJECT_ID") || "expose-air";
    const authHeader = req.headers.get("Authorization") || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return json({ error: "Firebase ID token required" }, 401);

    const verified = await jwtVerify(idToken, firebaseKeys, {
      issuer: `https://securetoken.google.com/${projectId}`,
      audience: projectId,
    });
    const senderUid = String(verified.payload.sub || "");
    if (!senderUid) return json({ error: "Invalid Firebase user" }, 401);

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const serviceAccountRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!supabaseUrl || !serviceRoleKey || !serviceAccountRaw) {
      return json({ error: "Server secrets are not configured" }, 503);
    }

    const input = await req.json();
    const conversationId = String(input.conversationId || "");
    const recipientUid = String(input.recipientUid || "");
    const body = String(input.body || "").trim().slice(0, 2000);
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(conversationId) ||
        !recipientUid || recipientUid.length > 128 || !body) {
      return json({ error: "conversationId, recipientUid and body are required" }, 400);
    }

    const membershipUrl = new URL("/rest/v1/air_conversation_members", supabaseUrl);
    membershipUrl.searchParams.set("select", "user_id");
    membershipUrl.searchParams.set("conversation_id", `eq.${conversationId}`);
    membershipUrl.searchParams.set("user_id", `in.(${senderUid},${recipientUid})`);
    const membershipResponse = await fetch(membershipUrl, {
      headers: { apikey: serviceRoleKey, Authorization: `Bearer ${serviceRoleKey}` },
    });
    if (!membershipResponse.ok) throw new Error("Could not verify conversation membership");
    const members = await membershipResponse.json();
    const memberIds = new Set(members.map((m: { user_id: string }) => m.user_id));
    if (!memberIds.has(senderUid) || !memberIds.has(recipientUid)) {
      return json({ error: "Both users must belong to this conversation" }, 403);
    }

    const serviceAccount = JSON.parse(serviceAccountRaw);
    if (serviceAccount.project_id !== projectId) throw new Error("Firebase service account project_id mismatch");
    const accessToken = await googleAccessToken(serviceAccount);
    const tokenUrl = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/users/${encodeURIComponent(recipientUid)}/deviceTokens`;
    const tokenResponse = await fetch(tokenUrl, { headers: { Authorization: `Bearer ${accessToken}` } });
    if (!tokenResponse.ok) throw new Error("Could not read recipient device tokens");
    const tokenData = await tokenResponse.json();
    const tokens = (tokenData.documents || [])
      .map((doc: { fields?: { token?: { stringValue?: string } } }) => doc.fields?.token?.stringValue)
      .filter((token: unknown): token is string => typeof token === "string" && token.length > 20);
    if (tokens.length === 0) return json({ sent: 0, message: "Recipient has no registered device token" });

    const results = await Promise.all(tokens.map(async (token: string) => {
      const response = await fetch(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token,
            data: {
              title: String(input.title || "EXPOSE AIR").slice(0, 80),
              body,
              conversationId,
              senderUid,
            },
            android: { priority: "HIGH" },
          },
        }),
      });
      return { ok: response.ok, status: response.status, detail: response.ok ? undefined : await response.text() };
    }));
    return json({ sent: results.filter((r) => r.ok).length, total: results.length, results });
  } catch (error) {
    console.error("send-air-push error", error);
    return json({ error: error instanceof Error ? error.message : "Unexpected server error" }, 500);
  }
});
