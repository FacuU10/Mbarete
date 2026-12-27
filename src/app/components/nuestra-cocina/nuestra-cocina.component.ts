import { isPlatformBrowser } from '@angular/common';
import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID, ViewChild, signal } from '@angular/core';
import { initReveal } from '../../shared/reveal';

interface CocinaPhoto {
  id: string;
  alt: string;
  srcset: string;
  sizes: string;
  width: number;
  height: number;
  full: string;
}

const SHOT_SIZES = '(min-width: 1024px) 270px, calc(50vw - 1.5rem)';

@Component({
  selector: 'app-nuestra-cocina',
  standalone: true,
  templateUrl: './nuestra-cocina.component.html',
  styleUrls: ['./nuestra-cocina.component.css'],
})
export class NuestraCocinaComponent implements AfterViewInit, OnDestroy {
  @ViewChild('lightbox') private lightbox?: ElementRef<HTMLDialogElement>;

  private observer: IntersectionObserver | null = null;
  private trigger: HTMLElement | null = null;

  readonly photos: CocinaPhoto[] = [
    {
      id: 'mesa',
      alt: 'Comedor de Posada Mbareté con la mesa puesta y la ventana vidriera al atardecer',
      srcset:
        'assets/cocina/cocina-mesa-480.webp 480w, assets/cocina/cocina-mesa-800.webp 800w, assets/cocina/cocina-mesa-1200.webp 1200w',
      sizes: SHOT_SIZES,
      width: 1200,
      height: 2133,
      full: 'assets/cocina/cocina-mesa-1200.webp',
    },
    {
      id: 'desayuno',
      alt: 'Bufet de desayuno con jugos, frutas, panes y bowls sobre la mesa',
      srcset:
        'assets/cocina/cocina-desayuno-480.webp 480w, assets/cocina/cocina-desayuno-800.webp 800w, assets/cocina/cocina-desayuno-1200.webp 1200w',
      sizes: SHOT_SIZES,
      width: 1200,
      height: 2133,
      full: 'assets/cocina/cocina-desayuno-1200.webp',
    },
    {
      id: 'plato-casero',
      alt: 'Plato casero con ensalada fresca y tortilla dorada',
      srcset:
        'assets/cocina/cocina-plato-casero-480.webp 480w, assets/cocina/cocina-plato-casero-800.webp 800w, assets/cocina/cocina-plato-casero-1200.webp 1200w',
      sizes: SHOT_SIZES,
      width: 1200,
      height: 1600,
      full: 'assets/cocina/cocina-plato-casero-1200.webp',
    },
    {
      id: 'pastas',
      alt: 'Ravioles en salsa blanca con tomates cherry y albahaca',
      srcset:
        'assets/cocina/cocina-pastas-480.webp 480w, assets/cocina/cocina-pastas-800.webp 800w, assets/cocina/cocina-pastas-1200.webp 1200w',
      sizes: SHOT_SIZES,
      width: 1200,
      height: 1600,
      full: 'assets/cocina/cocina-pastas-1200.webp',
    },
    {
      id: 'postre',
      alt: 'Postre casero de chocolate servido en plato blanco',
      srcset:
        'assets/cocina/cocina-postre-480.webp 480w, assets/cocina/cocina-postre-800.webp 800w, assets/cocina/cocina-postre-1200.webp 1200w',
      sizes: SHOT_SIZES,
      width: 1200,
      height: 1600,
      full: 'assets/cocina/cocina-postre-1200.webp',
    },
  ];

  readonly zoomed = signal<CocinaPhoto | null>(null);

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

  openZoom(photo: CocinaPhoto, event: Event): void {
    this.trigger = event.currentTarget as HTMLElement;
    this.zoomed.set(photo);
    const dialog = this.lightbox?.nativeElement;
    if (dialog && !dialog.open) {
      dialog.showModal();
    }
    document.body.style.overflow = 'hidden';
  }

  closeZoom(): void {
    this.lightbox?.nativeElement.close();
  }

  onBackdropClick(event: MouseEvent): void {
    if (event.target === this.lightbox?.nativeElement) {
      this.closeZoom();
    }
  }

  onDialogClose(): void {
    this.zoomed.set(null);
    document.body.style.overflow = '';
    this.trigger?.focus();
    this.trigger = null;
  }
}
