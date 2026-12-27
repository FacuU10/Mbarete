import { Component, ElementRef, QueryList, ViewChildren, computed, signal } from '@angular/core';

type IconId = 'mate' | 'gota' | 'atardecer' | 'luna';

interface Momento {
  id: string;
  label: string;
  titulo?: string;
  texto: string;
  icon: IconId;
  accent: string;
  tint: string;
  alt: string;
  width: number;
  height: number;
  ratio: number;
  sizes: string;
  srcset?: string;
  jpg?: string;
  native?: string;
}

@Component({
  selector: 'app-experiencias-editorial',
  standalone: true,
  templateUrl: './experiencias-editorial.component.html',
  styleUrls: ['./experiencias-editorial.component.css'],
})
export class ExperienciasEditorialComponent {
  @ViewChildren('tab') private tabs?: QueryList<ElementRef<HTMLButtonElement>>;

  readonly momentos: Momento[] = [
    {
      id: 'apuro',
      label: 'Sin apuro',
      texto: 'Unos mates, el canto de los pájaros y todo el día por delante.',
      icon: 'mate',
      accent: '#C6AA36',
      tint: 'rgba(198, 170, 54, 0.12)',
      alt: 'Sillones de madera bajo los árboles en el predio de Posada Mbareté',
      width: 1280,
      height: 853,
      ratio: 1.5,
      sizes: '(min-width: 900px) 780px, 92vw',
      srcset:
        'assets/experiencias/exp-apuro-640.webp 640w, ' +
        'assets/experiencias/exp-apuro-900.webp 900w, ' +
        'assets/experiencias/exp-apuro-1280.webp 1280w',
      jpg: 'assets/experiencias/exp-apuro-1280.jpg',
    },
    {
      id: 'chapuzon',
      label: 'Un buen chapuzón',
      texto:
        'Un chapuzón, un rato al sol y después, una buena siesta. La combinación perfecta para desconectar de la rutina.',
      icon: 'gota',
      accent: '#F9F8F6',
      tint: 'rgba(249, 248, 246, 0.07)',
      alt: 'Piscina de Posada Mbareté frente a la posada',
      width: 1280,
      height: 814,
      ratio: 1.5726,
      sizes: '(min-width: 900px) 780px, 92vw',
      srcset:
        'assets/experiencias/exp-pileta-640.webp 640w, ' +
        'assets/experiencias/exp-pileta-900.webp 900w, ' +
        'assets/experiencias/exp-pileta-1280.webp 1280w',
      jpg: 'assets/experiencias/exp-pileta-1280.jpg',
    },
    {
      id: 'mates',
      label: 'Entre mates y paisajes',
      texto: 'Hay lugares que invitan a quedarse un ratito más.',
      icon: 'atardecer',
      accent: '#D14D3C',
      tint: 'rgba(209, 77, 60, 0.10)',
      alt: 'Dos personas sentadas en un banco frente al paisaje',
      width: 900,
      height: 1353,
      ratio: 0.6654,
      sizes: '(min-width: 900px) 360px, 62vw',
      srcset:
        'assets/experiencias/exp-paisaje-640.webp 640w, ' +
        'assets/experiencias/exp-paisaje-900.webp 900w',
      jpg: 'assets/experiencias/exp-paisaje-900.jpg',
    },
    {
      id: 'estrellas',
      label: 'Bajo las estrellas',
      titulo: 'Un lugar que tiene payé.',
      texto: 'La luna sobre la laguna, el canto de las ranas y las estrellas como pocas veces las viste.',
      icon: 'luna',
      accent: '#C6AA36',
      tint: 'rgba(0, 0, 0, 0.30)',
      alt: 'Cielo estrellado sobre el quincho de muelle de Posada Mbareté',
      width: 900,
      height: 506,
      ratio: 1.7787,
      sizes: '(min-width: 900px) 860px, 92vw',
      native: 'assets/nochembarete.jpg',
    },
  ];

  readonly activeIndex = signal(2);
  readonly active = computed(() => this.momentos[this.activeIndex()]);

  select(index: number): void {
    const total = this.momentos.length;
    this.activeIndex.set(((index % total) + total) % total);
  }

  onTabsKeydown(event: KeyboardEvent): void {
    const total = this.momentos.length;
    let next: number | null = null;
    if (event.key === 'ArrowRight' || event.key === 'ArrowDown') {
      next = (this.activeIndex() + 1) % total;
    } else if (event.key === 'ArrowLeft' || event.key === 'ArrowUp') {
      next = (this.activeIndex() - 1 + total) % total;
    } else if (event.key === 'Home') {
      next = 0;
    } else if (event.key === 'End') {
      next = total - 1;
    }
    if (next === null) {
      return;
    }
    event.preventDefault();
    this.select(next);
    this.tabs?.toArray()[next]?.nativeElement.focus();
  }
}
