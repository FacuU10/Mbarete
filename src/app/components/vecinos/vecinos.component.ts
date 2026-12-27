import { isPlatformBrowser } from '@angular/common';
import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID } from '@angular/core';
import { initReveal } from '../../shared/reveal';

const GAP_MS = 3000;
const SPEED = 194;
const MIN_DUR = 6;

@Component({
  selector: 'app-vecinos',
  standalone: true,
  templateUrl: './vecinos.component.html',
  styleUrls: ['./vecinos.component.css'],
})
export class VecinosComponent implements AfterViewInit, OnDestroy {
  private revealObserver: IntersectionObserver | null = null;
  private viewObserver: IntersectionObserver | null = null;
  private loadObserver: IntersectionObserver | null = null;
  private stage: HTMLElement | null = null;
  private video: HTMLVideoElement | null = null;
  private img: HTMLImageElement | null = null;
  private toggle: HTMLButtonElement | null = null;
  private reduced = false;
  private mode: 'video' | 'img' = 'video';
  private userPaused = false;
  private inView = false;
  private pageHidden = false;
  private phase: 'walk' | 'gap' = 'walk';
  private gapTimer: ReturnType<typeof setTimeout> | null = null;
  private elapsed = 0;
  private lastTs = 0;
  private rafId = 0;
  private srcLoaded = false;
  private endedBound = false;
  private boundVisibility = () => {
    this.pageHidden = document.visibilityState === 'hidden';
    this.sync();
  };
  private boundResize = () => {
    this.applyRate();
    this.place();
  };

  constructor(
    private host: ElementRef<HTMLElement>,
    @Inject(PLATFORM_ID) private platformId: object,
  ) {}

  ngAfterViewInit(): void {
    if (!isPlatformBrowser(this.platformId)) {
      return;
    }
    const el = this.host.nativeElement;
    this.revealObserver = initReveal(el, this.platformId);

    this.stage = el.querySelector('.vecinos-stage');
    this.video = el.querySelector('video.vecinos-walker');
    this.img = el.querySelector('img.vecinos-walker');
    this.toggle = el.querySelector('.vecinos-pause');
    if (!this.stage || !this.toggle) {
      return;
    }

    this.reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (this.reduced) {
      el.classList.add('vecinos--reduced');
      return;
    }

    const canWebm =
      !!this.video?.canPlayType('video/webm; codecs="vp9"') ||
      !!this.video?.canPlayType('video/webm');
    if (!canWebm) {
      el.classList.add('vecinos--fallback');
      this.mode = 'img';
      this.video?.remove();
      this.video = null;
    } else {
      this.img?.remove();
      this.img = null;
    }

    // Deferred load: attach the video source shortly before the stage shows.
    if (this.mode === 'video' && this.video) {
      this.loadObserver = new IntersectionObserver(
        (entries) => {
          if (entries[0].isIntersecting) {
            this.ensureSrc();
            this.loadObserver?.disconnect();
            this.loadObserver = null;
          }
        },
        { rootMargin: '300px 0px' },
      );
      this.loadObserver.observe(this.stage);
    }

    this.viewObserver = new IntersectionObserver(
      (entries) => {
        this.inView = entries[0].isIntersecting;
        this.sync();
      },
      { threshold: 0 },
    );
    this.viewObserver.observe(this.stage);

    document.addEventListener('visibilitychange', this.boundVisibility);
    window.addEventListener('resize', this.boundResize);

    this.applyRate();
    this.startWalk();
  }

