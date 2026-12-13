import { common } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';
import { FACTS } from '../game/Facts';

@Component
export struct TapeDeck {
  @Prop tapeKey: string = '';
  @Prop muted: boolean = false;
  @Prop @Watch('visibilityChanged') foreground: boolean = true;
  onClose: () => void = (): void => {};
  @State private mode: string = 'stop';
  @State private positionMs: number = 0;
  @State private durationMs: number = 0;
  @State private failed: boolean = false;
  private deck: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private context?: common.UIAbilityContext;
  private player?: media.AVPlayer;
  private path: string = '';
  private generation: number = 0;
  private timer: number = -1;
  private angle: number = 0;
  private speed: number = 0;
  private vu: number = 0;
  private amplitude: number = -1;
  private waitingSeek: boolean = false;

  aboutToAppear(): void {
    this.context = this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
    this.release();
  }

  private visibilityChanged(): void {
    if (!this.foreground) {
      this.stop();
      clearInterval(this.timer);
    } else {
      this.startClock();
    }
  }

  private startClock(): void {
    clearInterval(this.timer);
    this.timer = setInterval((): void => { this.tick(); }, 33);
  }

  private release(): void {
    this.generation++;
    const player = this.player;
    const path = this.path;
    this.player = undefined;
    this.path = '';
    this.waitingSeek = false;
    this.amplitude = -1;
    if (player !== undefined) {
      player.release().then(() => {}).catch(() => {});
    }
    if (this.context !== undefined && path !== '') {
      this.context.resourceManager.closeRawFd(path).then(() => {}).catch(() => {});
    }
  }

  private stop(): void {
    this.release();
    this.mode = 'stop';
  }

  private rewind(): void {
    this.release();
    this.mode = this.positionMs > 0 ? 'rewind' : 'stop';
    this.startClock();
  }

  private async toggle(): Promise<void> {
    if (this.mode === 'play' || this.mode === 'loading') {
      this.stop();
      return;
    }
    const context = this.context;
    if (context === undefined || this.tapeKey === '' || !this.foreground) {
      return;
    }
    this.release();
    const generation = this.generation;
    const path = 'tape/' + this.tapeKey + '.wav';
    this.mode = 'loading';
    this.failed = false;
    this.startClock();
    try {
      const descriptor = await context.resourceManager.getRawFd(path);
      if (generation !== this.generation) {
        await context.resourceManager.closeRawFd(path);
        return;
      }
      this.path = path;
      const player = await media.createAVPlayer();
      if (generation !== this.generation) {
        await player.release();
        return;
      }
      this.player = player;
      player.on('stateChange', (state: media.AVPlayerState): void => {
        if (generation !== this.generation) {
          return;
        }
        if (state === 'initialized') {
          player.prepare().catch(() => { this.fail(generation); });
        } else if (state === 'prepared') {
          this.durationMs = player.duration;
          player.setVolume(this.muted ? 0 : 1);
          if (this.positionMs > 0 && this.positionMs < this.durationMs) {
            this.waitingSeek = true;
            player.seek(this.positionMs, media.SeekMode.SEEK_CLOSEST);
          } else {
            this.positionMs = 0;
            player.play().catch(() => { this.fail(generation); });
          }
        } else if (state === 'playing') {
          this.mode = 'play';
        } else if (state === 'completed') {
          this.positionMs = this.durationMs;
          this.stop();
        }
      });
      player.on('seekDone', (): void => {
        if (generation === this.generation && this.waitingSeek) {
          this.waitingSeek = false;
          player.play().catch(() => { this.fail(generation); });
        }
      });
      player.on('timeUpdate', (value: number): void => {
        if (generation === this.generation && this.mode === 'play') {
          this.positionMs = value;
        }
      });
      player.on('amplitudeUpdate', (values: number[]): void => {
        if (generation !== this.generation || values.length === 0) {
          return;
        }
        const sample = Math.abs(values[values.length - 1]);
        this.amplitude = sample > 1 ? Math.min(1, sample / 32768) : sample;
      });
      player.on('error', (): void => { this.fail(generation); });
      player.fdSrc = { fd: descriptor.fd, offset: descriptor.offset, length: descriptor.length };
    } catch (error) {
      this.fail(generation);
    }
  }

  private fail(generation: number): void {
    if (generation === this.generation) {
      this.stop();
      this.failed = true;
    }
  }

