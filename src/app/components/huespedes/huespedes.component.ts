import { isPlatformBrowser } from '@angular/common';
import { AfterViewInit, Component, ElementRef, Inject, OnDestroy, PLATFORM_ID, ViewChild, computed, signal } from '@angular/core';
import { initReveal } from '../../shared/reveal';

@Component({
  selector: 'app-huespedes',
  standalone: true,
  templateUrl: './huespedes.component.html',
  styleUrls: ['./huespedes.component.css', './huespedes-book.css', './huespedes-spread.css', './huespedes-form.css'],
})
export class HuespedesComponent implements AfterViewInit, OnDestroy {
  @ViewChild('coverBtn') private coverBtn?: ElementRef<HTMLButtonElement>;
  @ViewChild('pagesEl') private pagesEl?: ElementRef<HTMLDivElement>;
  @ViewChild('formDialog') private formDialog?: ElementRef<HTMLDialogElement>;
  @ViewChild('fileInput') private fileInput?: ElementRef<HTMLInputElement>;

  private observer: IntersectionObserver | null = null;
  private trigger: HTMLElement | null = null;
  private touchX = 0;
  private touchY = 0;
  private photoUrl: string | null = null;

  readonly bookOpen = signal(false);
  readonly page = signal(0);

  readonly photoPreview = signal<string | null>(null);
  readonly name = signal('');
  readonly locality = signal('');
  readonly dedication = signal('');
  readonly nameTouched = signal(false);
  readonly nameInvalid = computed(() => this.nameTouched() && !this.name().trim());
  readonly dedicationCount = computed(() => this.dedication().length);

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
      this.revokePhoto();
    }
  }

  openBook(): void {
    this.page.set(0);
    this.bookOpen.set(true);
    setTimeout(() => this.pagesEl?.nativeElement.focus());
  }

  closeBook(): void {
    if (!this.bookOpen()) {
      return;
    }
    this.bookOpen.set(false);
    setTimeout(() => this.coverBtn?.nativeElement.focus());
  }

  goPage(dir: 'prev' | 'next'): void {
    const next = dir === 'next' ? 1 : -1;
    this.page.update((i) => (i + next + 2) % 2);
  }

  onBookKeydown(event: KeyboardEvent): void {
    if (event.key === 'ArrowLeft') {
      event.preventDefault();
      this.goPage('prev');
    } else if (event.key === 'ArrowRight') {
      event.preventDefault();
      this.goPage('next');
    } else if (event.key === 'Escape') {
      this.closeBook();
    }
  }

  onBookTouchStart(event: TouchEvent): void {
    const t = event.touches[0];
    this.touchX = t.clientX;
    this.touchY = t.clientY;
  }

  onBookTouchEnd(event: TouchEvent): void {
    const t = event.changedTouches[0];
    const dx = t.clientX - this.touchX;
    const dy = t.clientY - this.touchY;
    if (Math.abs(dx) > 48 && Math.abs(dx) > Math.abs(dy)) {
      this.goPage(dx > 0 ? 'prev' : 'next');
    }
  }

  openForm(event: Event): void {
    this.trigger = event.currentTarget as HTMLElement;
    const dialog = this.formDialog?.nativeElement;
    if (dialog && !dialog.open) {
      dialog.showModal();
    }
    document.body.style.overflow = 'hidden';
  }

  closeForm(): void {
    this.formDialog?.nativeElement.close();
  }

  onFormClose(): void {
    document.body.style.overflow = '';
    this.trigger?.focus();
    this.trigger = null;
  }

  onFormBackdrop(event: MouseEvent): void {
    if (event.target === this.formDialog?.nativeElement) {
      this.closeForm();
    }
  }

  onPhotoSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    this.revokePhoto();
    if (file) {
      this.photoUrl = URL.createObjectURL(file);
      this.photoPreview.set(this.photoUrl);
    } else {
      this.photoPreview.set(null);
    }
  }

  private revokePhoto(): void {
    if (this.photoUrl) {
      URL.revokeObjectURL(this.photoUrl);
      this.photoUrl = null;
    }
  }
}
