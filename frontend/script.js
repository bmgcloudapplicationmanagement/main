(() => {
  'use strict';

  const API_ENDPOINT = window.B_CYCLES_API_ENDPOINT || '/api/repairs';
  const REQUEST_TIMEOUT_MS = 10000;
  const serviceValues = ['Basic', 'Standard', 'Deluxe', 'Other'];
  const fieldRules = {
    'full-name': (value) => value.trim() ? '' : 'Please enter your name.',
    email: (value) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim())
      ? ''
      : 'Please enter a valid email address.',
    'bicycle-type': (value) => value.trim() ? '' : 'Please enter your bicycle type.',
    service: (value) => serviceValues.includes(value)
      ? ''
      : 'Please select a service category.',
    problem: (value) => value.trim() ? '' : 'Please describe the bicycle problem.'
  };

  const form = document.querySelector('#repair-form');
  const message = document.querySelector('#form-message');
  const menuButton = document.querySelector('.menu-toggle');
  const siteNav = document.querySelector('.site-nav');
  let isSubmitting = false;

  function setError(id, text) {
    const field = document.getElementById(id);
    const error = document.querySelector(`[data-error-for="${id}"]`);

    if (field) {
      field.classList.toggle('invalid', Boolean(text));
      field.setAttribute('aria-invalid', String(Boolean(text)));
    }

    if (error) {
      error.id = `error-${id}`;
      error.textContent = text;
      field?.setAttribute('aria-describedby', error.id);
    }

    return !text;
  }

  function validateRepairForm() {
    let valid = true;

    Object.entries(fieldRules).forEach(([id, rule]) => {
      if (!setError(id, rule(document.getElementById(id).value))) {
        valid = false;
      }
    });

    return valid;
  }

  function buildRepairPayload() {
    return {
      customer_name: document.getElementById('full-name').value.trim(),
      email: document.getElementById('email').value.trim(),
      bicycle_type: document.getElementById('bicycle-type').value.trim(),
      service_type: document.getElementById('service').value,
      description: document.getElementById('problem').value.trim()
    };
  }

  function showSuccessMessage(id) {
    showMessage(
      `Your repair request was submitted successfully. Your repair reference number is #${id}.`,
      'success'
    );
  }

  function showErrorMessage(text) {
    showMessage(text, 'error');
  }

  function showMessage(text, type) {
    message.textContent = text;
    message.className = `form-message ${type}`;
  }

  function setSubmitLoading(isLoading) {
    const button = form.querySelector('.submit-button');
    button.disabled = isLoading;
    form.querySelector('.button-label').hidden = isLoading;
    form.querySelector('.button-loading').hidden = !isLoading;
  }

  function addImageFallbacks() {
    const fallbackStyle = document.createElement('style');
    fallbackStyle.textContent = '.image-fallback-container{background:linear-gradient(135deg,var(--deep),var(--forest));}';
    document.head.appendChild(fallbackStyle);
    document.querySelectorAll('img').forEach((image) => {
      image.addEventListener('error', () => {
        image.classList.add('image-fallback');
        image.style.visibility = 'hidden';
        image.parentElement?.classList.add('image-fallback-container');
        image.alt = `${image.alt} unavailable`;
      }, { once: true });
    });
  }

  function applyApprovedBranding() {
    document.title = 'Dee Cycles | Bicycle Repair in Dublin';
    const description = document.querySelector('meta[name="description"]');
    if (description) {
      description.content = 'Dee Cycles bicycle repair services in Dublin.';
    }
    document.querySelectorAll('.brand').forEach((brand) => {
      const mark = brand.querySelector('.brand-mark');
      brand.textContent = '';
      if (mark) brand.appendChild(mark);
      brand.append('Dee Cycles');
    });
    document.querySelectorAll('p').forEach((paragraph) => {
      paragraph.textContent = paragraph.textContent.replace(/B Cycles/g, 'Dee Cycles');
    });
  }

  function neutraliseUnconfirmedServiceDescriptions() {
    const descriptions = {
      Basic: 'A repair service category selected by the customer.',
      Standard: 'A repair service category selected by the customer.',
      Deluxe: 'A repair service category selected by the customer.',
      Other: 'For a repair request outside the other categories.'
    };

    document.querySelectorAll('.service-card').forEach((card) => {
      const title = card.querySelector('h3')?.textContent.trim();
      const description = card.querySelector('p');
      if (title && description && descriptions[title]) {
        description.textContent = descriptions[title];
      }
    });
  }

  async function submitRepairRequest(payload) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

    try {
      const response = await fetch(API_ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
        signal: controller.signal
      });

      const contentType = response.headers.get('content-type') || '';
      let data = null;

      if (contentType.includes('application/json')) {
        try {
          data = await response.json();
        } catch {
          throw new Error('The repair service returned invalid JSON.');
        }
      }

      if (!response.ok) {
        const details = data?.details ? Object.values(data.details).join(' ') : '';
        if (response.status === 413) {
          throw new Error('Please shorten the information and try again.');
        }
        if (response.status >= 500) {
          throw new Error('The repair service is temporarily unavailable.');
        }
        throw new Error(details || data?.error || 'The repair request could not be submitted.');
      }

      if (response.status !== 201 || !data || typeof data !== 'object' || data.id === undefined) {
        throw new Error('The repair service returned an unexpected response.');
      }

      return data;
    } finally {
      clearTimeout(timeout);
    }
  }

  Object.entries(fieldRules).forEach(([id, rule]) => {
    const field = document.getElementById(id);
    const error = document.querySelector(`[data-error-for="${id}"]`);
    error.id = `error-${id}`;
    field.setAttribute('aria-describedby', error.id);
    field.addEventListener('input', () => setError(id, rule(field.value)));
    field.addEventListener('blur', () => setError(id, rule(field.value)));
  });

  menuButton.addEventListener('click', () => {
    const open = siteNav.classList.toggle('open');
    menuButton.setAttribute('aria-expanded', String(open));
    menuButton.setAttribute('aria-label', open ? 'Close navigation' : 'Open navigation');
  });

  document.querySelectorAll('.site-nav a').forEach((link) => {
    link.addEventListener('click', () => {
      siteNav.classList.remove('open');
      menuButton.setAttribute('aria-expanded', 'false');
      menuButton.setAttribute('aria-label', 'Open navigation');
    });
  });

  form.addEventListener('submit', async (event) => {
    event.preventDefault();

    if (isSubmitting) {
      return;
    }

    if (!validateRepairForm()) {
      showErrorMessage('Please check the highlighted fields and try again.');
      return;
    }

    isSubmitting = true;
    setSubmitLoading(true);
    message.className = 'form-message';

    try {
      const result = await submitRepairRequest(buildRepairPayload());
      showSuccessMessage(result.id);
      form.reset();
      Object.keys(fieldRules).forEach((id) => setError(id, ''));
    } catch (error) {
      const text = error.name === 'AbortError'
        ? 'The request timed out. Please try again later.'
        : error instanceof TypeError
          ? 'We could not reach the repair service. Please try again later.'
          : error.message;
      showErrorMessage(text);
    } finally {
      isSubmitting = false;
      setSubmitLoading(false);
    }
  });

  addImageFallbacks();
  applyApprovedBranding();
  neutraliseUnconfirmedServiceDescriptions();

  const revealItems = document.querySelectorAll(
    '.section-heading, .service-card, .about-copy, .about-image, .request-intro, #repair-form, .contact-inner'
  );
  revealItems.forEach((item) => item.classList.add('reveal'));

  if ('IntersectionObserver' in window && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    const observer = new IntersectionObserver((entries, currentObserver) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          currentObserver.unobserve(entry.target);
        }
      });
    }, { threshold: 0.12 });

    revealItems.forEach((item) => observer.observe(item));
  } else {
    revealItems.forEach((item) => item.classList.add('is-visible'));
  }
})();
