import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID } from '@angular/core';
import { initReveal } from '../../shared/reveal';

@Component({
  selector: 'app-alojamiento-descanso',
  standalone: true,
  templateUrl: './alojamiento-descanso.component.html',
  styleUrls: ['./alojamiento-descanso.component.css'],
})
export class AlojamientoDescansoComponent implements AfterViewInit, OnDestroy {
  private observer: IntersectionObserver | null = null;

  constructor(
    private host: ElementRef<HTMLElement>,
    @Inject(PLATFORM_ID) private platformId: object,
  ) {}

  ngAfterViewInit(): void {
    this.observer = initReveal(this.host.nativeElement, this.platformId);
  }

  ngOnDestroy(): void {
    this.observer?.disconnect();
  }
}
