// Guards on .github/workflows/internal-testing.yml: the schedule fallback stays in place, and live mode
// (repository variable INTERNAL_TESTING_LIVE) is the only way a run may change the tester list, however
// the run was started (schedule, sign-up dispatch or by hand).
//
// The workflow's real "Sync tester list" script is executed with a stand-in `node`, so these tests prove
// the gate itself, not a copy of it. CI checks out only automation/internal-testing (sparse), so there
// the workflow file is absent and these tests are skipped; they run locally.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const WF = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "..", ".github", "workflows", "internal-testing.yml");
const skip = existsSync(WF) ? false : "workflow file not checked out (CI sparse checkout)";
const yml = () => readFileSync(WF, "utf8").replace(/\r\n/g, "\n");

/** The `run: |` block of the "Sync tester list" step, de-indented. */
function syncScript(): string {
  const lines = yml().split("\n");
  const step = lines.findIndex((l) => /- name: Sync tester list/.test(l));
  const start = lines.findIndex((l, i) => i > step && /^\s+run: \|\s*$/.test(l));
  assert.ok(step >= 0 && start > step, "Sync tester list step with a run block");
  const body: string[] = [];
  const indent = (l: string) => l.length - l.trimStart().length;
  const base = indent(lines[start + 1]);
  for (let i = start + 1; i < lines.length && (lines[i].trim() === "" || indent(lines[i]) >= base); i++) body.push(lines[i].slice(base));
  return body.join("\n");
}

/** Runs the gate with MODE/LIVE; returns the exit code and the arguments `node` was called with (null = never). */
function gate(mode: string, live: string | undefined): { code: number; nodeArgs: string | null } {
  const dir = mkdtempSync(join(tmpdir(), "it-gate-"));
  try {
    const marker = join(dir, "called").replace(/\\/g, "/");
    writeFileSync(join(dir, "node"), `#!/bin/sh\necho "$@" > "${marker}"\n`, { mode: 0o755 });
    const env: Record<string, string> = { ...process.env as Record<string, string>, MODE: mode };
    if (live === undefined) delete env.LIVE; else env.LIVE = live;
    const bin = dir.replace(/\\/g, "/").replace(/^([A-Za-z]):/, (_, d) => `/${d.toLowerCase()}`);
    const r = spawnSync("bash", ["-c", `export PATH="${bin}:$PATH"\n${syncScript()}`], { env, encoding: "utf8" });
    assert.equal(r.error, undefined, "bash available");
    const nodeArgs = existsSync(join(dir, "called")) ? readFileSync(join(dir, "called"), "utf8").trim() : null;
    return { code: r.status ?? -1, nodeArgs };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test("workflow: the 30-minute schedule fallback is still configured", { skip }, () => {
  assert.match(yml(), /\n  schedule:\n    - cron: "17,47 \* \* \* \*"/);
});

test("workflow: manual/API dispatch exists with mode dry-run (default), run, health or probe", { skip }, () => {
  assert.match(yml(), /\n  workflow_dispatch:\n    inputs:\n      mode:[\s\S]*?options: \[dry-run, run, health, probe\]\n\s+default: dry-run/);
});

test("workflow: one run at a time, never cancelling a run in progress", { skip }, () => {
  assert.match(yml(), /concurrency:\n  group: internal-testing-play-console\n  cancel-in-progress: false/);
});

test("workflow: automatic runs (schedule, repository_dispatch) are skipped unless live", { skip }, () => {
  assert.match(yml(), /if: github\.event_name == 'workflow_dispatch' \|\| vars\.INTERNAL_TESTING_LIVE == 'true'/);
  // scheduled runs always use mode run, so the gate below applies to them too
  assert.match(yml(), /MODE: \$\{\{ github\.event_name == 'workflow_dispatch' && github\.event\.inputs\.mode \|\| 'run' \}\}/);
  assert.match(yml(), /LIVE: \$\{\{ vars\.INTERNAL_TESTING_LIVE \}\}/);
});

test("gate: mode=run with live mode missing or not 'true' never starts the worker", { skip }, () => {
  for (const live of [undefined, "", "false", "FALSE", "True", "1", "yes", "true "]) {
    const r = gate("run", live);
    assert.notEqual(r.code, 0, `LIVE=${JSON.stringify(live)} must fail the run`);
    assert.equal(r.nodeArgs, null, `LIVE=${JSON.stringify(live)}: the worker must not start (no Play Console write, no email)`);
  }
});

test("gate: mode=run with live mode on starts the worker in run mode", { skip }, () => {
  assert.deepEqual(gate("run", "true"), { code: 0, nodeArgs: "src/main.ts run" });
});

test("gate: dry-run is allowed with live mode off (read-only)", { skip }, () => {
  assert.deepEqual(gate("dry-run", undefined), { code: 0, nodeArgs: "src/main.ts dry-run" });
});

test("gate: health (read-only session check) is allowed with live mode off, and offered as a manual mode", { skip }, () => {
  assert.deepEqual(gate("health", undefined), { code: 0, nodeArgs: "src/main.ts health" });
  assert.match(yml(), /options: \[dry-run, run, health, probe\]/);
});

test("gate: probe (phone add-on test session) is allowed with live mode off and gets its own test secret", { skip }, () => {
  assert.deepEqual(gate("probe", undefined), { code: 0, nodeArgs: "src/main.ts probe" });
  assert.match(yml(), /PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST: \$\{\{ secrets\.PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST \}\}/);
});
