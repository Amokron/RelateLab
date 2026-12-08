import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { decodeSave, GameState } from './Game';

const SLOT_KEY: string = 'chapter-v1';

export class SaveSlot {
  private readonly preferences: preferences.Preferences;

  private constructor(storage: preferences.Preferences) {
    this.preferences = storage;
  }

  static async open(context: common.UIAbilityContext): Promise<SaveSlot> {
    return new SaveSlot(await preferences.getPreferences(context, { name: 'relatelab_progress' }));
  }

  async load(): Promise<GameState | undefined> {
    if (!await this.preferences.has(SLOT_KEY)) {
      return undefined;
    }
    const data = await this.preferences.get(SLOT_KEY, '');
    if (typeof data !== 'string') {
      throw new Error('Save is not text');
    }
    return decodeSave(data);
  }

  async save(state: GameState): Promise<void> {
    const hadPrevious = await this.preferences.has(SLOT_KEY);
    const previous = await this.preferences.get(SLOT_KEY, '');
    await this.preferences.put(SLOT_KEY, JSON.stringify(state));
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
}
