import { isPlatformBrowser } from '@angular/common';
import {
  AfterViewInit,
  Component,
  ElementRef,
  HostListener,
  OnDestroy,
  PLATFORM_ID,
  ViewChild,
  inject,
  output,
  signal,
} from '@angular/core';

@Component({
  selector: 'app-site-header',
  standalone: true,
  templateUrl: './site-header.component.html',
  styleUrls: ['./site-header.component.css'],
})
export class SiteHeaderComponent implements AfterViewInit, OnDestroy {
  private readonly platformId = inject(PLATFORM_ID);
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  @ViewChild('menuPanel') private menuPanel?: ElementRef<HTMLElement>;
  @ViewChild('navToggle') private navToggle?: ElementRef<HTMLButtonElement>;

  readonly consultar = output<void>();
  readonly scrolled = signal(false);
  readonly menuOpen = signal(false);

  ngAfterViewInit(): void {
    this.updateScrolled();
  }

  ngOnDestroy(): void {
    this.lockScroll(false);
  }

  @HostListener('window:scroll')
  onWindowScroll(): void {
    this.updateScrolled();
  }

  @HostListener('window:resize')
  onWindowResize(): void {
    if (!isPlatformBrowser(this.platformId)) {
      return;
    }
    if (this.menuOpen() && window.innerWidth >= 1024) {
      this.closeMenu(false);
    }
  }

  @HostListener('document:keydown', ['$event'])
  onDocumentKeydown(event: KeyboardEvent): void {
    if (!this.menuOpen()) {
      return;
    }

    if (event.key === 'Escape') {
      event.preventDefault();
      this.closeMenu();
      return;
    }

    if (event.key === 'Tab') {
      this.trapFocus(event);
    }
  }

  toggleMenu(): void {
    if (this.menuOpen()) {
      this.closeMenu();
    } else {
      this.openMenu();
    }
  }

  openMenu(): void {
    this.menuOpen.set(true);
    this.lockScroll(true);
    setTimeout(() => {
      this.menuPanel?.nativeElement
        .querySelector<HTMLElement>('.mobile-menu-nav a')
        ?.focus();
    });
  }

  closeMenu(returnFocus = true): void {
    if (!this.menuOpen()) {
      return;
    }
    this.menuOpen.set(false);
    this.lockScroll(false);
    if (returnFocus) {
      setTimeout(() => this.navToggle?.nativeElement.focus());
    }
  }

  onConsultar(): void {
    this.closeMenu(false);
    this.consultar.emit();
  }

  private updateScrolled(): void {
    if (!isPlatformBrowser(this.platformId)) {
      return;
    }
    this.scrolled.set(window.scrollY > 24);
  }

  private lockScroll(lock: boolean): void {
    if (!isPlatformBrowser(this.platformId)) {
      return;
    }
    document.body.style.overflow = lock ? 'hidden' : '';
  }

  private trapFocus(event: KeyboardEvent): void {
    const panel = this.menuPanel?.nativeElement;
    if (!panel) {
      return;
    }

    const focusable = Array.from(
      panel.querySelectorAll<HTMLElement>(
        'a[href], button:not([disabled]), [tabindex]:not([tabindex="-1"])'
      )
    );
    if (focusable.length === 0) {
      return;
    }

    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    const active = document.activeElement as HTMLElement | null;
    const inside = active ? panel.contains(active) : false;

    if (event.shiftKey && (active === first || !inside)) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && (active === last || !inside)) {
      event.preventDefault();
      first.focus();
    }
  }
}
