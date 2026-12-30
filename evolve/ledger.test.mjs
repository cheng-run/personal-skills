import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('./ledger.mjs', import.meta.url));
const date = '2026-12-30';
const proposal_id = 'review-evidence';
const legacy = { date, section: '⑤', proposal: '旧记录', verdict: 'approved', target: '旧落点' };

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), 'evolve-test-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const ledger = join(dir, 'ledger.jsonl');

  function run(args, input, expected = 0) {
    const result = spawnSync(process.execPath, [script, ...args], {
      input: input === undefined ? undefined : JSON.stringify(input),
      env: { ...process.env, EVOLVE_DATA_DIR: dir },
      encoding: 'utf8',
    });
    assert.equal(result.status, expected, result.stderr || result.stdout);
    return expected === 1 ? result.stderr : JSON.parse(result.stdout);
  }

  function plan(version) {
    const original = join(dir, `${version}-original.md`);
    const backup = join(dir, `${version}-backup.md`);
    const archive = join(dir, `${version}-archive.md`);
    writeFileSync(original, '原内容');
    copyFileSync(original, backup);
    const [before] = run(['snapshot', original]);
    writeFileSync(original, '新内容');
    copyFileSync(backup, archive);
    const [after, archived] = run(['snapshot', original, archive]);
    const rollback_ref = join(dir, `${version}-restore.json`);
    writeFileSync(rollback_ref, JSON.stringify({ proposal_id, version, files: [
      { path: original, before: before.state, after: after.state, backup_path: backup },
      { path: archive, before: null, after: archived.state },
    ] }));
    return { original, archive, backup, rollback_ref };
  }
  return { dir, ledger, run, plan };
}

function event(type, version, fields) {
  return { type, date, proposal_id, version, ...fields };
}

function proposal(version, verdict = 'approved') {
  return event('proposal', version, { section: '①', proposal: '核对证据', verdict, target: 'AGENTS.md' });
}

test('旧账本仍可读，首次追加保留 BOM、原行和缺失的末尾换行边界', (t) => {
  const { ledger, run } = fixture(t);
  const original = `\uFEFF${JSON.stringify(legacy)}`;
  writeFileSync(ledger, original);
  assert.deepEqual(run(['summary']).legacy, [legacy]);
  const revised = proposal('v1', 'deferred');
  assert.equal(run(['record'], [revised]).appended, 1);
  assert.equal(readFileSync(ledger, 'utf8'), `${original}\n${JSON.stringify(revised)}\n`);
  assert.equal(run(['record'], [revised]).duplicates, 1);
});

test('观察按任务与版本去重，零机会保持待观察，恢复后旧版重新生效', (t) => {
  const { run, plan } = fixture(t);
  const first = plan('v1');
  const second = plan('v2');
  const observation = { task_id: 'repo#12', evidence: '验收记录第 32 行', recurrence: true, regression: false };
  const events = [
    proposal('v1'), event('deployment', 'v1', { rollback_ref: first.rollback_ref }),
    event('deployment', 'v1', { rollback_ref: first.rollback_ref }),
    event('observation', 'v1', observation),
    event('observation', 'v1', { ...observation, evidence: '另一条证据指向同一任务' }),
    proposal('v2'), event('deployment', 'v2', { rollback_ref: second.rollback_ref }),
  ];
  const recorded = run(['record'], events);
  assert.deepEqual([recorded.appended, recorded.duplicates], [5, 2]);
  let [old, current] = run(['summary']).deployments;
  assert.deepEqual([old.active, old.opportunities, old.recurrences], [false, 1, 1]);
  assert.deepEqual([current.active, current.opportunities, current.state], [true, 0, '待观察']);
  run(['record'], [event('observation', 'v2', { ...observation, recurrence: false, regression: true })]);
  const restored = event('rollback', 'v2', { evidence: '整组恢复已验收', restored_version: 'v1' });
  assert.match(run(['record'], [restored], 1), /尚未核实整组已恢复/);
  // 测试夹具模拟人工批准后的恢复，记账工具不执行这些文件操作。
  copyFileSync(second.backup, second.original);
  rmSync(second.archive);
  assert.equal(run(['check-restored', second.rollback_ref]).ready, true);
  const manifest = readFileSync(second.rollback_ref, 'utf8');
  writeFileSync(second.rollback_ref, `${manifest}\n`);
  assert.match(run(['record'], [restored], 1), /尚未核实整组已恢复/);
  writeFileSync(second.rollback_ref, manifest);
  run(['record'], [restored]);
  [old, current] = run(['summary']).deployments;
  assert.deepEqual([old.active, current.active, current.opportunities, current.recurrences, current.regressions], [true, false, 1, 0, 1]);
});

