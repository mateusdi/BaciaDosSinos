import pg from "pg";
import { randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";
import { OAuth2Client } from "google-auth-library";
const derive = promisify(scrypt);
const db = process.env.DATABASE_URL
  ? new pg.Pool({
      connectionString: process.env.DATABASE_URL,
      max: 6,
      connectionTimeoutMillis: 4000,
    })
  : null;
db?.on("error", () => console.error("PostgreSQL indisponível"));
const googleClientId = db ? process.env.GOOGLE_CLIENT_ID || "" : "";
export const config = { type: "config", accounts: !!db, googleClientId };
export async function authenticate(m) {
  if (!db) throw Error();
  if (m.type === "google") {
    if (!googleClientId || typeof m.credential !== "string") throw Error();
    const token = await new OAuth2Client().verifyIdToken({
      idToken: m.credential,
      audience: googleClientId,
    });
    const { sub, name, email_verified } = token.getPayload();
    if (!sub || !email_verified) throw Error();
    return (
      await db.query(
        "INSERT INTO tactical_account(identity_key,nickname) VALUES($1,$2) ON CONFLICT(identity_key) DO UPDATE SET identity_key=EXCLUDED.identity_key RETURNING id,nickname",
        ["google:" + sub, (name || "Jogador").slice(0, 24)],
      )
    ).rows[0];
  }
  const name = String(m.name || "").trim();
  if (
    !/^[\p{L}\p{N}_. -]{3,24}$/u.test(name) ||
    typeof m.password !== "string" ||
    m.password.length < 8 ||
    m.password.length > 128
  )
    throw Error();
  const key = "local:" + name.toLowerCase();
  if (m.type === "register") {
    const salt = randomBytes(16).toString("hex");
    const hash = await derive(m.password, salt, 64);
    return (
      await db.query(
        "INSERT INTO tactical_account(identity_key,nickname,password_hash) VALUES($1,$2,$3) RETURNING id,nickname",
        [key, name, salt + ":" + hash.toString("hex")],
      )
    ).rows[0];
  }
  const user = (
    await db.query(
      "SELECT id,nickname,password_hash FROM tactical_account WHERE identity_key=$1",
      [key],
    )
  ).rows[0];
  const [salt, hash] = (user?.password_hash || "missing:").split(":");
  const candidate = await derive(m.password, salt, 64);
  if (!user || !timingSafeEqual(candidate, Buffer.from(hash, "hex")))
    throw Error();
  return { id: user.id, nickname: user.nickname };
}
export async function ranking() {
  return db
    ? (
        await db.query(
          "SELECT nickname AS name,kills::int FROM tactical_account ORDER BY kills DESC,nickname LIMIT 30",
        )
      ).rows
    : [];
}
export function score(user) {
  if (user)
    db.query("UPDATE tactical_account SET kills=kills+1 WHERE id=$1", [
      user.id,
    ]).catch(() => console.error("Falha ao registrar abate"));
}
