// Assembles docs/13-detailed-design/api/openapi.yaml from openapi.root.yaml + paths/*.yaml,
// checks the design-conventions §2 rules on every operation, and regenerates the two generated
// sections of api/api-guide.md (context error codes, operation index).
// Each paths file is a map { "/api/v1/...": PathItem }. Duplicate paths fail the build.
import fs from "node:fs";
import path from "node:path";
import YAML from "yaml";

const docs = path.resolve(import.meta.dirname, "../../docs");
const api = path.join(docs, "13-detailed-design/api");
const root = YAML.parse(fs.readFileSync(path.join(api, "openapi.root.yaml"), "utf8"));
const ptr = (p) => p.replaceAll("~", "~0").replaceAll("/", "~1");
const METHODS = ["get", "put", "post", "patch", "delete"];
const MUTATING = ["put", "post", "patch", "delete"];
const PSEUDO_PERMS = new Set(["public", "guest-session", "device", "authenticated"]);
const problems = [];
const fail = (m) => problems.push(m);

// Permission catalog: `context.resource.action` rows of permissions-matrix §2, with the Sens flag.
const perms = new Map();
// Rows may name several permissions ("`a.b.c` / `a.b.d`") with a matching "N/Y" Sens cell; other tables list names only.
for (const line of fs.readFileSync(path.join(docs, "04-requirements/permissions-matrix.md"), "utf8").split("\n")) {
  if (!line.startsWith("| `")) continue;
  const cells = line.split("|").map((c) => c.trim());
  const names = [...cells[1].matchAll(/`([a-z_]+(?:\.[a-z_]+)+)`/g)].map((m) => m[1]);
  const sens = /^[YN](\/[YN])*$/.test(cells[3] ?? "") ? cells[3].split("/") : null;
  names.forEach((n, i) => {
    const flag = sens ? (sens[i] ?? sens[0]) === "Y" : undefined;
    const prev = perms.get(n);
    perms.set(n, { sensitive: flag ?? prev?.sensitive ?? false });
  });
}

const paths = {};
const operations = [];
const opIds = new Map();
for (const f of fs.readdirSync(path.join(api, "paths")).filter((f) => f.endsWith(".yaml")).sort()) {
  const ctx = f.replace(/\.yaml$/, "");
  const doc = YAML.parse(fs.readFileSync(path.join(api, "paths", f), "utf8")) || {};
  for (const [p, item] of Object.entries(doc)) {
    if (!p.startsWith("/")) continue;
    if (paths[p]) { fail(`duplicate path ${p} in ${f} and ${paths[p].$ref}`); continue; }
    if (!p.startsWith("/api/v1/")) fail(`${f} ${p}: paths start with /api/v1/`);
    paths[p] = { $ref: `./paths/${f}#/${ptr(p)}` };
    for (const method of METHODS.filter((m) => item[m])) {
      const op = item[method];
      const where = `${f} ${method.toUpperCase()} ${p}`;
      const id = op.operationId;
      if (!id) { fail(`${where}: no operationId`); continue; }
      if (opIds.has(id)) fail(`${where}: operationId ${id} also used at ${opIds.get(id)}`);
      opIds.set(id, where);
      if (!new RegExp(`^${ctx}_[a-z][A-Za-z0-9]*$`).test(id)) fail(`${where}: operationId ${id} must be ${ctx}_<camelCase>`);
      const fr = op["x-fr-ids"];
      if (!Array.isArray(fr) || !fr.length || !fr.every((x) => /^(FR|NFR)-[A-Z]+-\d{3}$/.test(x))) fail(`${where}: x-fr-ids must be a non-empty list of FR-/NFR- ids`);
      const perm = op["x-permission"];
      if (typeof perm !== "string") fail(`${where}: x-permission missing`);
      else if (!PSEUDO_PERMS.has(perm) && !perms.has(perm)) fail(`${where}: x-permission ${perm} is not in permissions-matrix §2`);
      if (typeof op["x-idempotent"] !== "boolean") fail(`${where}: x-idempotent missing`);
      if (typeof op["x-audited"] !== "boolean") fail(`${where}: x-audited missing`);
      const safe = op["x-safe"] === true;
      if (safe && (method !== "post" || op["x-idempotent"] !== false)) fail(`${where}: x-safe is only for POST queries with x-idempotent: false`);
      if (MUTATING.includes(method) && !safe) {
        if (op["x-idempotent"] !== true) fail(`${where}: mutating operations are x-idempotent: true`);
        if (!["online-only", "lan", "device"].includes(op["x-offline"])) fail(`${where}: x-offline must be online-only | lan | device (offline-and-sync §3)`);
        const params = [...(item.parameters ?? []), ...(op.parameters ?? [])].map((x) => x.$ref ?? x.name);
        if (!params.some((x) => /IdempotencyKey$|^Idempotency-Key$/.test(x ?? ""))) fail(`${where}: mutating operation lacks the IdempotencyKey parameter`);
      }
      if (perms.get(perm)?.sensitive && op["x-audited"] !== true) fail(`${where}: permission ${perm} is sensitive, so x-audited must be true`);
      if (!op.tags?.length) fail(`${where}: no tag`);
      const codes = Object.keys(op.responses ?? {});
      if (!codes.some((c) => /^2/.test(c))) fail(`${where}: no 2xx response`);
      if (!codes.some((c) => /^4/.test(c))) fail(`${where}: no 4xx response`);
      operations.push({ ctx, method: method.toUpperCase(), path: p, id, perm, fr: fr ?? [], idem: op["x-idempotent"], audited: op["x-audited"], offline: op["x-offline"] ?? "", summary: op.summary ?? "" });
    }
  }
}

