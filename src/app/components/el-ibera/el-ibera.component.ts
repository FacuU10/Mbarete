import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID } from '@angular/core';
import { initReveal } from '../../shared/reveal';

@Component({
  selector: 'app-el-ibera',
  standalone: true,
  templateUrl: './el-ibera.component.html',
  styleUrls: ['./el-ibera.component.css'],
})
export class ElIberaComponent implements AfterViewInit, OnDestroy {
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