  private tick(): void {
    const target = this.mode === 'play' ? 150 : (this.mode === 'rewind' ? -720 : 0);
    this.speed += (target - this.speed) * 0.36;
    this.angle = (this.angle + this.speed * 0.033) % 360;
    if (this.mode === 'rewind') {
      this.positionMs = Math.max(0, this.positionMs - 132);
      if (this.positionMs === 0) {
        this.mode = 'stop';
      }
    }
    const signal = this.mode !== 'play' ? 0 : (this.amplitude >= 0 ? this.amplitude :
      0.2 + Math.abs(Math.sin(this.angle / 12)) * 0.53);
    this.vu += (signal - this.vu) * 0.24;
    this.paint();
    if (this.mode === 'stop' && Math.abs(this.speed) < 1 && this.vu < 0.008) {
      clearInterval(this.timer);
    }
  }

  private reel(x: number, y: number, radius: number, rotation: number): void {
    this.deck.beginPath();
    this.deck.arc(x, y, radius, 0, Math.PI * 2);
    this.deck.fillStyle = '#18272B';
    this.deck.fill();
    this.deck.strokeStyle = '#9A8E73';
    this.deck.lineWidth = 1.4;
    this.deck.stroke();
    this.deck.beginPath();
    for (let index = 0; index < 6; index++) {
      const angle = (rotation + index * 60) * Math.PI / 180;
      this.deck.moveTo(x + Math.cos(angle) * radius * 0.27, y + Math.sin(angle) * radius * 0.27);
      this.deck.lineTo(x + Math.cos(angle) * radius * 0.91, y + Math.sin(angle) * radius * 0.91);
    }
    this.deck.stroke();
  }

  private paint(): void {
    const width = this.deck.width;
    const height = this.deck.height;
    this.deck.clearRect(0, 0, width, height);
    const radius = Math.min(33, width * 0.13);
    this.reel(width * 0.23, height * 0.36, radius, this.angle);
    this.reel(width * 0.77, height * 0.36, radius, -this.angle);
    this.deck.fillStyle = '#0D191E';
    this.deck.fillRect(width * 0.24, height * 0.72, width * 0.52, 8);
    this.deck.fillStyle = '#C38B60';
    this.deck.fillRect(width * 0.24, height * 0.72, this.durationMs > 0 ?
      width * 0.52 * Math.min(1, this.positionMs / this.durationMs) : 0, 8);
    const angle = (-40 + 80 * this.vu) * Math.PI / 180;
    this.deck.beginPath();
    this.deck.moveTo(width * 0.5, height * 0.53);
    this.deck.lineTo(width * 0.5 + Math.sin(angle) * 18, height * 0.53 - Math.cos(angle) * 18);
    this.deck.strokeStyle = '#E7B27C';
    this.deck.stroke();
  }

  private clock(): string {
    const total = Math.floor(this.positionMs / 1000);
    const minutes = Math.floor(total / 60);
    const seconds = total % 60;
    return minutes.toString().padStart(2, '0') + ':' + seconds.toString().padStart(2, '0');
  }

  build() {
    Column({ space: 9 }) {
      Row() {
        Text('卷带机').fontSize(20).fontColor('#F4EADE')
        Blank()
        Text('关闭').fontSize(14).fontColor('#E7B27C').padding(9)
          .id('tape-close').onClick((): void => { this.stop(); this.onClose(); })
      }.width('100%')
      Canvas(this.deck).width('100%').height(105)
        .onReady((): void => { this.startClock(); })
      Text(this.clock()).fontSize(19).fontColor('#E7B27C').id('tape-counter')
      Text(this.failed ? '片段暂时无法播放' : (this.tapeKey === '' ? '还没有可回听的片段' :
        '已解锁试听 · 核对点 ' + FACTS.micPause))
        .fontSize(12).fontColor('#BFCAC4')
      Row({ space: 6 }) {
        Button(this.mode === 'play' || this.mode === 'loading' ? '暂停' : '播放')
          .fontSize(13).layoutWeight(1).height(38).backgroundColor('#385353')
          .enabled(this.tapeKey !== '').id('tape-play').onClick((): void => { this.toggle(); })
        Button('停止').fontSize(13).layoutWeight(1).height(38).backgroundColor('#344349')
          .id('tape-stop').onClick((): void => { this.stop(); })
        Button('倒带').fontSize(13).layoutWeight(1).height(38).backgroundColor('#344349')
          .id('tape-rewind').onClick((): void => { this.rewind(); })
      }.width('100%')
    }
    .width('100%').padding(14).borderRadius(13)
    .backgroundColor('#253437').border({ width: 1, color: '#947E5F' })
    .id('tape-deck')
  }
}
