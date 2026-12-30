import { createHash, randomUUID } from 'node:crypto';
import {
  closeSync, existsSync, lstatSync, mkdirSync, openSync, readFileSync,
  readlinkSync, renameSync, unlinkSync, writeFileSync,
} from 'node:fs';
import { homedir } from 'node:os';
import { basename, dirname, isAbsolute, join, resolve } from 'node:path';

const dataDir = resolve(process.env.EVOLVE_DATA_DIR || join(homedir(), '.claude', 'evolve'));
const ledgerPath = join(dataDir, 'ledger.jsonl');
const verdicts = ['approved', 'rejected', 'deferred'];
const sections = ['①', '②', '③', '④'];

function requireFields(row, fields) {
  for (const field of fields) {
    if (typeof row[field] !== 'string' || !row[field].trim()) {
      throw new Error(`缺少有效字段 ${field}`);
    }
  }
}

function key(...parts) {
  return JSON.stringify(parts);
}

function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value === null || typeof value !== 'object') return value;
  return Object.fromEntries(Object.keys(value).sort().map((name) => [name, canonical(value[name])]));
}

function checkProposal(row) {
  requireFields(row, ['section', 'proposal', 'verdict', 'target']);
  if (!verdicts.includes(row.verdict)) throw new Error(`无效裁定 ${row.verdict}`);
}

function summarize(rows) {
  const proposals = new Map();
  const latest = new Map();
  const versions = new Map();
  const active = new Map();
  const observations = new Map();
  const seen = new Set();
  const legacy = [];

  function apply(row, allowLegacy) {
    if (!row || typeof row !== 'object' || Array.isArray(row)) throw new Error('记录必须是对象');
    requireFields(row, ['date']);
    if (!Object.hasOwn(row, 'type')) {
      if (!allowLegacy) throw new Error('新增记录需要 type');
      checkProposal(row);
      legacy.push(row);
      return true;
    }
    requireFields(row, ['type', 'proposal_id', 'version']);
    const versionKey = key(row.proposal_id, row.version);
    const signature = JSON.stringify(canonical(row));
    if (seen.has(signature)) return false;

    switch (row.type) {
      case 'proposal':
        checkProposal(row);
        if (!sections.includes(row.section)) throw new Error('提案只接受①到④');
        if (row.validation !== undefined) {
          if (!row.validation || typeof row.validation !== 'object') throw new Error('validation 必须是对象');
          requireFields(row.validation, ['status', 'evidence']);
          if (!['通过', '回归', '无改善', '未验证'].includes(row.validation.status)) throw new Error('无效回放状态');
        }
        if (versions.has(versionKey)) throw new Error('已落地的版本不可改写裁定');
        proposals.set(versionKey, row);
        latest.set(row.proposal_id, row);
        break;
      case 'deployment': {
        requireFields(row, ['rollback_ref']);
        if (!isAbsolute(row.rollback_ref)) throw new Error('rollback_ref 必须是绝对路径');
        if (versions.has(versionKey)) throw new Error('落地版本已记录');
        const proposal = proposals.get(versionKey);
        if (latest.get(row.proposal_id)?.version !== row.version || proposal?.verdict !== 'approved') {
          throw new Error('落地版本需要当前批准');
        }
        if (proposal.validation && proposal.validation.status !== '通过') throw new Error('落地版本的行为回放尚未通过');
        versions.set(versionKey, { ...row, opportunities: 0, recurrences: 0, regressions: 0 });
        active.set(row.proposal_id, row.version);
        break;
      }
      case 'observation': {
        requireFields(row, ['task_id', 'evidence']);
        const version = versions.get(versionKey);
        if (!version) throw new Error('观察必须关联已落地版本');
        if (typeof row.recurrence !== 'boolean' || typeof row.regression !== 'boolean') {
          throw new Error('recurrence 与 regression 必须是布尔值');
        }
        const taskKey = key(row.proposal_id, row.version, row.task_id);
        const previous = observations.get(taskKey);
        if (previous) {
          if (previous.recurrence !== row.recurrence || previous.regression !== row.regression) {
            throw new Error(`同一任务的观察相互冲突：${row.task_id}`);
          }
          return false;
        }
        observations.set(taskKey, row);
        version.opportunities += 1;
        version.recurrences += Number(row.recurrence);
        version.regressions += Number(row.regression);
        break;
      }
      case 'rollback':
        requireFields(row, ['evidence']);
        if (active.get(row.proposal_id) !== row.version) throw new Error('只能记录当前版本的实际恢复');
        if (row.restored_version !== null && (row.restored_version === row.version || !versions.has(key(row.proposal_id, row.restored_version)))) {
          throw new Error('恢复目标必须是另一个已落地版本，或 null');
        }
        active.set(row.proposal_id, row.restored_version);
        break;
      default:
        throw new Error(`未知记录类型 ${row.type}`);
    }
    seen.add(signature);
    return true;
  }

  rows.forEach(({ row, line }) => {
    try { apply(row, true); } catch (error) { throw new Error(`${ledgerPath}:${line}: ${error.message}`); }
  });

  return {
    apply,
    report: () => ({
      ledger: ledgerPath,
      legacy,
      proposals: [...latest.values()],
      deployments: [...versions.values()].map((row) => ({
        ...row,
        active: active.get(row.proposal_id) === row.version,
        state: row.opportunities === 0 ? '待观察' : '已有观察',
      })),
      observations: [...observations.values()],
    }),
    deployment: (proposalId, version) => versions.get(key(proposalId, version)),
  };
}

