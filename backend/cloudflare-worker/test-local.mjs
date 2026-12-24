// Local mock tests for courier auto-detect helpers. Does not call live Ship24.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const dir = dirname(fileURLToPath(import.meta.url));
const source = readFileSync(join(dir, 'worker.js'), 'utf8');

function extractFunction(name) {
  const start = source.indexOf(`function ${name}(`);
  assert.notEqual(start, -1, `missing function ${name}`);
  let i = source.indexOf('{', start);
  let depth = 0;
  for (; i < source.length; i++) {
    if (source[i] === '{') depth++;
    if (source[i] === '}') {
      depth--;
      if (depth === 0) return source.slice(start, i + 1);
    }
  }
  throw new Error(`unterminated function ${name}`);
}

const context = {};
vm.createContext(context);
vm.runInContext(
  [
    extractFunction('firstCourierCode'),
    extractFunction('courierCodeFromTrackingNumbers'),
    extractFunction('detectCourierCode'),
    extractFunction('requestedCourierCode'),
  ].join('\n'),
  context,
);

const { firstCourierCode, detectCourierCode, requestedCourierCode } = context;

assert.equal(firstCourierCode('auto'), null);
assert.equal(firstCourierCode(' Auto-Detect '), null);
assert.equal(firstCourierCode(''), null);
assert.equal(firstCourierCode(['mondialrelay']), 'mondialrelay');
assert.equal(firstCourierCode('it-post'), 'it-post');

// A string courierCode must stay intact. Indexing [0] would incorrectly return "m".
assert.equal(
  detectCourierCode({ tracker: { courierCode: 'mondialrelay' } }, []),
  'mondialrelay',
);
assert.equal(
  detectCourierCode({ tracker: { courierCode: ['dhl'] } }, []),
  'dhl',
);
assert.equal(
  detectCourierCode(
    { tracker: { courierCode: ['ups'] } },
    [{ courierCode: 'brt-it' }, { courierCode: 'ups' }],
  ),
  'brt-it',
);
assert.equal(detectCourierCode({ tracker: {} }, []), null);
assert.equal(
  detectCourierCode({ shipment: { trackingNumbers: [{ tn: 'MR123456', courierCode: 'mondialrelay' }] } }, []),
  'mondialrelay',
);
assert.equal(
  detectCourierCode({ tracker: { courierCodes: ['IT-Post'] } }, []),
  'IT-Post',
);

assert.equal(requestedCourierCode({}), null);
assert.equal(requestedCourierCode({ courierCode: 'auto' }), null);
assert.equal(requestedCourierCode({ courierCode: '  ' }), null);
assert.equal(requestedCourierCode({ courierCode: 'gls-it' }), 'gls-it');
assert.equal(requestedCourierCode({ courierCode: ['fedex'] }), 'fedex');

assert.match(source, /if \(courierCode\) payload\.courierCode = \[courierCode\]/);
assert.doesNotMatch(source, /tracker\?\.courierCode\?\.\[0\]/);
assert.match(source, /toLowerCase\(\) === wanted/);

console.log('test-local: courier auto-detect helpers passed');
