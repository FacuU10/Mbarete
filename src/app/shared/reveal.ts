import { isPlatformBrowser } from '@angular/common';

export function initReveal(host: HTMLElement, platformId: object): IntersectionObserver | null {
  if (!isPlatformBrowser(platformId)) {
    return null;
  }
  if (typeof IntersectionObserver === 'undefined') {
    return null;
  }
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    return null;
  }

  host.classList.add('reveal-ready');

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          host.classList.add('is-visible');
          observer.disconnect();
        }
      }
    },
    { threshold: 0.12, rootMargin: '0px 0px -8% 0px' },
  );

  observer.observe(host);
  return observer;
}
