import { common } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';

/**
 * Owns every sound the chapter makes. One voice track and one ambience track.
 * Each voice request carries a token so a late callback from a previous line can
 * never pull focus back to the line the player already left.
 */
export class AudioDirector {
  private context: common.UIAbilityContext;
  private muted: boolean = false;
  private voice?: media.AVPlayer;
  private voicePath?: string;
  private ambience?: media.AVPlayer;
  private ambiencePath?: string;
  private token: number = 0;
  private voiceActive: boolean = false;
  private ambienceWanted: boolean = false;
  private swellTimer: number = -1;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  setMuted(value: boolean): void {
    this.muted = value;
    if (value) {
      this.stopVoice();
    }
    const ambience = this.ambience;
    if (ambience !== undefined) {
      try {
        ambience.setVolume(value ? 0 : 0.3);
      } catch (error) {
        // A player that is being released no longer accepts volume changes.
      }
    }
  }

  isMuted(): boolean {
    return this.muted;
  }

  isVoiceActive(): boolean {
    return this.voiceActive;
  }

  swellAmbience(): void {
    const player = this.ambience;
    if (this.muted || player === undefined || player.state !== 'playing') {
      return;
    }
    clearTimeout(this.swellTimer);
    player.setVolume(0.56);
    this.swellTimer = setTimeout((): void => {
      if (this.ambience === player && player.state === 'playing') {
        player.setVolume(this.muted ? 0 : 0.3);
      }
    }, 230);
  }

  async playVoice(key: string): Promise<void> {
    const token: number = this.token + 1;
    this.token = token;
    this.releaseVoice();
    if (this.muted || key.length === 0) {
      return;
    }
    this.voiceActive = true;
    const path: string = 'voice/v4/' + key + '.wav';
    try {
      const fd = await this.context.resourceManager.getRawFd(path);
      if (token !== this.token) {
        this.context.resourceManager.closeRawFd(path).then(() => {}).catch(() => {});
        return;
      }
      const player = await media.createAVPlayer();
      if (token !== this.token) {
        player.release().then(() => {}).catch(() => {});
        this.context.resourceManager.closeRawFd(path).then(() => {}).catch(() => {});
        return;
      }
      this.voice = player;
      this.voicePath = path;
      player.on('stateChange', (state: media.AVPlayerState) => {
        if (token !== this.token) {
          return;
        }
        if (state === 'initialized') {
          player.prepare();
        } else if (state === 'prepared') {
          player.setVolume(1);
          player.play();
        } else if (state === 'completed') {
          this.releaseVoice();
        }
      });
      player.on('error', () => {
        if (token === this.token) {
          this.releaseVoice();
        }
      });
      player.fdSrc = { fd: fd.fd, offset: fd.offset, length: fd.length };
    } catch (error) {
      if (token === this.token) {
        this.releaseVoice();
      }
    }
  }

  stopVoice(): void {
    this.token = this.token + 1;
    this.releaseVoice();
  }

  private releaseVoice(): void {
    const player: media.AVPlayer | undefined = this.voice;
    const path: string | undefined = this.voicePath;
    this.voice = undefined;
    this.voicePath = undefined;
    this.voiceActive = false;
    if (player !== undefined) {
      player.release().then(() => {}).catch(() => {});
    }
    if (path !== undefined) {
      this.context.resourceManager.closeRawFd(path).then(() => {}).catch(() => {});
    }
  }

  async startAmbience(): Promise<void> {
    this.ambienceWanted = true;
    if (this.ambience !== undefined) {
      try {
        this.ambience.play();
      } catch (error) {
        // Already playing or still preparing.
      }
      return;
    }
    const path: string = 'audio/rain_loop.wav';
    try {
      const fd = await this.context.resourceManager.getRawFd(path);
      const player = await media.createAVPlayer();
      this.ambience = player;
      this.ambiencePath = path;
      player.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          player.prepare();
        } else if (state === 'prepared') {
          player.loop = true;
          player.setVolume(this.muted ? 0 : 0.3);
          if (this.ambienceWanted) {
            player.play();
          }
        }
      });
      player.on('error', () => {
        this.releaseAmbience();
      });
      player.fdSrc = { fd: fd.fd, offset: fd.offset, length: fd.length };
    } catch (error) {
      this.ambience = undefined;
      this.ambiencePath = undefined;
    }
  }

  pauseAmbience(): void {
    this.ambienceWanted = false;
    const player: media.AVPlayer | undefined = this.ambience;
    if (player !== undefined) {
      try {
        player.pause();
      } catch (error) {
        // Pausing a player that is still preparing is a no-op.
      }
    }
  }

  resumeAmbience(): void {
    this.ambienceWanted = true;
    const player: media.AVPlayer | undefined = this.ambience;
    if (player !== undefined) {
      try {
        player.play();
      } catch (error) {
        // Playing a player that is not prepared yet is a no-op.
      }
    }
  }

  private releaseAmbience(): void {
    const player: media.AVPlayer | undefined = this.ambience;
    const path: string | undefined = this.ambiencePath;
    this.ambience = undefined;
    this.ambiencePath = undefined;
    if (player !== undefined) {
      player.release().then(() => {}).catch(() => {});
    }
    if (path !== undefined) {
      this.context.resourceManager.closeRawFd(path).then(() => {}).catch(() => {});
    }
  }

  stopAll(): void {
    this.stopVoice();
    this.ambienceWanted = false;
    this.releaseAmbience();
  }
}
