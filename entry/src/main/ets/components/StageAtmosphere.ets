@Component
export struct StageAtmosphere {
  @Prop @Watch('updateTimer') active: boolean = true;
  @Prop @Watch('resetShot') shot: string = '';
  @Prop room: string = 'hall';
  @Prop @Watch('flash') lightning: boolean = false;
  private readonly canvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private ready: boolean = false;
  private timer: number = -1;
  private seconds: number = 0;
  private lastFrame: number = 0;
  private flashUntil: number = 0;

  aboutToDisappear(): void {
    this.ready = false;
    clearInterval(this.timer);
  }

  private resetShot(): void {
    this.seconds = 0;
  }

  private flash(): void {
    if (this.lightning && this.active) {
      this.flashUntil = Date.now() + 80;
      this.draw();
    }
  }

  private updateTimer(): void {
    clearInterval(this.timer);
    this.timer = -1;
    if (!this.ready || !this.active) {
      return;
    }
    this.lastFrame = Date.now();
    this.draw();
    this.timer = setInterval((): void => { this.draw(); }, 33);
  }

  private cycle(seconds: number): number {
    return (1 - Math.cos(this.seconds * Math.PI * 2 / seconds)) / 2;
  }

  private rain(count: number, speed: number, alpha: number, width: number, height: number): void {
    this.canvas.beginPath();
    for (let index = 0; index < count; index++) {
      const x = ((index * 97.1 + this.seconds * speed * 0.14) % width);
      const y = (index * 173.9 + this.seconds * speed) % height;
      this.canvas.moveTo(x, y);
      this.canvas.lineTo(x + 4, y + speed / 27);
    }
    this.canvas.strokeStyle = 'rgba(167,202,218,' + alpha + ')';
    this.canvas.lineWidth = speed === 380 ? 0.8 : 0.55;
    this.canvas.stroke();
  }

  private draw(): void {
    const width = this.canvas.width;
    const height = this.canvas.height;
    if (!this.ready || width < 1 || height < 1) {
      return;
    }
    const now = Date.now();
    this.seconds += Math.min(0.05, (now - this.lastFrame) / 1000);
    this.lastFrame = now;
    this.canvas.clearRect(0, 0, width, height);
    this.rain(16, 180, 0.06, width, height);
    this.rain(32, 380, 0.12, width, height);

    const windowX = this.room === 'hall' ? width * 0.66 : width * 0.2;
    const light = this.canvas.createRadialGradient(windowX, height * 0.30, 0, windowX, height * 0.30, width * 0.28);
    light.addColorStop(0, 'rgba(151,190,217,' + (0.072 + this.cycle(5) * 0.007) + ')');
    light.addColorStop(1, 'rgba(151,190,217,0)');
    this.canvas.fillStyle = light;
    this.canvas.fillRect(0, 0, width, height * 0.72);

    if (this.room === 'studio') {
      const lamp = this.canvas.createRadialGradient(width * 0.74, height * 0.56, 0,
        width * 0.74, height * 0.56, width * 0.26);
      lamp.addColorStop(0, 'rgba(231,162,94,' + (0.08 + this.cycle(4.2) * 0.012) + ')');
      lamp.addColorStop(1, 'rgba(231,162,94,0)');
      this.canvas.fillStyle = lamp;
      this.canvas.fillRect(width * 0.4, height * 0.22, width * 0.6, height * 0.65);
      this.canvas.save();
      this.canvas.beginPath();
      this.canvas.rect(width * 0.07, height * 0.18, width * 0.10, height * 0.43);
      this.canvas.clip();
      this.canvas.fillStyle = '#2211262C';
      this.canvas.fillRect(width * 0.07 + 3 * this.cycle(7), height * 0.18, width * 0.07, height * 0.43);
      this.canvas.restore();
    }

    this.canvas.beginPath();
    for (let index = 0; index < 18; index++) {
      const x = width * (0.14 + ((index * 47) % 66) / 100);
      const y = height * (0.19 + ((index * 23) % 55) / 100) - 20 * this.cycle(8 + index % 7);
      const radius = 0.5 + (index % 3) * 0.23;
      this.canvas.moveTo(x + radius, y);
      this.canvas.arc(x, y, radius, 0, Math.PI * 2);
    }
    this.canvas.fillStyle = '#26F1BB81';
    this.canvas.fill();
    if (now < this.flashUntil) {
      this.canvas.fillStyle = '#30F3F8FF';
      this.canvas.fillRect(0, 0, width, height);
    }
  }

  build() {
    Canvas(this.canvas)
      .width('100%').height('100%')
      .id(this.active ? 'atmosphere-running' : 'atmosphere-paused')
      .hitTestBehavior(HitTestMode.None)
      .onReady((): void => {
        this.ready = true;
        this.updateTimer();
      })
  }
}
