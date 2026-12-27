import { Component, computed, signal } from '@angular/core';

interface Slide {
  id: string;
  alt: string;
  thumbLabel: string;
  srcset: string;
  jpg: string;
  width: number;
  height: number;
  thumb: string;
}

@Component({
  selector: 'app-espacios-editorial',
  standalone: true,
  templateUrl: './espacios-editorial.component.html',
  styleUrls: ['./espacios-editorial.component.css'],
})
export class EspaciosEditorialComponent {
  private touchStartX: number | null = null;
  private touchStartY: number | null = null;

  readonly slides: Slide[] = [
    {
      id: 'celeste',
      alt: 'Habitación de Posada Mbarete con paredes celestes y cama doble',
      thumbLabel: 'Ver habitación con paredes celestes',
      srcset:
        'assets/espacios/espacios-habitacion-640.webp 640w, ' +
        'assets/espacios/espacios-habitacion-900.webp 900w, ' +
        'assets/espacios/espacios-habitacion-1280.webp 1280w',
      jpg: 'assets/espacios/espacios-habitacion-1280.jpg',
      width: 1280,
      height: 853,
      thumb: 'assets/espacios/espacios-thumb-10.webp',
    },
    {
      id: 'ventanal',
      alt: 'Habitación luminosa de Posada Mbarete con techo de madera y ventanal al verde',
      thumbLabel: 'Ver habitación luminosa con ventanal',
      srcset:
        'assets/espacios/espacios-ventanal-640.webp 640w, ' +
        'assets/espacios/espacios-ventanal-900.webp 900w, ' +
        'assets/espacios/espacios-ventanal-1280.webp 1280w',
      jpg: 'assets/espacios/espacios-ventanal-1280.jpg',
      width: 1280,
      height: 765,
      thumb: 'assets/espacios/espacios-thumb-17.webp',
    },
    {
      id: 'estar',
      alt: 'Habitación amplia de Posada Mbarete con cama doble y sector de estar',
      thumbLabel: 'Ver habitación con sector de estar',
      srcset:
        'assets/espacios/espacios-sala-640.webp 640w, ' +
        'assets/espacios/espacios-sala-900.webp 900w, ' +
        'assets/espacios/espacios-sala-1280.webp 1280w',
      jpg: 'assets/espacios/espacios-sala-1280.jpg',
      width: 1280,
      height: 853,
      thumb: 'assets/espacios/espacios-thumb-14.webp',
    },
    {
      id: 'techo',
      alt: 'Habitación de Posada Mbarete con cama doble bajo techo de madera',
      thumbLabel: 'Ver habitación bajo techo de madera',
      srcset:
        'assets/espacios/espacios-techo-640.webp 640w, ' +
        'assets/espacios/espacios-techo-900.webp 900w, ' +
        'assets/espacios/espacios-techo-1280.webp 1280w',
      jpg: 'assets/espacios/espacios-techo-1280.jpg',
      width: 1280,
      height: 980,
      thumb: 'assets/espacios/espacios-thumb-16.webp',
    },
    {
      id: 'jardin',
      alt: 'Habitación de Posada Mbarete con paredes oscuras, cama doble y puertas de vidrio al jardín',
      thumbLabel: 'Ver habitación con vista al jardín',
      srcset:
        'assets/espacios/espacios-11-640.webp 640w, ' +
        'assets/espacios/espacios-11-900.webp 900w, ' +
        'assets/espacios/espacios-11-1280.webp 1280w',
      jpg: 'assets/espacios/espacios-11-1280.jpg',
      width: 1280,
      height: 960,
      thumb: 'assets/espacios/espacios-thumb-11.webp',
    },
  ];

  readonly activeIndex = signal(0);
  readonly counterCurrent = computed(() =>
    String(this.activeIndex() + 1).padStart(2, '0'),
  );
  readonly counterTotal = computed(() => String(this.slides.length).padStart(2, '0'));

  go(index: number): void {
    const total = this.slides.length;
    this.activeIndex.set(((index % total) + total) % total);
  }

  next(): void {
    this.go(this.activeIndex() + 1);
  }

  prev(): void {
    this.go(this.activeIndex() - 1);
  }

  onTouchStart(event: TouchEvent): void {
    const touch = event.changedTouches[0];
    this.touchStartX = touch.clientX;
    this.touchStartY = touch.clientY;
  }

  onTouchEnd(event: TouchEvent): void {
    if (this.touchStartX === null || this.touchStartY === null) {
      return;
    }
    const touch = event.changedTouches[0];
    const deltaX = touch.clientX - this.touchStartX;
    const deltaY = touch.clientY - this.touchStartY;
    this.touchStartX = null;
    this.touchStartY = null;

    if (Math.abs(deltaX) > 45 && Math.abs(deltaX) > Math.abs(deltaY)) {
      if (deltaX < 0) {
        this.next();
      } else {
        this.prev();
      }
    }
  }
}