function parseLedger(contents) {
  return contents.replace(/^\uFEFF/, '').split(/\r?\n/).flatMap((text, index) => {
    if (!text.trim()) return [];
    try {
      return [{ row: JSON.parse(text), line: index + 1 }];
    } catch (error) {
      throw new Error(`${ledgerPath}:${index + 1}: ${error.message}`);
    }
  });
}

function readLedger() {
  try { return readFileSync(ledgerPath, 'utf8'); } catch (error) {
    if (error.code === 'ENOENT') return '';
    throw error;
  }
}

function record() {
  const batch = JSON.parse(readFileSync(0, 'utf8').replace(/^\uFEFF/, ''));
  if (!Array.isArray(batch) || !batch.length) throw new Error('标准输入需要非空 JSON 数组');
  mkdirSync(dataDir, { recursive: true });
  const lock = `${ledgerPath}.lock`;
  const handle = openSync(lock, 'wx');
  const temporary = join(dataDir, `.${basename(ledgerPath)}.${randomUUID()}.tmp`);
  try {
    const previous = readLedger();
    const ledger = summarize(parseLedger(previous));
    const added = [];
    for (const input of batch) {
      let row = input;
      let plan;
      if (row?.type === 'deployment') {
        const previous = ledger.deployment(row.proposal_id, row.version);
        if (!previous) plan = checkRollback(row.rollback_ref);
        row = { ...row, rollback_sha256: previous?.rollback_sha256 ?? plan?.sha256 };
      }
      if (!ledger.apply(row, false)) continue;
      if (plan && (!plan.ready || plan.proposal_id !== row.proposal_id || plan.version !== row.version)) {
        throw new Error(`还原清单未通过或版本不符：${row.rollback_ref}`);
      }
      if (row.type === 'rollback') {
        const { rollback_ref, rollback_sha256 } = ledger.deployment(row.proposal_id, row.version);
        const plan = checkRollback(rollback_ref, 'before');
        if (!plan.ready || plan.sha256 !== rollback_sha256 || plan.proposal_id !== row.proposal_id || plan.version !== row.version) {
          throw new Error(`尚未核实整组已恢复：${rollback_ref}`);
        }
      }
      added.push(row);
    }
    if (added.length) {
      const separator = previous && !previous.endsWith('\n') ? '\n' : '';
      const options = { flag: 'wx', mode: existsSync(ledgerPath) ? lstatSync(ledgerPath).mode & 0o777 : 0o600, flush: true };
      if (existsSync(ledgerPath) && !lstatSync(ledgerPath).isFile()) throw new Error('账本路径必须是普通文件');
      writeFileSync(temporary, previous + separator + added.map((row) => `${JSON.stringify(row)}\n`).join(''), options);
      renameSync(temporary, ledgerPath);
    }
    return { ledger: ledgerPath, appended: added.length, duplicates: batch.length - added.length };
  } finally {
    if (existsSync(temporary)) unlinkSync(temporary);
    closeSync(handle);
    unlinkSync(lock);
  }
}

