import test from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
const { choose, isPreview } = createRequire(import.meta.url)('./player.js');

test('which career a browser starts with', () => {
  const is = (a, want, why) => assert.equal(choose({ id: 'me', have: 'me', known: 4, server: 4, ...a }), want, why);
  is({}, 'keep', 'nothing new on the server');
  is({ server: 6 }, 'cloud', 'played on another device since');
  is({ server: null }, 'keep', 'the server is down: go on here');
  is({ have: null, server: 9, known: 0 }, 'cloud', 'a new browser');
  is({ have: null, server: 0, known: 0 }, 'fresh', 'a new player');
  is({ have: 'guest', server: 0, known: 0 }, 'keep', 'a career begun without a name comes along');
  is({ have: 'guest', server: 3, known: 0 }, 'cloud', 'but never over a saved one');
  is({ have: 'other', server: 0, known: 7 }, 'fresh', "never somebody else's");
  is({ have: 'other', server: 2, known: 7 }, 'cloud');
  is({ have: 'other', server: null, known: 7 }, 'fresh');
  is({ id: null, have: 'guest' }, 'keep');
  is({ id: null, have: 'me' }, 'fresh', 'a guest does not get the last player\'s career');
});

test("the preview keeps to itself", () => {
  assert.ok(isPreview("/redline/preview/"));
  assert.ok(isPreview("/redline/preview/index.html"));
  assert.ok(!isPreview("/redline/play/"));
});
