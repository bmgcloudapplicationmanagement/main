(() => {
  'use strict';
  const API_ENDPOINT = window.B_CYCLES_API_ENDPOINT || '';
  const REQUEST_TIMEOUT_MS = 10000;
  const fields = {
    'full-name': (v) => v.trim() ? '' : 'Please enter your full name.',
    email: (v) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.trim()) ? '' : 'Please enter a valid email address.',
    phone: (v) => { const digits = v.replace(/\D/g, ''); return digits.length >= 7 && /^[+\d][\d\s().-]*$/.test(v.trim()) ? '' : 'Please enter a valid phone number.'; },
    'bicycle-type': (v) => v ? '' : 'Please select a bicycle type.',
    service: (v) => v ? '' : 'Please select a repair service.',
    problem: (v) => v.trim().length >= 10 ? '' : 'Please describe the problem in at least 10 characters.'
  };
  const menuButton = document.querySelector('.menu-toggle'); const siteNav = document.querySelector('.site-nav'); const form = document.querySelector('#repair-form'); const message = document.querySelector('#form-message'); let isSubmitting = false;
  const focusStyle = document.createElement('style'); focusStyle.textContent = ':where(a,button,input,select,textarea):focus-visible{outline:3px solid var(--accent);outline-offset:3px}.submit-button:disabled{cursor:wait;opacity:.7}'; document.head.appendChild(focusStyle);
  function valueFor(id) { const field = document.getElementById(id); return field ? field.value : ''; }
  function setError(id, text) { const field = document.getElementById(id); const error = document.querySelector(`[data-error-for="${id}"]`); if (field) { field.classList.toggle('invalid', Boolean(text)); field.setAttribute('aria-invalid', String(Boolean(text))); if (error) { error.id = `error-${id}`; field.setAttribute('aria-describedby', error.id); } } if (error) error.textContent = text; return !text; }
  function validateField(id) { return setError(id, fields[id](valueFor(id))); }
  function validateForm() { let valid = true; Object.keys(fields).forEach((id) => { if (!validateField(id)) valid = false; }); return { valid, values: Object.fromEntries(new FormData(form).entries()) }; }
  function showMessage(text, type = '') { message.textContent = text; message.className = `form-message ${type}`; }
  Object.keys(fields).forEach((id) => { const field = document.getElementById(id); const error = document.querySelector(`[data-error-for="${id}"]`); if (field && error) { error.id = `error-${id}`; field.setAttribute('aria-describedby', error.id); field.addEventListener('input', () => validateField(id)); field.addEventListener('blur', () => validateField(id)); } });
  menuButton.addEventListener('click', () => { const open = siteNav.classList.toggle('open'); menuButton.setAttribute('aria-expanded', String(open)); menuButton.setAttribute('aria-label', open ? 'Close navigation' : 'Open navigation'); });
  document.querySelectorAll('.site-nav a').forEach((link) => link.addEventListener('click', () => { siteNav.classList.remove('open'); menuButton.setAttribute('aria-expanded', 'false'); menuButton.setAttribute('aria-label', 'Open navigation'); }));
  async function submitRequest(values) { const controller = new AbortController(); const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS); try { const response = await fetch(API_ENDPOINT, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(values), signal: controller.signal }); const contentType = response.headers.get('content-type') || ''; let data = null; if (contentType.includes('application/json')) { try { data = await response.json(); } catch { throw new Error('The repair service returned invalid JSON.'); } } else if (response.ok) throw new Error('The repair service returned an unexpected response.'); if (!response.ok) throw new Error(data?.error || data?.message || 'The repair service could not accept your request.'); if (!data || typeof data !== 'object') throw new Error('The repair service returned an unexpected response.'); return data; } finally { clearTimeout(timeout); } }
  form.addEventListener('submit', async (event) => { event.preventDefault(); if (isSubmitting) return; const result = validateForm(); if (!result.valid) { showMessage('Please check the highlighted fields and try again.', 'error'); return; } if (!API_ENDPOINT) { showMessage('Online submission is not configured yet. Please contact the B Cycles team directly.', 'error'); return; } isSubmitting = true; const button = form.querySelector('.submit-button'); button.disabled = true; form.querySelector('.button-label').hidden = true; form.querySelector('.button-loading').hidden = false; message.className = 'form-message'; try { const data = await submitRequest(result.values); const reference = data.reference_number ?? data.reference ?? data.id; showMessage(`Your repair request was submitted successfully${reference !== undefined && reference !== null ? ` (reference: ${reference})` : ''}.`, 'success'); form.reset(); Object.keys(fields).forEach((id) => setError(id, '')); } catch (error) { const text = error.name === 'AbortError' ? 'The request timed out. Please check your connection and try again.' : error instanceof TypeError ? 'We could not reach the repair service. Please try again later.' : error.message; showMessage(text, 'error'); } finally { isSubmitting = false; button.disabled = false; form.querySelector('.button-label').hidden = false; form.querySelector('.button-loading').hidden = true; } });
  const revealItems = document.querySelectorAll('.section-heading, .service-card, .about-copy, .about-image, .request-intro, #repair-form, .contact-inner');
  revealItems.forEach((item) => item.classList.add('reveal'));
  if ('IntersectionObserver' in window && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    const observer = new IntersectionObserver((entries, currentObserver) => {
      entries.forEach((entry) => { if (entry.isIntersecting) { entry.target.classList.add('is-visible'); currentObserver.unobserve(entry.target); } });
    }, { threshold: 0.12 });
    revealItems.forEach((item) => observer.observe(item));
  } else revealItems.forEach((item) => item.classList.add('is-visible'));
})();
