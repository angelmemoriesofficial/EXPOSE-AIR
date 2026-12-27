import { createRemoteJWKSet, jwtVerify } from "npm:jose@5.9.6";

const FIREBASE_PROJECT_ID = "expose-air";
const FIREBASE_ISSUER = `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`;
const FIREBASE_JWKS = createRemoteJWKSet(
  new URL("https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"),
);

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

function base64url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function pemToBytes(pem: string): Uint8Array {
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "").replace(/\s/g, "");
  const binary = atob(body);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

async function firebaseAccessToken(serviceAccount: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claims = base64url(new TextEncoder().encode(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const unsigned = header + "." + claims;
  const key = await crypto.subtle.importKey(
    "pkcs8", pemToBytes(serviceAccount.private_key), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const assertion = unsigned + "." + base64url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || !result.access_token) throw new Error("Google service account authentication failed");
  return result.access_token as string;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "POST required" }, 405);

  try {
    const authorization = request.headers.get("Authorization") ?? "";
    const match = authorization.match(/^Bearer\s+(.+)$/i);
    if (!match) return json({ error: "Firebase sign-in required" }, 401);

    const { payload } = await jwtVerify(match[1], FIREBASE_JWKS, {
      issuer: FIREBASE_ISSUER,
      audience: FIREBASE_PROJECT_ID,
      algorithms: ["RS256"],
    });
    const senderUid = payload.sub;
    if (typeof senderUid !== "string" || !senderUid) return json({ error: "Invalid Firebase user" }, 401);

    const input = await request.json();
    const conversationId = String(input.conversationId ?? "");
    const recipientUid = String(input.recipientUid ?? "");
    const title = String(input.title ?? "EXPOSE AIR").slice(0, 80);
    const body = String(input.body ?? "You have a new message").slice(0, 500);
    if (!/^[0-9a-f-]{36}$/i.test(conversationId) || !recipientUid || recipientUid.length > 128 || !body.trim()) {
      return json({ error: "conversationId, recipientUid and body are required" }, 400);
    }
    if (recipientUid === senderUid) return json({ sent: 0, reason: "self notification skipped" });

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRole = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const serviceAccountRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!supabaseUrl || !serviceRole || !serviceAccountRaw) {
      return json({ error: "Push service is not configured yet" }, 503);
    }

    // Only notify a recipient who shares this conversation with the signed-in sender.
    const membersUrl = new URL("/rest/v1/air_conversation_members", supabaseUrl);
    membersUrl.search = new URLSearchParams({
      select: "user_id",
      conversation_id: `eq.${conversationId}`,
      user_id: `in.(${senderUid},${recipientUid})`,
    }).toString();
    const membersResponse = await fetch(membersUrl, {
      headers: { apikey: serviceRole, Authorization: `Bearer ${serviceRole}` },
    });
    if (!membersResponse.ok) return json({ error: "Could not verify conversation membership" }, 502);
    const members = await membersResponse.json();
    const memberIds = new Set((members as Array<{ user_id: string }>).map((item) => item.user_id));
    if (!memberIds.has(senderUid) || !memberIds.has(recipientUid)) {
      return json({ error: "Both users must belong to this conversation" }, 403);
    }

    const serviceAccount = JSON.parse(serviceAccountRaw);
    if (serviceAccount.project_id !== FIREBASE_PROJECT_ID || !serviceAccount.client_email || !serviceAccount.private_key) {
      return json({ error: "Firebase service account does not match EXPOSE AIR" }, 500);
    }
    const googleToken = await firebaseAccessToken(serviceAccount);
    const documentsUrl = `https://firestore.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/databases/(default)/documents/users/${encodeURIComponent(recipientUid)}/deviceTokens`;
    const tokenResponse = await fetch(documentsUrl, { headers: { Authorization: `Bearer ${googleToken}` } });
    if (!tokenResponse.ok) return json({ error: "Could not read recipient notification tokens" }, 502);
    const tokenData = await tokenResponse.json();
    const tokens = (tokenData.documents ?? [])
      .map((doc: { fields?: { token?: { stringValue?: string } } }) => doc.fields?.token?.stringValue)
      .filter((token: unknown): token is string => typeof token === "string" && token.length > 20);
    if (!tokens.length) return json({ sent: 0, reason: "recipient has no registered device" });

    const sendResults = await Promise.all(tokens.map(async (token: string) => {
      const response = await fetch(`https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${googleToken}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token,
            data: { title, body, conversationId, senderUid },
            android: { priority: "HIGH" },
          },
        }),
      });
      return response.ok;
    }));
    const sent = sendResults.filter(Boolean).length;
    return json({ sent, failed: sendResults.length - sent });
  } catch (error) {
    console.error("EXPOSE AIR push sender error:", error instanceof Error ? error.message : "unknown");
    return json({ error: "Notification could not be sent" }, 500);
  }
});