// Context error codes: components/<ctx>.yaml → top-level `x-error-codes: [{code, http, meaning, fr?}]`.
const PLATFORM_CODES = new Set(["IDEMPOTENCY_KEY_REQUIRED", "IDEMPOTENCY_KEY_REUSED", "REQUEST_IN_PROGRESS", "DUPLICATE_ENTITY", "MODULE_NOT_ENABLED", "NOT_ENTITLED", "SESSION_CLOSED", "UPGRADE_REQUIRED", "VERSION_CONFLICT", "VALIDATION_FAILED", "UNAUTHENTICATED", "PERMISSION_DENIED", "NOT_FOUND", "RATE_LIMITED", "SERVICE_UNAVAILABLE", "INVALID_TRANSITION"]);
const errorCodes = [];
const seenCodes = new Map();
for (const f of fs.readdirSync(path.join(api, "components")).filter((f) => f.endsWith(".yaml") && !["common.yaml", "errors.yaml"].includes(f)).sort()) {
  const doc = YAML.parse(fs.readFileSync(path.join(api, "components", f), "utf8")) || {};
  for (const e of doc["x-error-codes"] ?? []) {
    const where = `components/${f}`;
    if (!/^[A-Z][A-Z0-9_]+$/.test(e.code ?? "")) { fail(`${where}: bad error code ${e.code}`); continue; }
    if (PLATFORM_CODES.has(e.code)) fail(`${where}: ${e.code} is a platform code (api-guide §4.1); do not redeclare`);
    if (seenCodes.has(e.code)) fail(`${where}: ${e.code} already declared in ${seenCodes.get(e.code)}`);
    seenCodes.set(e.code, where);
    if (![400, 403, 404, 409, 410, 422, 423, 429, 502, 503].includes(e.http)) fail(`${where}: ${e.code} has unusual HTTP status ${e.http}`);
    if (!e.meaning) fail(`${where}: ${e.code} has no meaning`);
    errorCodes.push({ ctx: f.replace(/\.yaml$/, ""), ...e });
  }
}

root.paths = Object.fromEntries(Object.entries(paths).sort(([a], [b]) => a.localeCompare(b)));
const header = "# GENERATED by tools/doc-qa/build-openapi.mjs from openapi.root.yaml + paths/*.yaml — do not edit.\n";
// OPENAPI_OUT=.openapi.<name>.yaml writes a private copy (same folder, so relative $refs resolve) and leaves
// api-guide.md alone, so parallel authors do not overwrite each other's generated files.
const outName = process.env.OPENAPI_OUT || "openapi.yaml";
if (!/^\.?openapi[\w.-]*\.yaml$/.test(outName)) { console.log(`FAIL OPENAPI_OUT must be a file name like .openapi.me.yaml`); process.exit(1); }
fs.writeFileSync(path.join(api, outName), header + YAML.stringify(root, { lineWidth: 0 }));

// api-guide.md generated sections
const esc = (s) => String(s ?? "").replaceAll("|", "\\|").replaceAll("\n", " ");
const guidePath = path.join(api, "api-guide.md");
if (fs.existsSync(guidePath) && !process.env.OPENAPI_OUT) {
  let g = fs.readFileSync(guidePath, "utf8");
  const put = (name, body) => {
    const re = new RegExp(`(<!-- BEGIN GENERATED: ${name} -->)[\\s\\S]*?(<!-- END GENERATED: ${name} -->)`);
    if (!re.test(g)) { fail(`api-guide.md: markers for ${name} missing`); return; }
    g = g.replace(re, `$1\n${body}\n$2`);
  };
  put("context-error-codes", errorCodes.length
    ? `| Context | Code | HTTP | Meaning | FRs |\n|---|---|---|---|---|\n` +
      errorCodes.map((e) => `| ${e.ctx} | \`${e.code}\` | ${e.http} | ${esc(e.meaning)} | ${esc((e.fr ?? []).join(", "))} |`).join("\n")
    : "_No context codes declared yet._");
  put("operation-index", operations.length
    ? `Operations: **${operations.length}**. Offline: \`online-only\`, \`lan\` (also via the edge agent in LAN_ONLY), \`device\` (also queued on the device in DEVICE_ONLY).\n\n| Method | Path | operationId | Permission | Idem. | Audited | Offline | FRs |\n|---|---|---|---|---|---|---|---|\n` +
      [...operations].sort((a, b) => a.ctx.localeCompare(b.ctx) || a.path.localeCompare(b.path) || a.method.localeCompare(b.method))
        .map((o) => `| ${o.method} | \`${o.path}\` | \`${o.id}\` | \`${o.perm}\` | ${o.idem ? "yes" : "no"} | ${o.audited ? "yes" : "no"} | ${o.offline} | ${o.fr.join(", ")} |`).join("\n")
    : "_No operations yet._");
  fs.writeFileSync(guidePath, g);
}

for (const p of problems) console.log(`FAIL ${p}`);
console.log(`openapi.yaml: ${Object.keys(paths).length} paths, ${operations.length} operations, ${errorCodes.length} context error codes, ${perms.size} permissions known`);
process.exit(problems.length ? 1 : 0);