function snapshot(path) {
  if (typeof path !== 'string' || !isAbsolute(path)) throw new Error('文件路径必须是绝对路径');
  let stat;
  try { stat = lstatSync(path); } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
  if (stat.isSymbolicLink()) return { kind: 'symlink', target: readlinkSync(path) };
  if (!stat.isFile()) throw new Error(`仅支持普通文件和符号链接：${path}`);
  return { kind: 'file', sha256: createHash('sha256').update(readFileSync(path)).digest('hex'), mode: stat.mode & 0o777 };
}

function pathKey(path) {
  if (!isAbsolute(path)) throw new Error('清单里的文件路径必须是绝对路径');
  const normalized = resolve(path);
  return process.platform === 'win32' ? normalized.toLowerCase() : normalized;
}

function checkRollback(manifestPath, expectedSide = 'after') {
  if (!isAbsolute(manifestPath)) throw new Error('还原清单路径必须是绝对路径');
  const contents = readFileSync(manifestPath);
  const manifest = JSON.parse(contents.toString('utf8').replace(/^\uFEFF/, ''));
  if (!manifest || typeof manifest !== 'object') throw new Error('无效还原清单');
  requireFields(manifest, ['proposal_id', 'version']);
  if (!Array.isArray(manifest.files) || !manifest.files.length) throw new Error('还原清单缺少文件');
  const paths = new Set(manifest.files.map((file) => {
    requireFields(file, ['path']);
    return pathKey(file.path);
  }));
  if (paths.size !== manifest.files.length) throw new Error('还原清单有重复的目标路径');
  const conflicts = [];
  for (const file of manifest.files) {
    if (!Object.hasOwn(file, 'before') || !Object.hasOwn(file, 'after')) throw new Error(`缺少修改前后状态：${file.path}`);
    const actual = snapshot(file.path);
    const expected = file[expectedSide];
    if (JSON.stringify(canonical(actual)) !== JSON.stringify(canonical(expected))) {
      const reason = expectedSide === 'after' ? '当前状态偏离落地后状态' : '当前状态尚未恢复到修改前';
      conflicts.push({ path: file.path, reason, expected, actual });
    }
    if (expectedSide === 'after' && file.before !== null) {
      requireFields(file, ['backup_path']);
      if (paths.has(pathKey(file.backup_path))) {
        throw new Error(`备份路径也在修改范围内：${file.backup_path}`);
      }
      const backup = snapshot(file.backup_path);
      if (JSON.stringify(canonical(backup)) !== JSON.stringify(canonical(file.before))) {
        conflicts.push({ path: file.path, reason: '备份缺失或与修改前状态不符', backup_path: file.backup_path });
      }
    }
  }
  const sha256 = createHash('sha256').update(contents).digest('hex');
  return { proposal_id: manifest.proposal_id, version: manifest.version, sha256, files: paths.size, conflicts, ready: conflicts.length === 0 };
}

try {
  const [command, ...args] = process.argv.slice(2);
  let result;
  if (command === 'summary' && !args.length) result = summarize(parseLedger(readLedger())).report();
  else if (command === 'record' && !args.length) result = record();
  else if (command === 'snapshot' && args.length) result = args.map((path) => ({ path, state: snapshot(path) }));
  else if (['check-rollback', 'check-restored'].includes(command) && args.length === 1) {
    result = checkRollback(args[0], command === 'check-restored' ? 'before' : 'after');
    if (!result.ready) process.exitCode = 2;
  } else throw new Error('用法：ledger.mjs summary | record < events.json | snapshot <绝对路径...> | check-rollback <清单> | check-restored <清单>');
  console.log(JSON.stringify(result, null, 2));
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
