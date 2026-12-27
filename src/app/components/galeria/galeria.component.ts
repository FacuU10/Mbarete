import { isPlatformBrowser } from '@angular/common';
import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID, ViewChild, computed, signal } from '@angular/core';
import { initReveal } from '../../shared/reveal';

interface GaleriaPhoto {
  id: string;
  alt: string;
  src: string;
  srcset: string;
  width: number;
  height: number;
}

const ALBUM_SIZES = '(min-width: 901px) 440px, (min-width: 541px) 46vw, 92vw';
const VIEWER_SIZES = '(min-width: 901px) 78vw, 92vw';

function photo(id: string, alt: string, widths: number[], width: number, height: number): GaleriaPhoto {
  return {
    id,
    alt,
    width,
    height,
    src: `assets/galeria/${id}-1280.webp`,
    srcset: widths.map((w) => `assets/galeria/${id}-${w}.webp ${w}w`).join(', '),
  };
}

@Component({
  selector: 'app-galeria',
  standalone: true,
  templateUrl: './galeria.component.html',
  styleUrls: ['./galeria.component.css', './galeria-album.css', './galeria-book.css'],
})
export class GaleriaComponent implements AfterViewInit, OnDestroy {
  @ViewChild('viewer') private viewer?: ElementRef<HTMLDialogElement>;
  @ViewChild('coverBtn') private coverBtn?: ElementRef<HTMLButtonElement>;
  @ViewChild('pagesEl') private pagesEl?: ElementRef<HTMLDivElement>;

  private observer: IntersectionObserver | null = null;
  private trigger: HTMLElement | null = null;
  private touchX = 0;
  private touchY = 0;

  readonly albumSizes = ALBUM_SIZES;
  readonly viewerSizes = VIEWER_SIZES;

  readonly photos: GaleriaPhoto[] = [
    photo('tacuarales', 'Sendero entre tacuarales con una mesa al costado', [640, 1280], 1280, 1920),
    photo('fachada-flores', 'Fachada rosada de la posada enmarcada por flores amarillas', [640, 1280, 1920], 1280, 853),
    photo('galeria-nocturna', 'Galería de la posada iluminada de noche', [640, 1280, 1920], 1280, 1707),
    photo('living-vitral', 'Living con vitral de colores y sillones de mimbre frente al paisaje', [640, 1280, 1920], 1280, 1707),
    photo('paisaje-atardecer', 'Paisaje de campos y árboles bajo un cielo nublado al atardecer', [640, 1280, 1920], 1280, 852),
    photo('fachada-puerta', 'Puerta de madera abierta en la fachada rosada con plantas y sillones', [640, 1280, 1920], 1280, 853),
    photo('fachada-veranda', 'Fachada rosada con galería de columnas cubiertas de enredaderas', [640, 1280, 1920], 1280, 853),
    photo('posada-patio', 'Vista de la posada con patio de pasto bajo un cielo nublado', [640, 1280, 1920], 1280, 853),
    photo('habitacion-patio', 'Habitación con puerta abierta al patio y sillones de mimbre', [640, 1280, 1920], 1280, 853),
  ];

  readonly album = this.photos.slice(0, 5);
  readonly index = signal(-1);
  readonly current = computed(() => (this.index() >= 0 ? this.photos[this.index()] : null));

  readonly albumOpen = signal(false);
  readonly page = signal(0);
  readonly turnDir = signal<'' | 'next' | 'prev'>('');
  readonly albumPhoto = computed(() => this.photos[this.page()]);
  readonly albumPages = computed(() => [this.photos[this.page()]]);

  constructor(
    private host: ElementRef<HTMLElement>,
    @Inject(PLATFORM_ID) private platformId: object,
  ) {}

  ngAfterViewInit(): void {
    this.observer = initReveal(this.host.nativeElement, this.platformId);
  }

  ngOnDestroy(): void {
    this.observer?.disconnect();
    if (isPlatformBrowser(this.platformId)) {
      document.body.style.overflow = '';
    }
  }

  open(index: number, event: Event): void {
    this.trigger = event.currentTarget as HTMLElement;
    this.index.set(index);
    const dialog = this.viewer?.nativeElement;
    if (dialog && !dialog.open) {
      dialog.showModal();
    }
    document.body.style.overflow = 'hidden';
  }

  close(): void {
    this.viewer?.nativeElement.close();
  }

  prev(): void {
    this.index.update((i) => (i - 1 + this.photos.length) % this.photos.length);
  }

  next(): void {
    this.index.update((i) => (i + 1) % this.photos.length);
  }

  onDialogClose(): void {
    const last = this.index();
    this.index.set(-1);
    if (last >= 0 && this.albumOpen()) {
      this.page.set(last);
    }
    document.body.style.overflow = '';
    this.trigger?.focus();
    this.trigger = null;
  }

  onBackdropClick(event: MouseEvent): void {
    if (event.target === this.viewer?.nativeElement) {
      this.close();
    }
  }

  onKeydown(event: KeyboardEvent): void {
    if (event.key === 'ArrowLeft') {
      event.preventDefault();
      this.prev();
    } else if (event.key === 'ArrowRight') {
      event.preventDefault();
      this.next();
    }
  }

  onTouchStart(event: TouchEvent): void {
    const t = event.touches[0];
    this.touchX = t.clientX;
    this.touchY = t.clientY;
  }

  onTouchEnd(event: TouchEvent): void {
    const t = event.changedTouches[0];
    const dx = t.clientX - this.touchX;
    const dy = t.clientY - this.touchY;
    if (Math.abs(dx) > 48 && Math.abs(dx) > Math.abs(dy)) {
      if (dx > 0) {
        this.prev();
      } else {
        this.next();
      }
    }
  }

  openAlbum(): void {
    this.page.set(0);
    this.turnDir.set('');
    this.albumOpen.set(true);
    setTimeout(() => this.pagesEl?.nativeElement.focus());
  }

  closeAlbum(): void {
    if (!this.albumOpen()) {
      return;
    }
    this.albumOpen.set(false);
    this.turnDir.set('');
    setTimeout(() => this.coverBtn?.nativeElement.focus());
  }

  goPage(dir: 'prev' | 'next'): void {
    const n = this.photos.length;
    this.page.update((i) => (dir === 'next' ? i + 1 : i - 1 + n) % n);
    this.turnDir.set(dir);
  }

  onAlbumKeydown(event: KeyboardEvent): void {
    if (event.key === 'ArrowLeft') {
      event.preventDefault();
      this.goPage('prev');
    } else if (event.key === 'ArrowRight') {
      event.preventDefault();
      this.goPage('next');
    } else if (event.key === 'Escape') {
      this.closeAlbum();
    }
  }

  onAlbumTouchEnd(event: TouchEvent): void {
    const t = event.changedTouches[0];
    const dx = t.clientX - this.touchX;
    const dy = t.clientY - this.touchY;
    if (Math.abs(dx) > 48 && Math.abs(dx) > Math.abs(dy)) {
      this.goPage(dx > 0 ? 'prev' : 'next');
    }
  }

  onCtaClick(event: Event): void {
    if (isPlatformBrowser(this.platformId) && window.matchMedia('(max-width: 767.98px)').matches) {
      if (this.albumOpen()) {
        this.pagesEl?.nativeElement.focus();
      } else {
        this.openAlbum();
      }
    } else {
      this.open(0, event);
    }
  }
}
