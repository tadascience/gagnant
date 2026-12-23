/* Pointing at a function that links to a pkgdown reference page shows what the
   page says of it: its title, its usage and its description.

   The browser reads the page when the link is pointed at, or focused with the
   keyboard. Sites that don't let others read their pages, such as rdrr.io for
   the functions of R itself, keep a plain link. */

(() => {
  'use strict';

  const DELAY_SHOW = 300;
  const DELAY_HIDE = 200;
  const ID = 'doc-popup';

  /* Reading the page -------------------------------------------------------- */

  const pages = new Map();

  // The page at a URL, or null when it can't be read or isn't a reference page.
  function page(url) {
    if (!pages.has(url)) {
      pages.set(
        url,
        read(url).catch(() => null)
      );
    }
    return pages.get(url);
  }

  async function read(url, redirected = false) {
    const response = await fetch(url, {
      credentials: 'omit',
      referrerPolicy: 'no-referrer',
      signal: AbortSignal.timeout(5000)
    });
    if (!response.ok) {
      return null;
    }
    // Inert: its scripts don't run, and its images don't load.
    const doc = new DOMParser().parseFromString(
      await response.text(),
      'text/html'
    );
    // pkgdown redirects the topics that moved with a page of its own.
    const refresh = doc.querySelector('meta[http-equiv="refresh" i]');
    if (refresh && !redirected) {
      const target = /url=(.+)$/i.exec(refresh.content);
      const next = target && new URL(target[1].trim(), url);
      return next && isReference(next) ? read(next.href, true) : null;
    }
    return doc.querySelector('.ref-description, #ref-usage') ? doc : null;
  }

  function isReference(url) {
    return (
      /^https?:$/.test(url.protocol) &&
      /\/reference\/(?!index\.html)[^/]+\.html$/.test(url.pathname)
    );
  }

  /* What the page says ------------------------------------------------------ */

  // A copy of what is in `from`, made of these elements only, without their
  // attributes but the classes of highlighted code: the page is another site's.
  const KEPT = new Set(['B', 'CODE', 'EM', 'I', 'SPAN', 'STRONG']);

  function copy(from, to) {
    for (const node of from.childNodes) {
      if (node.nodeType === Node.TEXT_NODE) {
        to.append(node.data);
      } else if (node.nodeType === Node.ELEMENT_NODE) {
        if (node.matches('script, style, .anchor')) {
          continue;
        }
        let target = to;
        if (KEPT.has(node.tagName)) {
          target = document.createElement(node.tagName);
          if (/^[a-z]{2}$/.test(node.className)) {
            target.className = node.className;
          }
          to.append(target);
        }
        copy(node, target);
      }
    }
    return to;
  }

  function element(tag, className, from) {
    const result = document.createElement(tag);
    if (className) {
      result.className = className;
    }
    if (typeof from === 'string') {
      result.textContent = from;
    } else if (from) {
      copy(from, result);
    }
    return result;
  }

  // The usage of `name`: a page may document several functions. pkgdown puts
  // each line of code in an element.
  function usage(doc, name) {
    const code = doc.querySelector('#ref-usage ~ div pre code, #ref-usage ~ pre');
    if (!code) {
      return null;
    }
    const calls = [];
    let depth = 0;
    let call = null;
    for (const line of code.children) {
      const text = line.textContent;
      if (depth === 0) {
        call = text.trim() === '' ? null : { text: '', lines: [] };
        if (call) {
          calls.push(call);
        }
      }
      if (call) {
        call.text += text;
        call.lines.push(line);
      }
      depth = Math.max(0, depth + balance(text));
    }
    const found = calls.find(
      ({ text }) => text.trimStart().replace(/^`|`(?=\()/g, '').startsWith(name + '(')
    );
    if (!found) {
      return null;
    }
    const pre = document.createElement('pre');
    const result = pre.appendChild(document.createElement('code'));
    found.lines.forEach(line => {
      const last = result.appendChild(element('span', '', line));
      if (!last.textContent.endsWith('\n')) {
        result.append('\n');
      }
    });
    return pre;
  }

  function balance(text) {
    const code = text.replace(/"(\\.|[^"\\])*"|'(\\.|[^'\\])*'/g, '');
    return (
      (code.match(/[([{]/g) || []).length - (code.match(/[)\]}]/g) || []).length
    );
  }

  function content(doc, link) {
    const name = link.textContent.replace(/\(\)$/, '').split('::').pop().trim();
    const title = doc.querySelector('.page-header h1, main h1');
    const site = doc.querySelector('.navbar-brand');
    const description = doc.querySelector('.ref-description p');

    const result = document.createDocumentFragment();
    const header = result.appendChild(element('div', 'doc-popup-header'));
    header.append(element('strong', '', title));
    if (site) {
      header.append(element('span', 'doc-popup-package', site.textContent.trim()));
    }
    const call = usage(doc, name);
    if (call) {
      result.append(call);
    }
    if (description) {
      result.append(element('p', '', description));
    }
    return result;
  }

  /* Showing it -------------------------------------------------------------- */

  let popup = null;
  let current = null;
  let timer = null;

  function later(callback, delay) {
    clearTimeout(timer);
    timer = setTimeout(callback, delay);
  }

  async function show(link) {
    current = link;
    const doc = await page(link.href.replace(/[#?].*$/, ''));
    // Another link, or none, is pointed at since.
    if (current !== link || doc === null) {
      return;
    }
    popup?.remove();
    popup = element('div', 'doc-popup');
    popup.id = ID;
    popup.setAttribute('role', 'tooltip');
    popup.append(content(doc, link));
    // One can point at the popup, to read or copy from it.
    popup.addEventListener('pointerenter', () => clearTimeout(timer));
    popup.addEventListener('pointerleave', () => later(hide, DELAY_HIDE));
    document.body.append(popup);
    follow();
    link.setAttribute('aria-describedby', ID);
  }

  function hide() {
    clearTimeout(timer);
    current?.removeAttribute('aria-describedby');
    current = null;
    popup?.remove();
    popup = null;
  }

  // Below the link, or above it when there is more room.
  function place(link) {
    const gap = 6;
    const at = link.getClientRects()[0];
    const below = window.innerHeight - at.bottom - 2 * gap;
    const above = at.top - 2 * gap;
    const up = popup.offsetHeight > below && above > below;
    popup.style.maxHeight = `${Math.min(up ? above : below, 420)}px`;
    const left = Math.min(at.left, window.innerWidth - popup.offsetWidth - gap);
    popup.style.left = `${Math.max(gap, left)}px`;
    popup.style.top = up
      ? `${at.top - gap - popup.offsetHeight}px`
      : `${at.bottom + gap}px`;
  }

  // Focusing a link may scroll the page to it, smoothly: the popup stays with
  // its link, and shows while the link is on the screen.
  function follow() {
    if (popup) {
      const at = current.getBoundingClientRect();
      const seen = at.bottom > 0 && at.top < window.innerHeight;
      popup.style.visibility = seen ? 'visible' : 'hidden';
      if (seen) {
        place(current);
      }
    }
  }

  function start() {
    for (const link of document.querySelectorAll('main code a[href]')) {
      const url = new URL(link.href);
      if (!isReference(url) || url.pathname === window.location.pathname) {
        continue;
      }
      link.addEventListener('pointerenter', event => {
        // Touching a link follows it.
        if (event.pointerType !== 'touch' && current !== link) {
          later(() => {
            hide();
            show(link);
          }, DELAY_SHOW);
        } else {
          clearTimeout(timer);
        }
      });
      link.addEventListener('pointerleave', () => later(hide, DELAY_HIDE));
      link.addEventListener('focus', () => {
        if (link.matches(':focus-visible')) {
          hide();
          show(link);
        }
      });
      link.addEventListener('blur', hide);
    }
    document.addEventListener('keydown', event => {
      if (event.key === 'Escape') {
        hide();
      }
    });
    window.addEventListener('scroll', follow, { passive: true });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start);
  } else {
    start();
  }
})();