  ngOnDestroy(): void {
    this.revealObserver?.disconnect();
    this.viewObserver?.disconnect();
    this.loadObserver?.disconnect();
    document.removeEventListener('visibilitychange', this.boundVisibility);
    window.removeEventListener('resize', this.boundResize);
    if (this.gapTimer !== null) {
      clearTimeout(this.gapTimer);
    }
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
    }
  }

  private ensureSrc(): void {
    if (this.mode !== 'video' || !this.video || this.srcLoaded) {
      return;
    }
    const src = this.video.getAttribute('data-src');
    if (src) {
      this.video.src = src;
      this.srcLoaded = true;
    }
  }

  private animalWidth(): number {
    const w = parseFloat(getComputedStyle(this.stage!.querySelector('.vecinos-walker')!).width);
    return w || 240;
  }

  private videoDuration(): number {
    if (this.mode === 'video' && this.video && this.video.duration && isFinite(this.video.duration)) {
      return this.video.duration;
    }
    return MIN_DUR;
  }

  private walkDuration(): number {
    return Math.max((this.stage!.clientWidth + this.animalWidth()) / SPEED, MIN_DUR);
  }

  private applyRate(): void {
    if (this.mode === 'video' && this.video) {
      this.video.playbackRate = this.videoDuration() / this.walkDuration();
    }
  }

  private progress(): number {
    if (this.phase !== 'walk') {
      return 1;
    }
    if (this.mode === 'video' && this.video) {
      const d = this.videoDuration();
      return d > 0 ? Math.min(this.video.currentTime / d, 1) : 0;
    }
    return Math.min(this.elapsed / (this.walkDuration() * 1000), 1);
  }

  private place(): void {
    if (!this.stage) {
      return;
    }
    const aw = this.animalWidth();
    const w = this.stage.clientWidth;
    const x = -aw + this.progress() * (w + aw);
    const el = this.mode === 'video' ? this.video : this.img;
    if (el) {
      el.style.transform = 'translate3d(' + x + 'px,0,0)';
    }
  }

  private shouldRun(): boolean {
    return !this.userPaused && this.inView && !this.pageHidden && this.phase === 'walk';
  }

  private sync(): void {
    if (this.reduced) {
      return;
    }
    if (this.shouldRun()) {
      this.ensureSrc();
      if (this.mode === 'video' && this.video && this.video.paused && this.video.src) {
        const p = this.video.play();
        if (p && p.catch) {
          p.catch(() => {});
        }
      }
      if (!this.rafId) {
        this.tick();
      }
    } else {
      if (this.mode === 'video' && this.video && !this.video.paused) {
        this.video.pause();
      }
      if (this.rafId) {
        cancelAnimationFrame(this.rafId);
        this.rafId = 0;
      }
      this.lastTs = 0;
    }
  }

  private tick(): void {
    this.rafId = 0;
    if (!this.shouldRun()) {
      this.sync();
      return;
    }
    if (this.mode !== 'video') {
      const now = performance.now();
      if (this.lastTs) {
        this.elapsed += now - this.lastTs;
      }
      this.lastTs = now;
    }
    this.place();
    if (this.progress() >= 1) {
      if (this.mode === 'video' && this.video && !this.video.paused) {
        this.video.pause();
      }
      this.startGap();
      return;
    }
    this.rafId = requestAnimationFrame(() => this.tick());
  }

  private startGap(): void {
    if (this.phase === 'gap') {
      return;
    }
    this.phase = 'gap';
    this.place();
    this.gapTimer = setTimeout(() => this.startWalk(), GAP_MS);
    this.sync();
  }

  private startWalk(): void {
    this.phase = 'walk';
    this.elapsed = 0;
    this.lastTs = 0;
    if (this.mode === 'video' && this.video) {
      try {
        this.video.currentTime = 0;
      } catch {}
      this.applyRate();
      if (!this.endedBound) {
        this.endedBound = true;
        this.video.addEventListener('ended', () => {
          if (this.phase === 'walk') {
            this.video?.pause();
            this.startGap();
          }
        });
      }
    }
    this.sync();
  }

  onToggle(): void {
    this.userPaused = !this.userPaused;
    this.toggle?.setAttribute('aria-pressed', String(this.userPaused));
    if (this.toggle) {
      this.toggle.textContent = this.userPaused ? 'Reanudar' : 'Pausar';
    }
    this.sync();
  }
}
