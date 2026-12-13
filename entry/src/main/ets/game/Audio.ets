import { common } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';

/**
 * Owns the chapter's dialogue track.
 * Each voice request carries a token so a late callback from a previous line can
 * never pull focus back to the line the player already left.
 */
export class AudioDirector {
  private context: common.UIAbilityContext;
  private muted: boolean = false;
  private voice?: media.AVPlayer;
  private voicePath?: string;
  private onVoiceEnd?: (completed: boolean) => void;
  private token: number = 0;
  private voiceActive: boolean = false;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  setMuted(value: boolean): void {
    this.muted = value;
    if (value) {
      this.stopVoice();
    }
  }

  isVoiceActive(): boolean {
    return this.voiceActive;
  }

  async playVoice(key: string, onEnd: (completed: boolean) => void): Promise<void> {
    const token: number = this.token + 1;
    this.token = token;
    this.releaseVoice();
    if (this.muted || key.length === 0) {
      onEnd(false);
      return;
    }
    this.voiceActive = true;
    this.onVoiceEnd = onEnd;
    const path: string = 'voice/v4/' + key + '.wav';
    const finish = (): void => {
      if (token === this.token) {
        this.releaseVoice();
      }
    };
    try {
      const player = await media.createAVPlayer();
      if (token !== this.token) {
        player.release().then(() => {}).catch(() => {});
        return;
      }
      this.voice = player;
      const fd = this.context.resourceManager.getRawFdSync(path);
      this.voicePath = path;
      player.on('stateChange', (state: media.AVPlayerState) => {
        if (token !== this.token) {
          return;
        }
        try {
          if (state === 'initialized') {
            player.prepare().catch(finish);
          } else if (state === 'prepared') {
            player.setVolume(1);
            player.play().catch(finish);
          } else if (state === 'completed') {
            this.releaseVoice(true);
          }
        } catch (error) {
          finish();
        }
      });
      player.on('error', finish);
      player.fdSrc = { fd: fd.fd, offset: fd.offset, length: fd.length };
    } catch (error) {
      finish();
    }
  }

  stopVoice(): void {
    this.token = this.token + 1;
    this.releaseVoice();
  }

  private releaseVoice(completed: boolean = false): void {
    const player: media.AVPlayer | undefined = this.voice;
    const path: string | undefined = this.voicePath;
    const onEnd = this.onVoiceEnd;
    this.voice = undefined;
    this.voicePath = undefined;
    this.voiceActive = false;
    this.onVoiceEnd = undefined;
    if (player !== undefined) {
      player.release().then(() => {}).catch(() => {});
    }
    if (path !== undefined) {
      try {
        this.context.resourceManager.closeRawFdSync(path);
      } catch (error) {
        // A failed close should never block the next line.
      }
    }
    onEnd?.(completed);
  }
}