test('同一任务的矛盾结果、无批准或过期批准的落地均拒绝整批', (t) => {
  const { ledger, run, plan } = fixture(t);
  const { rollback_ref } = plan('v1');
  const deployed = event('deployment', 'v1', { rollback_ref });
  run(['record'], [proposal('v1', 'deferred')]);
  const before = readFileSync(ledger, 'utf8');
  assert.match(run(['record'], [proposal('v1'), proposal('v2', 'deferred'), deployed], 1), /需要当前批准/);
  assert.equal(readFileSync(ledger, 'utf8'), before);
  assert.match(run(['record'], [deployed], 1), /需要当前批准/);
  const unverified = { ...proposal('v1'), validation: { status: '未验证', evidence: '候选漏跑' } };
  assert.match(run(['record'], [unverified, deployed], 1), /行为回放尚未通过/);
  assert.match(run(['record'], [event('observation', 'v1', { task_id: 'same', evidence: '日志', recurrence: false, regression: false })], 1), /已落地版本/);
  run(['record'], [proposal('v1'), deployed]);
  const observation = { task_id: 'same', evidence: '日志', recurrence: false, regression: false };
  const deployedLedger = readFileSync(ledger, 'utf8');
  assert.match(run(['record'], [event('observation', 'v1', observation), event('observation', 'v1', { ...observation, recurrence: true })], 1), /相互冲突/);
  assert.equal(readFileSync(ledger, 'utf8'), deployedLedger);
});

test('任一落点漂移或备份损坏都阻止整组，并逐项报告冲突', (t) => {
  const { run, plan } = fixture(t);
  const { original, archive, backup, rollback_ref } = plan('v1');
  const clean = run(['check-rollback', rollback_ref]);
  assert.deepEqual([clean.ready, clean.files, clean.conflicts], [true, 2, []]);
  writeFileSync(original, '用户的后续修改');
  writeFileSync(backup, '备份损坏');
  rmSync(archive);
  const changed = run(['check-rollback', rollback_ref], undefined, 2);
  assert.deepEqual(changed.conflicts.map(({ path }) => path), [original, original, archive]);
  assert.equal(readFileSync(original, 'utf8'), '用户的后续修改');
  assert.match(run(['record'], [proposal('v1'), event('deployment', 'v1', { rollback_ref })], 1), /还原清单未通过/);
  assert.deepEqual(run(['summary']).proposals, []);
});

test('坏账本和已有写入锁都保留原数据', (t) => {
  const { ledger, run } = fixture(t);
  writeFileSync(ledger, `${JSON.stringify(legacy)}\n{坏行\n`);
  assert.match(run(['summary'], undefined, 1), /ledger\.jsonl:2:/);
  const invalid = readFileSync(ledger, 'utf8');
  assert.match(run(['record'], [proposal('v1')], 1), /ledger\.jsonl:2:/);
  assert.equal(readFileSync(ledger, 'utf8'), invalid);
  writeFileSync(ledger, JSON.stringify(legacy));
  writeFileSync(`${ledger}.lock`, '另一个写入中的进程');
  assert.match(run(['record'], [proposal('v1')], 1), /EEXIST/);
  assert.equal(readFileSync(ledger, 'utf8'), JSON.stringify(legacy));
});
