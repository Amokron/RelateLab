// Only verification/check.mjs maps the ArkData import here. Nothing in
// this module is packaged into the app. Exercise the real SaveSlot methods
// with a separate working copy and last successfully flushed snapshot.
import { strict as assert } from 'node:assert';

export const preferences = {
  async getPreferences(context, { name }) {
    assert.equal(name, 'relatelab_progress');
    return context.storage;
  }
};

export class MockPreferences {
  persisted = new Map();
  cache = new Map();
  failNextFlush = false;

  async has(key) { return this.cache.has(key); }
  async get(key, fallback) { return this.cache.get(key) ?? fallback; }
  async put(key, value) { this.cache.set(key, value); }
  async delete(key) { this.cache.delete(key); }
  async flush() {
    if (this.failNextFlush) {
      this.failNextFlush = false;
      throw new Error('Simulated storage error');
    }
    this.persisted = new Map(this.cache);
  }
  restart() { this.cache = new Map(this.persisted); }
}
