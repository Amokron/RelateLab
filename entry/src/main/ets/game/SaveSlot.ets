import type { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import type { GameState } from './Game';
import { decodeSave, encodeSave, VERSION } from './Game';

export interface RestoredSave {
  state: GameState;
  rewrittenChapter: boolean;
}

const SLOT_KEY: string = 'chapter-v1';
const ENDINGS_KEY: string = 'endings-v1';
const FILM_KEY: string = 'film-seen-v1';

export class SaveSlot {
  private readonly preferences: preferences.Preferences;

  private constructor(storage: preferences.Preferences) {
    this.preferences = storage;
  }

  static async open(context: common.UIAbilityContext): Promise<SaveSlot> {
    return new SaveSlot(await preferences.getPreferences(context, { name: 'relatelab_progress' }));
  }

  async hasSeenFilm(): Promise<boolean> {
    try {
      return await this.preferences.get(FILM_KEY, false) === true;
    } catch (error) {
      return false;
    }
  }

  async markFilmSeen(): Promise<void> {
    await this.preferences.put(FILM_KEY, true);
    await this.preferences.flush();
  }

  async load(): Promise<RestoredSave | undefined> {
    if (!await this.preferences.has(SLOT_KEY)) {
      return undefined;
    }
    const data = await this.preferences.get(SLOT_KEY, '');
    if (typeof data !== 'string') {
      throw new Error('Save is not text');
    }
    const state = decodeSave(data);
    const stored = JSON.parse(data) as GameState;
    return { state: state, rewrittenChapter: stored.version !== VERSION };
  }

  async save(state: GameState): Promise<void> {
    const hadPrevious = await this.preferences.has(SLOT_KEY);
    const previous = hadPrevious ? await this.preferences.get(SLOT_KEY, '') : '';
    await this.preferences.put(SLOT_KEY, encodeSave(state));
    try {
      await this.preferences.flush();
    } catch (failure) {
      if (hadPrevious) {
        await this.preferences.put(SLOT_KEY, previous);
      } else {
        await this.preferences.delete(SLOT_KEY);
      }
      throw new Error('Unable to persist chapter progress');
    }
  }

  async endings(): Promise<string[]> {
    if (!await this.preferences.has(ENDINGS_KEY)) {
      return [];
    }
    const raw = await this.preferences.get(ENDINGS_KEY, '');
    if (typeof raw !== 'string' || raw.length === 0) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as string[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (error) {
      return [];
    }
  }

  async unlock(ending: string): Promise<void> {
    const known = await this.endings();
    if (known.length >= 3 && known.indexOf(ending) >= 0) {
      return;
    }
    const next: string[] = known.slice();
    if (next.indexOf(ending) < 0) {
      next.push(ending);
    }
    await this.preferences.put(ENDINGS_KEY, JSON.stringify(next));
    await this.preferences.flush();
  }

  async clear(): Promise<void> {
    if (await this.preferences.has(SLOT_KEY)) {
      await this.preferences.delete(SLOT_KEY);
      await this.preferences.flush();
    }
  }
}
