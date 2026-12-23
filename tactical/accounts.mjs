import pg from "pg";
import { randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";

const derive = promisify(scrypt);
const db = process.env.DATABASE_URL
  ? new pg.Pool({
      connectionString: process.env.DATABASE_URL,
      max: 6,
      connectionTimeoutMillis: 4000,
    })
  : null;
db?.on("error", () => console.error("PostgreSQL indisponível"));
export const config = { type: "config", accounts: !!db };
export async function authenticate(m) {
  if (!db || typeof m.name !== "string" || typeof m.password !== "string" ||
      m.password.length < 8 || m.password.length > 128) throw Error();
  const name = m.name.trim();
  const byEmail = m.type === "login" && name.includes("@");
  const email = (byEmail ? name : String(m.email || "")).trim().toLowerCase();
  if (!byEmail && !/^[\p{L}\p{N}_. -]{3,24}$/u.test(name)) throw Error();
  if ((byEmail || m.type === "register") &&
      (email.length > 254 || !/^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/u.test(email))) throw Error();
  const key = "local:" + name.toLowerCase();
  if (m.type === "register") {
    const nickname = String(m.nickname || "").trim() || "Jogador_" + randomBytes(4).toString("hex");
    if (!/^[\p{L}\p{N}_. -]{3,24}$/u.test(nickname)) throw Error();
    const salt = randomBytes(16).toString("hex");
    const hash = await derive(m.password, salt, 64);
    return (
      await db.query(
        "INSERT INTO tactical_account(identity_key,nickname,password_hash,email) VALUES($1,$2,$3,$4) RETURNING id,nickname",
        [key, nickname, salt + ":" + hash.toString("hex"), email],
      )
    ).rows[0];
  }
  const user = (
    await db.query(
      byEmail
        ? "SELECT id,nickname,password_hash FROM tactical_account WHERE lower(email)=$1 AND password_hash IS NOT NULL"
        : "SELECT id,nickname,password_hash FROM tactical_account WHERE identity_key=$1",
      [byEmail ? email : key],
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
